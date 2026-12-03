# 图标资源

`assets/icon/mirage-1024.png` 是 App 图标生成产物，绘制源在仓库根目录执行的 `tools/make_icon.swift`。当前标志为石墨底叠屏：银灰后屏、空心白色前屏。

## 生成与使用

```bash
swift tools/make_icon.swift
```

该命令同时生成：

- 本目录的 1024px PNG 与供 Mac `iconutil` 使用的 `build/AppIcon.iconset/`。
- Android 各密度 `mipmap-*/ic_launcher.png`。
- 鸿蒙 AppScope／entry 的前景、背景分层资源，以及启动图。

Android 自适应启动图标由 `ic_launcher_foreground.xml` 与 `colors.xml` 定义；页内 Logo 使用 Android 的 `mirage_mark.xml`、鸿蒙的 `brand_logo.svg` 和 Mac 的 `BrandMark`，修改品牌时一并核对，不把导出的 PNG 当成唯一源文件。

## 工具条矢量图

- Android：`android/app/src/main/res/drawable/ic_<action>_<state>.xml`，由 `DockIcons.kt` 映射；当前 `ControlDock` 使用 normal 轮廓并按状态 tint。
- HarmonyOS：`harmony/entry/src/main/resources/base/media/ic_<action>_<state>.svg`，由 `GlassToolButton` 选择 normal／active 资源。
- 六个动作为 `input`、`keyboard`、`debug`、`disconnect`、`settings`、`close`；展开时横向排列前四项与 close，收起后显示 settings。
- viewBox 为 24×24，主要线宽约 1.7–1.8，旧 glyph 可含光学归一化变换；显示尺寸为 20dp／vp。
- 独立可见底板为 36dp／vp，Android 圆角 10dp、鸿蒙 11vp；点击区域分别为 48×48dp 和 44×48vp，没有包围整组按钮的外层背景。

| 状态／动作 | 当前表现 |
|---|---|
| 关闭态 | 浅色半透明底板、深色图标；资源轮廓常用 `#303034`，Android 按主题文字色 tint |
| input／keyboard 开启 | 深色底板、青蓝色 `#38BDF8` |
| debug 开启 | 深色底板、琥珀色 `#FBBF24` |
| disconnect 待确认 | 深色底板、红色 `#F87171`；3 秒内再次点击才断开 |
| close | 深色底板、白色轮廓 |
| settings 空闲 | 工具条收起 3 秒后去掉底板，以深浅轮廓和 0.55 透明度保留齿轮入口 |

工具关闭态仍可点击，不等同于 disabled。仓库保留部分旧 hover／disabled／active 资源，实际渲染以当前组件为准；尤其不能只改未使用的 Android active 文件就认为工具条已更新。鸿蒙轮廓 SVG 不使用 `Image.fillColor`，避免把空心齿轮等轮廓填实。

`ic_mac_display`、`ic_scan_pair`、`ic_check`、`ic_chevron`、`ic_retry` 等用于连接、配对和重连界面，按各端实际资源形式维护。历史位图目录即使在本机存在，也不参与当前工具条构建。
