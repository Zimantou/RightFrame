# RightFrame（右键画框）

按住鼠标右键拖动，直接在屏幕任意内容上画一个矩形框；松开后框会停留几秒，用于截图、录屏、演示时标注重点。

## 为什么要自己写

现成的屏幕标注工具（[MarkerOn](https://github.com/ifer47/markeron)、[Presentify](https://presentifyapp.com/)、[DrawPen](https://formulae.brew.sh/cask/drawpen)、[ZoomItMac](https://github.com/colindembovsky/zoomitmac)、[Annotate](https://github.com/epilande/Annotate)）都需要先按快捷键进入「标注模式」，再选矩形工具、拖拽。没有一个支持「不切模式，按住右键直接拖出一个框」这个手势。RightFrame 只做这一件事。

## 功能

- 按住右键拖动 → 实时画出矩形框；松开即定格。
- 圆角矩形边框（默认 14 pt，可切换 0 / 8 / 14 / 20 / 28）。
- 颜色支持「流动彩色」：彩虹渐变沿边框持续流动。
- 普通右键单击不受影响：松开时原样重放，右键菜单照常出现。
- 按住 `Shift` 拖动 → 约束为正方形。
- 框默认停留 4 秒后淡出；可改为 2 / 8 秒，或「直到按 Esc」。
- 框外空白处单击左键即可提前关闭（可关）；框内点击会穿透，不误触。
- 全局快捷键 `⌃⌥R`：随时暂停/恢复右键拦截；暂停时菜单栏图标变暗、顶部有提示。
- 多显示器：跨屏拖动时，框会自动裁切并画在每一块屏幕上。
- 可配置：线宽（2/3/5/8 pt）、圆角、颜色、压暗框外区域、点击框外关闭。
- 菜单栏常驻，无 Dock 图标；支持暂停/恢复、立即清除、预览效果。
- 全屏应用 / 全屏视频上也可见（overlay 会加入所有 Space 和全屏空间）。

## 构建与安装

要求：macOS 13+，Xcode 命令行工具（Swift 5.9+）。

```sh
cd rightframe
swift test                 # 几何逻辑单元测试
CODESIGN_IDENTITY="Apple Development: 你的名字 (TEAMID)" Scripts/package-app.sh
open dist/RightFrame.app
```

`CODESIGN_IDENTITY` 建议填自己的 Apple Development 证书（`security find-identity -v -p codesigning` 可以列出）。用稳定证书签名后，重新编译不会让「辅助功能」授权失效；不填则退回 ad-hoc 签名，每次重建都要重新授权。

生成的是 `dist/RightFrame.app`，可以拖到 `/Applications` 或 `~/Applications` 使用。图标源文件是 `Resources/AppIcon.png`，由 `Scripts/generate-icon.py` 生成（需要 Pillow）。

想长期使用，把 `dist/RightFrame.app` 拖进 `/Applications`，再在「登录项」里加入（可选）。当前是 ad-hoc 签名，适合本机自用。

## 首次使用：授予辅助功能权限

这个工具需要全局拦截右键事件，因此必须获得「辅助功能」权限：

1. 先把 `RightFrame.app` 放到最终位置（建议 `/Applications`），再启动它。之后移动 App 会导致权限失效。
2. 启动后屏幕上方会出现 RightFrame 提示窗（里面会显示当前运行位置），点「打开辅助功能设置」。这个按钮会先清理旧的授权记录，再弹出系统提示。
3. 在「系统设置 → 隐私与安全性 → 辅助功能」中，打开 RightFrame 的开关。如果出现多个 RightFrame 记录，删掉旧的，或用 `+` 添加提示窗里显示的那个路径。
4. 提示窗会显示「辅助功能权限：已授权」并自动关闭；若仍显示未授权，等一两秒或用菜单里的「重置辅助功能授权…」。

> 注意：如果使用 ad-hoc 签名（不设置 `CODESIGN_IDENTITY`），**每次重新编译后签名都会变**，系统会把它当成新 App，需要在辅助功能列表里删掉旧的 RightFrame 再重新添加一次；菜单里的「重置辅助功能授权…」可以帮你完成这一步。

## 使用

| 操作 | 效果 |
| --- | --- |
| 按住右键拖动 | 画矩形框 |
| 按住右键 + Shift 拖动 | 画正方形 |
| 普通右键单击 | 正常弹出右键菜单（松开时重放） |
| `Esc` | 立即清除当前框（有框时才会拦截该按键） |
| 在框外空白处单击左键 | 立即关闭当前框（框内点击会穿透） |
| 菜单栏「立即清除」 | 同上 |
| `⌃⌥R` 或菜单「暂停画框」 | 暂停/恢复右键拦截（暂停后右键完全恢复原生行为，重启 App 自动恢复） |

菜单里还可以调整线宽、圆角、颜色、停留时间、「压暗框外区域」和「点击框外关闭」。

启动后会自动弹出提示窗，说明用法和权限状态；关掉后想再看，重新双击 App（已在运行时也会重新显示），或点菜单里的「使用提示…」。

## 已知限制

- **会接管右键拖拽手势。** 例如 Finder 里右键拖动文件（松手弹出「移动/拷贝」菜单）、部分 CAD / 游戏里的右键拖拽会失效。按 `⌃⌥R` 即可临时暂停。
- 需要辅助功能权限；权限失效时工具不会拦截任何事件，右键行为完全原生。
- 右键按下后如果拖拽距离小于 6 pt，会当作普通右键单击重放。
- 框是屏幕上的透明 overlay：`⌘⇧4` 的选区/全屏截图会把它一起拍进去；`⌘⇧4` 后按空格抓单个窗口时不会。

## 开发

```sh
swift build            # 调试构建
swift test             # 单元测试（坐标换算、正方形约束、裁剪）
swift run RightFrame --demo   # 显示一个示例框，方便调样式
```

目录：

```
Sources/RightFrameCore   纯几何计算（可测试）
Sources/RightFrame       AppKit 菜单栏 App、事件拦截、overlay 渲染
Tests/RightFrameCoreTests
Scripts/package-app.sh
```

## 实现要点

- `CGEventTap`（`.cgSessionEventTap`，`.defaultTap`）拦截 `rightMouseDown/Dragged/Up`，拖拽超过阈值才进入画框状态。
- 普通右键在 `rightMouseUp` 时用 `CGEvent` 重放一次，并打上 `eventSourceUserData` 标记，避免自己的 tap 再次处理。
- 每块屏幕一个无边框透明 `NSWindow`（`ignoresMouseEvents = true`，level `.screenSaver`），矩形按屏幕裁切后绘制。
- 坐标换算：Quartz 全局坐标（左上原点，y 向下）→ AppKit 屏幕坐标 → overlay 的 flipped view 坐标。
