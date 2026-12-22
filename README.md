# SpaceName

一个只显示和编辑当前 macOS 桌面名称的原生菜单栏应用。无需切换器、辅助功能权限、外部服务或第三方库。

## 使用

1. 打开 `dist/SpaceName.app`，或把它拖到「应用程序」后打开。应用没有 Dock 图标。已有实例时再次打开可以调出编辑框。
2. 点按或右键点按菜单栏中的方框数字，输入名称后按 Return 或点「保存」。留空保存可清除当前名称，Esc 或点外部可取消。
3. 其他桌面使用 macOS 自带手势切换。菜单栏显示焦点所在桌面的本屏序号与名称，全屏空间用箭头标记。名称超过 16 个字符时菜单栏会缩略，悬停可看全文。
4. 如需登录时启动，先将应用放到固定位置，再勾选「登录时启动」。macOS 可能要求到系统设置确认。「退出 SpaceName」可结束运行。

名称保存在 `~/Library/Application Support/SpaceName/names.json`，第一次保存时创建。数据独立于 WhichSpace，不会改写其设置，也不修改调度中心的系统名称。备份时复制这个文件即可。恢复时先退出应用再放回文件。

## 桌面身份和限制

- 使用系统返回的 Space UUID 保存名称。两块显示器的桌面 1 可以有不同名称。若拔插屏幕后 UUID 不变，名称会跟随桌面，即使它的编号改变。删除桌面或系统重新创建 UUID 后需要重新命名。未出现的桌面记录保留，避免重连丢失。
- 对于 UUID 为空字符串的特殊桌面，以系统分配的数字 ID 为后备，跨会话稳定性较低。遇到未知或重复标识时暂停改名。
- 不根据编号猜测名称。点击时锁定当时的活动桌面，保存期间不会改写其他桌面。
- AppKit 的桌面、前台应用和屏幕通知触发刷新，另每秒核对焦点 ID，每 6 秒核对布局以处理静默重排。菜单栏使用系统共享的状态项，多屏时显示当前活动桌面。
- 只读查询依赖未公开的 SkyLight 接口，macOS 升级可能影响兼容性。识别失败时显示问号，已有文件保留。
- 本机构建为本机架构，最低部署版本为 macOS 14。使用本地临时签名，未做 Apple 公证，适合本机使用。

## 开发

安装 Apple Command Line Tools，使用 Swift 6。在项目根目录执行以下命令。

```sh
./build.sh test
./build.sh
dist/SpaceName.app/Contents/MacOS/SpaceName --diagnose
```

构建产物为 `dist/SpaceName.app` 和 `dist/SpaceName.zip`。诊断命令在已登录的图形会话中运行，只显示桌面标识、当前焦点和已保存名称数量。修改或更新程序前建议先退出运行中的副本。

| 文件 | 职责 |
| --- | --- |
| Sources/Space.swift | 解析显示器快照，计算本屏序号和唯一标识 |
| Sources/SpaceReader.swift | 封装私有只读接口及显示器名称解析 |
| Sources/NameStore.swift | 读写 JSON，原子替换并保护损坏的文件 |
| Sources/App.swift | 菜单栏、事件监听、编辑目标和只读诊断 |
| Sources/NameEditor.swift | 原生浮窗、输入和登录项 |
| Tools/Icon.swift | 从矢量图形生成应用图标 |
| Tests/Tests.swift | 使用模拟桌面和临时文件测试，不改用户数据 |
