# SpaceName

A native macOS menu bar app that shows the current desktop’s number and custom name. Click to list desktops or right-click to rename the current one.

SpaceName 在菜单栏显示当前桌面的编号和名称。左键查看所有普通桌面的编号和名称，右键重命名当前桌面。列表仅供查看，切换桌面仍使用 macOS 的手势或快捷键。

**macOS 14+** · **Swift 6** · **无第三方依赖** · [MIT](LICENSE) · [更新记录](CHANGELOG.md)

| 左键查看桌面列表 | 右键重命名当前桌面 |
| :---: | :---: |
| <img src="Docs/menu.png" width="216" alt="桌面 2 项目开发处于选中状态，列表共五个普通桌面"> | <img src="Docs/rename.png" width="320" alt="编辑桌面 2 的名称，按 Return 保存"> |

## 安装

### 从源码构建

需要安装包含 Swift 6 的 Xcode 或 Apple Command Line Tools。在项目根目录运行以下命令。

```sh
./build.sh
open dist/SpaceName.app
```

构建脚本会生成适用于当前 Mac 架构的 `dist/SpaceName.app` 和 `dist/SpaceName.zip`。应用只出现在菜单栏，Dock 中没有图标。如需长期使用，先退出应用，把它移到「应用程序」，再从新位置打开。

### 使用预编译版本

从 [Releases](https://github.com/Marcowky/SpaceName/releases/latest) 下载 `SpaceName.zip`，解压后把应用移到「应用程序」。同一个安装包支持 Apple silicon 和 Intel。GitHub 自动生成的 Source code 压缩包只包含源码，需要自行构建。

默认构建和 `./build.sh universal` 使用本地临时签名（ad hoc），没有 Apple 公证。预编译包的签名状态以对应版本说明为准。如果 macOS 无法验证下载的版本，建议检查源码并在本机构建。

## 使用

| 操作 | 方法 |
| --- | --- |
| 重命名当前桌面 | 右键点按菜单栏中的编号，或左键选择菜单首项「重命名」。输入名称后按 Return 或点「保存」 |
| 查看桌面列表 | 左键点按编号，在「重命名」下方查看列表。✓ 标记当前桌面，未命名的桌面只显示编号 |
| 清除名称 | 清空输入框后保存 |
| 取消编辑 | 按 Esc 或点按编辑框外部 |
| 查看完整名称 | 悬停在菜单栏项目或被截短的桌面列表项上。菜单栏名称限宽 112 pt，列表标题（含编号）限宽 320 pt，保存的原文不变 |
| 登录时启动或退出 | 左键点按编号，选择相应菜单项。登录项可能需要在系统设置中批准 |

**多显示器**　菜单栏显示当前活动桌面。普通桌面按系统返回的屏幕顺序连续编号，例如第一块屏幕有 6 个普通桌面，第二块就从桌面 7 开始。全屏空间用箭头标记，不占编号。

**名称跟随桌面**　应用用 Space UUID 保存名称。只要系统保留这个标识，重排桌面或拔插显示器后，名称会跟着桌面走。打开编辑框时会锁定目标，编辑期间切换焦点不会把名称写到另一块桌面。

## 本地数据与限制

- 名称首次保存时写入 `~/Library/Application Support/SpaceName/names.json`。备份时复制该文件，恢复前先退出应用。应用不联网，无需辅助功能权限。
- 系统重新创建桌面 UUID 后需要重新命名。UUID 缺失或为空时，应用用数字 ID 识别桌面，保持编号连续。数字 ID 跨会话可能变化。UUID 恢复后，应用重新使用 UUID 对应的名称，不会自动合并两份记录。暂时断开连接的桌面记录会保留。
- 识别桌面依赖未公开的 SkyLight 只读接口，macOS 升级可能导致失效。识别失败时显示问号，保留已有名称。当前实现不适合直接提交 Mac App Store。
- 应用监听桌面、前台应用和显示器变化。为捕捉没有系统通知的焦点变化，另每秒核对焦点 ID，每 6 秒核对布局。屏幕休眠时暂停定时检查。

如果切屏结束后仍显示问号，请在已登录的图形会话中运行 `dist/SpaceName.app/Contents/MacOS/SpaceName --diagnose`。诊断会报告系统版本、缺失的 SkyLight 接口和数字 ID 回退情况，`*` 标出当前桌面。读取失败时会提示检查图形会话或布局。数字 ID 无效、标识重复或无法确定焦点时，应用会暂停重命名并自动重试。输出包含显示器名称和桌面标识，公开反馈问题前请先脱敏。

## 开发与贡献

欢迎提交 Issue 或 Pull Request。反馈多屏问题时，请注明 macOS 版本、屏幕排列、各屏的普通桌面数，以及预期和实际显示的编号。

```sh
xcrun swift-format lint --strict --recursive Sources Tests Tools
./build.sh test
./build.sh test-ui
./build.sh universal
bash Tests/BuildFailure.sh
```

以上检查也在 GitHub Actions 中配置。界面测试需要已登录的图形会话，会短暂显示菜单栏项目和编辑框。测试使用临时名称文件和模拟桌面，不会切换实际桌面。最后一项需要先完成一次构建，它在临时副本中模拟缺少签名配置和图标编译失败，检查已签名的应用和 ZIP 是否保持不变。要应用仓库的格式配置，运行 `xcrun swift-format format --in-place --recursive Sources Tests Tools`。

### 构建公证版

发布者需要安装带私钥的 Developer ID Application 证书，并用 `xcrun notarytool store-credentials SpaceName` 在钥匙串中设置公证凭据。将下方的签名身份替换为本机证书全名。请勿把密码或私钥写入仓库。

```sh
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE="SpaceName" ./build.sh notarize
```

此命令构建双架构应用，启用加固运行时和签名时间戳，并把 ZIP 提交给 Apple。只有 Apple 接受、票据装订和验证成功、Gatekeeper 检查通过后，脚本才会用装订后的应用重新打包并更新 `dist/`。公证失败时不会自动退回临时签名。

### 源码结构

| 文件 | 职责 |
| --- | --- |
| [Space.swift](Sources/Space.swift) | 解析桌面快照，计算编号和唯一标识 |
| [SpaceReader.swift](Sources/SpaceReader.swift) | 封装 SkyLight 接口和显示器名称查询 |
| [NameStore.swift](Sources/NameStore.swift) | 原子写入 JSON，避免覆盖损坏的文件 |
| [StatusLabel.swift](Sources/StatusLabel.swift) | 按字体和可用宽度缩略名称 |
| [App.swift](Sources/App.swift) | 菜单栏、登录项、事件监听和诊断 |
| [NameEditor.swift](Sources/NameEditor.swift) | 桌面名称编辑框 |
| [Icon.swift](Tools/Icon.swift) | 生成不同尺寸的应用图标 |

## 致谢

感谢 [WhichSpace](https://github.com/gechr/WhichSpace) 的作者 gechr 和所有贡献者。SpaceName 在菜单栏显示桌面名称、右键直接改名的设计受到了 WhichSpace 的启发。开发多屏支持时，我们也参考了它识别桌面和保存标签的方式。
