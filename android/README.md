# Mirage Android

Android 原生客户端，使用 Kotlin／Jetpack Compose，包含连接与配对、USB AOA／Wi-Fi／UDP、触控与键盘输入、重连和调试浮层；不含 native 库。现行使用说明见 [仓库 README](../README.md#android)，开发约束见 [AGENTS.md](AGENTS.md)。

## 工具链

- AGP 8.13.1、Kotlin 2.2.0、Gradle 8.13。
- Compose BOM 2025.06.00、activity-compose 1.10.1。
- compileSdk／targetSdk 36、minSdk 26；构建使用 JDK 17／21。
- 版本事实以 `app/build.gradle.kts`、`build.gradle.kts` 和 `gradle/wrapper/gradle-wrapper.properties` 为准。

## 构建与测试

在仓库根目录构建，Makefile 会优先查找本机 JDK 17／21：

```bash
make build.android
```

直接在 `android/` 中运行 Gradle 前，先把 `JAVA_HOME` 指向相应 JDK：

```bash
./gradlew :app:testDebugUnitTest :app:lintDebug
```

Debug 产物为 `app/build/outputs/apk/debug/app-debug.apk`。回到仓库根目录可用 `make install.apk` 安装，并通过 `DEVICE=<adb 串号>` 选择目标。

## 设备与模拟器

Wi-Fi 配对和 AOA 不依赖 adb reverse；只有 TCP 回环调试模式需要在仓库根目录执行：

```bash
make connect.android
```

设备或模拟器重启后重新设置转发。模拟器侧栏的返回／主屏／最近任务若失灵，应同时检查 AVD 是否启用了虚拟硬件键盘（`hw.keyboard=yes`）；ADB 按键注入成功不能单独证明侧栏鼠标操作正常。

UI 修改需在设备上核对横竖屏、安全区、软键盘、显式保存、重连按钮与三秒空闲齿轮；模拟器不替代物理 USB/AOA 插拔验收。
