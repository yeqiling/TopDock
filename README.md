# TopDock

A lightweight floating app switcher bar for macOS that sits at the top of your screen. TopDock provides a clean, minimal alternative to the traditional Dock, showing only the currently visible application icons with smooth animations and multi-monitor support.

<img width="270" height="48" alt="image" src="https://github.com/user-attachments/assets/1cf16566-8f90-424c-9cd4-34a528fdd39b" />


## Features

• Floating bar at screen top showing running apps
• Multi-monitor support with per-screen app detection  
• Click-through design - doesn't interfere with underlying windows
• Clean blur effect with rounded corners
• Status bar integration for easy access
• Lightweight Swift implementation with no dependencies
• Support for macOS 10.15+

## Building

### Prerequisites
- macOS 10.15 or later
- Swift 6.2 or later

### Build from source
```bash
swift build -c release
```

### Create distributable package
```bash
chmod +x scripts/release.sh
./scripts/release.sh
```

This will create:
- `dist/float-bar.app` - macOS application bundle
- `dist/float-bar-0.1.0.dmg` - Disk image for distribution

## Installation

### Manual installation
1. Download the latest `.dmg` from [GitHub Releases](https://github.com/yourusername/TopDock/releases)
2. Open the DMG file
3. Drag `float-bar.app` to your Applications folder

### Building from source
1. Clone the repository
2. Run `swift build -c release`
3. The executable will be in `.build/release/float-bar`

## Usage

TopDock runs as a menu bar app and automatically:
- Shows currently running applications in a floating bar at the top of your screen
- Updates in real-time as apps open/close
- Highlights the frontmost application
- Supports multiple monitors with separate bars for each screen

## Configuration

Currently, TopDock uses sensible defaults. The bar height, spacing, and other UI elements are configured in the `UIConfig` struct in the source code.

## Development

### Project structure
```
Sources/float-bar/
  └── float_bar.swift    # Main application code
scripts/
  └── release.sh         # Build and packaging script
Package.swift            # Swift package configuration
```

### Building for development
```bash
swift build
```

## License

This project is open source. Feel free to use, modify, and distribute as needed.

## Contributing

Contributions are welcome! Please feel free to submit pull requests or open issues for bugs and feature requests.
