# float-bar 发布说明

本文档用于把当前 Swift Package 打包成可分发的 macOS `.app` 和 `.dmg`。

## 1) 本地快速打包（不签名）

```bash
chmod +x scripts/release.sh
./scripts/release.sh
```

输出物：

- `dist/float-bar.app`
- `dist/float-bar-0.1.0.dmg`

> 不签名版本在其他机器上可能会被 Gatekeeper 拦截，需要手动放行，仅适合内部测试。

## 2) 正式分发（签名 + 公证）

准备：

- Apple Developer 证书（Developer ID Application）
- 配置好 notarytool keychain profile

示例：

```bash
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
BUNDLE_ID="com.yourcompany.float-bar" \
VERSION="0.1.0" \
TEAM_ID="TEAMID" \
NOTARY_PROFILE="notary-profile-name" \
./scripts/release.sh
```

脚本会自动：

1. `swift build -c release`
2. 组装 `.app`
3. `codesign` 签名 `.app` 与 `.dmg`
4. `notarytool submit --wait` 公证
5. `stapler staple` 票据回贴

## 3) Homebrew 建议

建议先发布 GitHub Release（上传 `.dmg`），再做 Homebrew Cask。

典型安装方式：

```bash
brew install --cask <your-tap>/float-bar
```

Homebrew Cask 依赖你公开可下载的发布文件（通常就是上面生成并上传的 `.dmg`）。

## 4) 常见问题

- **找不到构建产物**
  - 当前脚本默认读取 `.build/arm64-apple-macosx/release/float-bar`。
  - 若后续工具链路径变化，调整脚本中的 `EXECUTABLE_PATH`。

- **图标/应用名想自定义**
  - 修改 `scripts/release.sh` 里的 `APP_NAME`、`BUNDLE_ID`，并在 `Info.plist` 增加图标配置。

- **用户反馈“已损坏，无法打开”**
  - 一般是未签名或未公证；请使用第 2 节流程重新发布。
