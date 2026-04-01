import AppKit

final class ClickThroughButton: NSButton {
    var onPrimaryClick: (() -> Void)?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        onPrimaryClick?()
    }
}

struct UIConfig {
    let barHeight: CGFloat = 42
    let horizontalPadding: CGFloat = 10
    let iconSize: CGFloat = 22
    let spacing: CGFloat = 8
    let topMargin: CGFloat = 6
    let sideMargin: CGFloat = 20
}

@MainActor
final class ScreenBarController {
    private let screen: NSScreen
    private let config: UIConfig
    private let onAppClick: (pid_t) -> Void
    private let window: NSWindow
    private let visualEffectView = NSVisualEffectView()
    private let containerView = NSView()
    private let stackView = NSStackView()
    private var apps: [NSRunningApplication] = []
    private var lastFrontmostPID: pid_t?
    private var buttonByPID: [pid_t: ClickThroughButton] = [:]
    private let iconCache = NSCache<NSNumber, NSImage>()

    init(screen: NSScreen, config: UIConfig, onAppClick: @escaping (pid_t) -> Void) {
        self.screen = screen
        self.config = config
        self.onAppClick = onAppClick

        let startFrame = NSRect(
            x: screen.visibleFrame.midX - 120,
            y: screen.frame.maxY - config.barHeight - config.topMargin,
            width: 240,
            height: config.barHeight
        )

        window = NSWindow(
            contentRect: startFrame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        buildWindow()
    }

    func show() {
        window.orderFrontRegardless()
    }

    func close() {
        window.close()
    }

    func refresh(apps: [NSRunningApplication], frontmostPID: pid_t?) {
        let oldPIDs = self.apps.map(\.processIdentifier)
        let newPIDs = apps.map(\.processIdentifier)
        let appsChanged = oldPIDs != newPIDs
        let focusChanged = lastFrontmostPID != frontmostPID

        self.apps = apps
        if appsChanged {
            rebuildButtons(frontmostPID: frontmostPID)
            updateWindowFrame()
            window.orderFrontRegardless()
        } else if focusChanged {
            updateFrontmostHighlight(frontmostPID: frontmostPID)
        }

        lastFrontmostPID = frontmostPID
    }

    private func buildWindow() {
        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = .statusBar
        window.hasShadow = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        window.ignoresMouseEvents = false

        containerView.wantsLayer = true
        containerView.layer?.cornerRadius = config.barHeight / 2
        containerView.layer?.masksToBounds = true

        visualEffectView.material = .menu
        visualEffectView.state = .active
        visualEffectView.blendingMode = .withinWindow
        visualEffectView.wantsLayer = true

        stackView.orientation = .horizontal
        stackView.alignment = .centerY
        stackView.spacing = config.spacing
        stackView.edgeInsets = NSEdgeInsets(
            top: 0,
            left: config.horizontalPadding,
            bottom: 0,
            right: config.horizontalPadding
        )

        containerView.addSubview(visualEffectView)
        visualEffectView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            visualEffectView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            visualEffectView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            visualEffectView.topAnchor.constraint(equalTo: containerView.topAnchor),
            visualEffectView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor)
        ])

        visualEffectView.addSubview(stackView)
        stackView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stackView.leadingAnchor.constraint(equalTo: visualEffectView.leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: visualEffectView.trailingAnchor),
            stackView.topAnchor.constraint(equalTo: visualEffectView.topAnchor),
            stackView.bottomAnchor.constraint(equalTo: visualEffectView.bottomAnchor)
        ])
        window.contentView = containerView
    }

    private func rebuildButtons(frontmostPID: pid_t?) {
        let targetPIDs = Set(apps.map(\.processIdentifier))

        for (pid, button) in buttonByPID where !targetPIDs.contains(pid) {
            stackView.removeArrangedSubview(button)
            button.removeFromSuperview()
            buttonByPID.removeValue(forKey: pid)
        }

        var orderedButtons: [NSView] = []
        orderedButtons.reserveCapacity(apps.count)
        for app in apps {
            let pid = app.processIdentifier
            let button = buttonByPID[pid] ?? makeButton(for: pid)
            configureButton(button, app: app, frontmostPID: frontmostPID)
            buttonByPID[pid] = button
            orderedButtons.append(button)
        }

        stackView.setViews(orderedButtons, in: .center)
    }

    private func makeButton(for pid: pid_t) -> ClickThroughButton {
        let button = ClickThroughButton()
        button.bezelStyle = .texturedRounded
        button.isBordered = false
        button.imagePosition = .imageOnly
        button.imageScaling = .scaleProportionallyUpOrDown
        button.identifier = NSUserInterfaceItemIdentifier(String(pid))
        button.wantsLayer = true
        button.layer?.cornerRadius = 6
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: config.iconSize + 6),
            button.heightAnchor.constraint(equalToConstant: config.iconSize + 6)
        ])
        return button
    }

    private func configureButton(_ button: ClickThroughButton, app: NSRunningApplication, frontmostPID: pid_t?) {
        let pid = app.processIdentifier
        button.toolTip = app.localizedName
        button.onPrimaryClick = { [weak self] in
            self?.onAppClick(pid)
        }
        button.image = cachedIcon(for: app)

        if pid == frontmostPID {
            button.layer?.backgroundColor = NSColor.selectedTextBackgroundColor.withAlphaComponent(0.35).cgColor
        } else {
            button.layer?.backgroundColor = NSColor.clear.cgColor
        }
    }

    private func cachedIcon(for app: NSRunningApplication) -> NSImage? {
        let key = NSNumber(value: app.processIdentifier)
        if let cached = iconCache.object(forKey: key) {
            return cached
        }
        guard let icon = app.icon?.copy() as? NSImage else {
            return nil
        }
        icon.size = NSSize(width: config.iconSize, height: config.iconSize)
        iconCache.setObject(icon, forKey: key)
        return icon
    }

    private func updateFrontmostHighlight(frontmostPID: pid_t?) {
        for view in stackView.arrangedSubviews {
            guard let button = view as? NSButton,
                  let rawID = button.identifier?.rawValue,
                  let pid = Int32(rawID) else {
                continue
            }
            if pid == frontmostPID {
                button.layer?.backgroundColor = NSColor.selectedTextBackgroundColor.withAlphaComponent(0.35).cgColor
            } else {
                button.layer?.backgroundColor = NSColor.clear.cgColor
            }
        }
    }

    private func updateWindowFrame() {
        let contentWidth = CGFloat(apps.count) * (config.iconSize + 6)
        let gaps = CGFloat(max(apps.count - 1, 0)) * config.spacing
        var width = contentWidth + gaps + (config.horizontalPadding * 2)
        width = max(width, 120)
        width = min(width, screen.visibleFrame.width - config.sideMargin * 2)

        let frame = NSRect(
            x: screen.visibleFrame.midX - width / 2,
            y: screen.frame.maxY - config.barHeight - config.topMargin,
            width: width,
            height: config.barHeight
        )
        if window.frame != frame {
            window.setFrame(frame, display: true, animate: false)
        }
    }

}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let config = UIConfig()
    private var barsByScreenID: [String: ScreenBarController] = [:]
    private var refreshTimer: Timer?
    private var lastRefreshTime = Date.distantPast
    private let minimumRefreshInterval: TimeInterval = 0.25
    private var statusItem: NSStatusItem?
    private var statusMenu: NSMenu?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        setupStatusItem()
        registerWorkspaceObservers()
        rebuildBarsForConnectedScreens()
        refreshAppsAndLayout(force: true)
        startRefreshTimer()
    }

    func applicationWillTerminate(_ notification: Notification) {
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        refreshTimer?.invalidate()
    }

    private func registerWorkspaceObservers() {
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(
            self,
            selector: #selector(workspaceChanged),
            name: NSWorkspace.didLaunchApplicationNotification,
            object: nil
        )
        center.addObserver(
            self,
            selector: #selector(workspaceChanged),
            name: NSWorkspace.didTerminateApplicationNotification,
            object: nil
        )
        center.addObserver(
            self,
            selector: #selector(workspaceChanged),
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil
        )
        center.addObserver(
            self,
            selector: #selector(workspaceChanged),
            name: NSWorkspace.didHideApplicationNotification,
            object: nil
        )
        center.addObserver(
            self,
            selector: #selector(workspaceChanged),
            name: NSWorkspace.didUnhideApplicationNotification,
            object: nil
        )

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenParametersChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu()
        menu.addItem(
            withTitle: "退出",
            action: #selector(quitApp),
            keyEquivalent: "q"
        )

        if let button = item.button {
            if #available(macOS 11.0, *) {
                button.image = NSImage(
                    systemSymbolName: "square.3.layers.3d.top.filled",
                    accessibilityDescription: "float-bar menu"
                )
            } else {
                button.image = NSImage(named: NSImage.actionTemplateName)
            }
            button.image?.isTemplate = true
            button.toolTip = "float-bar"
        }

        menu.items.forEach { $0.target = self }
        item.menu = menu

        statusItem = item
        statusMenu = menu
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    @objc private func workspaceChanged() {
        refreshAppsAndLayout()
    }

    @objc private func screenParametersChanged() {
        rebuildBarsForConnectedScreens()
        refreshAppsAndLayout(force: true)
    }

    private func startRefreshTimer() {
        refreshTimer = Timer.scheduledTimer(
            withTimeInterval: 2.5,
            repeats: true,
            block: { [weak self] _ in
                Task { @MainActor in
                    self?.refreshAppsAndLayout(force: true)
                }
            }
        )
    }

    private func rebuildBarsForConnectedScreens() {
        let allScreens = NSScreen.screens
        let activeIDs = Set(allScreens.compactMap { screenID(for: $0) })

        for (id, controller) in barsByScreenID where !activeIDs.contains(id) {
            controller.close()
            barsByScreenID.removeValue(forKey: id)
        }

        for screen in allScreens {
            guard let id = screenID(for: screen), barsByScreenID[id] == nil else {
                continue
            }
            let controller = ScreenBarController(screen: screen, config: config) { [weak self] pid in
                self?.activateApp(by: pid)
            }
            barsByScreenID[id] = controller
            controller.show()
        }
    }

    private func refreshAppsAndLayout(force: Bool = false) {
        let now = Date()
        if !force, now.timeIntervalSince(lastRefreshTime) < minimumRefreshInterval {
            return
        }
        lastRefreshTime = now

        let currentBundleID = Bundle.main.bundleIdentifier
        let runningApps = NSWorkspace.shared.runningApplications
            .filter { app in
                app.activationPolicy == .regular &&
                !app.isTerminated &&
                app.bundleIdentifier != currentBundleID &&
                app.icon != nil
            }
            .sorted { ($0.localizedName ?? "") < ($1.localizedName ?? "") }
        let runningAppsByPID = Dictionary(uniqueKeysWithValues: runningApps.map { ($0.processIdentifier, $0) })

        let pidsByScreen = detectVisiblePIDsByScreen()
        let frontmostPID = NSWorkspace.shared.frontmostApplication?.processIdentifier

        for (id, bar) in barsByScreenID {
            let pids = pidsByScreen[id] ?? []
            let apps = pids.compactMap { runningAppsByPID[$0] }
                .sorted { ($0.localizedName ?? "") < ($1.localizedName ?? "") }
            bar.refresh(apps: apps, frontmostPID: frontmostPID)
        }
    }

    private func activateApp(by pid: pid_t) {
        guard let app = NSRunningApplication(processIdentifier: pid) else {
            return
        }
        app.activate(options: [.activateAllWindows, .activateIgnoringOtherApps])
        refreshAppsAndLayout()
    }

    private func detectVisiblePIDsByScreen() -> [String: Set<pid_t>] {
        var result: [String: Set<pid_t>] = [:]
        guard let infoList = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[String: Any]] else {
            return result
        }

        for info in infoList {
            guard let layer = info[kCGWindowLayer as String] as? Int, layer == 0 else { continue }
            guard let ownerPID = info[kCGWindowOwnerPID as String] as? pid_t else { continue }
            guard let boundsDict = info[kCGWindowBounds as String] as? NSDictionary else { continue }
            guard let bounds = CGRect(dictionaryRepresentation: boundsDict), bounds.width > 24, bounds.height > 24 else { continue }

            guard let screenID = bestMatchingScreenID(for: bounds) else { continue }
            result[screenID, default: []].insert(ownerPID)
        }
        return result
    }

    private func bestMatchingScreenID(for windowBounds: CGRect) -> String? {
        var bestID: String?
        var bestArea: CGFloat = 0

        for screen in NSScreen.screens {
            guard let id = screenID(for: screen) else { continue }
            let intersection = windowBounds.intersection(screen.frame)
            guard !intersection.isNull && !intersection.isEmpty else { continue }
            let area = intersection.width * intersection.height
            if area > bestArea {
                bestArea = area
                bestID = id
            }
        }
        return bestID
    }

    private func screenID(for screen: NSScreen) -> String? {
        guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
            return nil
        }
        return number.stringValue
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
