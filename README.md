# SpaceName

A native macOS menu bar app that shows the current desktop’s number and custom name. Click to list desktops or right-click to rename the current one.

SpaceName 在菜单栏显示当前桌面的编号和名称。左键查看所有普通桌面的编号和名称，右键重命名当前桌面。列表仅供查看，切换桌面仍使用 macOS 的手势或快捷键。

**macOS 14+** · **Swift 6** · **无第三方依赖** · [MIT](LICENSE) · [更新记录](CHANGELOG.md)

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

当前脚本使用本地临时签名（ad hoc），没有 Apple 公证。如果 macOS 无法验证下载的版本，建议检查源码并在本机构建。

## 使用

| 操作 | 方法 |
| --- | --- |
| 重命名当前桌面 | 右键点按菜单栏中的编号，或左键选择菜单首项「重命名」。输入名称后按 Return 或点「保存」 |
| 查看桌面列表 | 左键点按编号，在「重命名」下方查看列表。✓ 标记当前桌面，未命名的桌面只显示编号 |
| 清除名称 | 清空输入框后保存 |
| 取消编辑 | 按 Esc 或点按编辑框外部 |
| 查看完整名称 | 悬停在菜单栏项目上。名称超过 112 pt 时，菜单栏以省略号收尾 |
| 登录时启动或退出 | 左键点按编号，选择相应菜单项。登录项可能需要在系统设置中批准 |

**多显示器**　菜单栏显示当前活动桌面。普通桌面按系统返回的屏幕顺序连续编号，例如第一块屏幕有 6 个普通桌面，第二块就从桌面 7 开始。全屏空间用箭头标记，不占编号。

**名称跟随桌面**　应用用 Space UUID 保存名称。只要系统保留这个标识，重排桌面或拔插显示器后，名称会跟着桌面走。打开编辑框时会锁定目标，编辑期间切换焦点不会把名称写到另一块桌面。

## 本地数据与限制

- 名称首次保存时写入 `~/Library/Application Support/SpaceName/names.json`。备份时复制该文件，恢复前先退出应用。应用不联网，无需辅助功能权限。
- 系统重新创建桌面 UUID 后需要重新命名。UUID 为空字符串时，应用使用系统数字 ID，跨会话的稳定性较低。暂时断开连接的桌面记录会保留。
- 识别桌面依赖未公开的 SkyLight 只读接口，macOS 升级可能导致失效。识别失败时显示问号，保留已有名称。当前实现不适合直接提交 Mac App Store。
- 应用监听桌面、前台应用和显示器变化。为捕捉没有系统通知的焦点变化，另每秒核对焦点 ID，每 6 秒核对布局。屏幕休眠时暂停定时检查。

在已登录的图形会话中运行 `dist/SpaceName.app/Contents/MacOS/SpaceName --diagnose` 可以检查桌面识别结果。`*` 标出当前桌面。输出包含显示器名称和桌面标识，公开反馈问题前请先脱敏。

## 开发与贡献

欢迎提交 Issue 或 Pull Request。反馈多屏问题时，请注明 macOS 版本、屏幕排列、各屏的普通桌面数，以及预期和实际显示的编号。

```sh
xcrun swift-format lint --strict --recursive Sources Tests Tools
./build.sh test
./build.sh
bash Tests/BuildFailure.sh
```

以上检查也在 GitHub Actions 中配置。最后一项需要先完成一次构建，它在临时副本中模拟图标编译失败，检查已签名的应用和 ZIP 是否保持不变。要应用仓库的格式配置，运行 `xcrun swift-format format --in-place --recursive Sources Tests Tools`。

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
