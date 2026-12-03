# Android 端 — Compose UI 规范

适用范围：`android/`。构建版本以 `app/build.gradle.kts`、根 `build.gradle.kts` 与 Gradle wrapper 为准；当前 minSdk 26、targetSdk 36，使用 JDK 17／21。

## UI 约束

- 页面布局使用 Jetpack Compose／Material 3；视频 SurfaceView 和输入桥的隐藏 EditText 是平台互操作，不迁移成 XML 页面。
- 复用 `ui/Theme.kt` 的共享颜色、字号和间距；组件内已验收的局部尺寸沿用原稿，调整共享令牌时集中修改，避免无关视觉重构。
- 图标使用已有 VectorDrawable 或 `material-icons-core`，不增加图标库。工具条从 `DockIcons.kt` 取轮廓并按状态着色，不使用旧 PNG；具体资源规则见 [图标说明](../assets/icon/README.md)。
- 动效先核对当前依赖支持的 API；小齿轮沿用已验收的空闲淡化，不为套用较新的 Material API 升级依赖。
- 连接页保持竖屏单栏、横屏双栏与固定连接操作；这是单会话应用，不额外增加 NavigationBar／NavigationRail。
- 手动连接只编辑草稿，“保存”或有效链接导入才应用；关闭、返回和遮罩点击丢弃草稿。
- `enableEdgeToEdge()` 后处理真实 `WindowInsets`，避免状态栏、导航栏、挖孔和 IME 遮住操作。MainActivity 的视频／输入桥使用 `adjustNothing`，手动弹窗独立处理安全区；不能仅为套模板修改窗口策略。
- 图标按钮保留可访问名称及点击区域；开关语义说明开启／关闭。装饰图标可用 `null` 描述，由父容器提供语义。
- Android 系统返回、主屏、最近任务与音量键留给系统；Mac 键盘导航键仍可转发。

## 当前结构

源码路径以下均相对 `app/src/main/java/app/mirage/`：

- `MainActivity.kt`：窗口、系统栏、USB 广播、Compose 宿主与返回处理。
- `session/SessionController.kt`：传输选择、重连窗口、解码器、USB 轮询与 StateFlow UI 状态。
- `session/SessionMachine.kt`：可单测的会话 reducer；同目录还有 AutoPlan、ReconnectPolicy、ScreenChange、DockState、ConnectForm、SettingsCodec。
- `ui/ConnectScreen.kt`：连接页及手动弹窗；`StreamScreen.kt`：视频、重连遮罩与工具；`ControlDock.kt`：独立工具按钮及空闲齿轮。
- `ui/StatsOverlay.kt`／`StatsFormatter.kt`：单面板诊断与无样本格式；`VideoView.kt`：SurfaceView 互操作。
- `net/`：协议、可靠流、TLS、UDP 收包和统计；`input/`：触控、手势、键盘和输入门控；`video/`：MediaCodec、解码队列与 Annex-B。

## 平台兼容

- `KEY_LOW_LATENCY` 仅 API 30+、`KEY_PRIORITY` 仅 API 28+，低版本跳过。
- `csd-0`／`csd-1` 配置失败时回退 in-band 参数集，并按 MediaCodecList 选择可用 H.264 解码器。
- 保持纯 Kotlin／Java，无 native 库依赖，覆盖支持的设备 ABI。
- 半透明统计层不叠加原生 elevation 阴影，以免再次出现内容区方形色差；不能宣称 SurfaceView 背后具备实时材质模糊。

## 验证与可选工具

在仓库根目录执行：

```bash
make build.android
```

```bash
android/gradlew -p android :app:testDebugUnitTest :app:lintDebug
```

直接运行 Gradle 前将 `JAVA_HOME` 指向已安装的 JDK 17／21。UI 改动优先安装到真机或现有模拟器实际操作；无法运行时明确验证范围。MCP／Skills 按当前会话可用工具选择，配置与前置条件见 [工具链说明](../docs/agent-tooling.md)，不假定特定插件已安装。
