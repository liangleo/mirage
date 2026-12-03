# Mirage

把 Android 平板/手机（以及鸿蒙平板/手机）变成 Mac 的扩展屏或镜像屏。

支持 Wi-Fi（TLS + 指纹固定 + UDP 视频/NACK）与 USB AOA 两条通道、AUTO 自动切换（插线回切 USB）、触控/键盘/手写笔输入、断线自动重连与自适应码率；Android 与鸿蒙客户端行为对齐。MIT 许可开源。设计与计划见 `docs/`。

## 常用命令（Makefile）

| 命令 | 作用 |
|---|---|
| `make init` | 检查工具链，初始化 Android SDK 配置 |
| `make build` | 构建 Mac、Android、AOA 桥和鸿蒙 HAP |
| `make test` | Swift、Android 单测，并构建／运行鸿蒙单测 |
| `make app` | 打包隐藏的 `build/.Mirage.app`，避免 Spotlight 出现两个 App |
| `make run` | 打开已打包 App，不重新构建 |
| `make connect.android` | adb reverse，将设备 TCP 7777 转发到 Mac 7777 |
| `make connect.harmony` | hdc 反向转发设备 TCP 7777 到 Mac 7777 |
| `make install` | 安装 Mac App、APK 和 HAP 到各自目标 |
| `make clean` | 清理构建产物 |

也可按平台执行 `make build.mac`、`make build.android`、`make build.harmony`，或使用 `make install.mac`、`make install.apk`、`make install.hap` 单独安装。

鸿蒙测试可单独执行 `make test.harmony`。没有鸿蒙设备时仍构建测试 HAP，再跳过安装和测试运行；已有设备的安装或测试失败会返回失败。`make install.hap` 没有设备时跳过安装，`make connect.harmony` 没有设备时明确报错。

`make help` 查看全部命令；可通过 `DEVICE=<adb 串号>`、`HDC_DEVICE=<hdc 串号>` 选择设备，`INSTALL_DIR=~/Applications make install.mac` 可改 Mac 安装位置。

## 发布构建

- **Mac**：`make app` 生成 `build/.Mirage.app`，`make install.mac` 安装到 `/Applications`。通过 Makefile 默认优先使用本机 Apple Development 证书签名；首次运行需授予“屏幕录制”，控制 Mac 时还需授予“辅助功能”。
- **鸿蒙**：用 DevEco Studio 打开 `harmony/`，使用自己的华为账号自动签名（`harmony/build-profile.json5` 中的 `signingConfigs` 因机器而异，**不要提交**），随后 `make build.harmony`。产物为 `harmony/entry/build/default/outputs/default/entry-default-signed.hap`。
- **Android**：`cd android && ./gradlew :app:assembleDebug`（或 `assembleRelease`，需自备签名配置）。
- **图标与界面**：三端使用叠屏 Logo；双端工具条采用 20dp/vp 轮廓图标、36dp/vp 独立底板，开启态恢复青蓝／琥珀／红色。资源来源和尺寸见 [图标说明](assets/icon/README.md)，最终交互见 [原生 UI 设计与验收记录](docs/2026-12-02-native-ui-redesign.md)。
- `make test` 已包含鸿蒙测试入口，无需再重复执行 `make test.harmony`；发布前还需在目标设备核对连接、输入与旋转。

## 开发工具（Skills / MCP）

Claude Code 使用的 MCP 与 Agent Skills 清单、前置条件、重装和触发规则见 [docs/agent-tooling.md](docs/agent-tooling.md)。

## 版本要求

- **macOS**：14+；当前构建与验收面向 Apple Silicon，需支持 Swift 6 的工具链（`mac/Package.swift` 声明 tools-version 6.0）。
- **USB 免调试连接（AOA）**：需要 Homebrew libusb（`brew install libusb`）；`make app` 会静态链接 libusb，运行时不需要额外 dylib。
- **Android**：**8.0（API 26）及以上**；compileSdk / targetSdk 36。App 没有 native 库，arm64 / armeabi-v7a / x86_64 设备或模拟器都可运行。
- **HarmonyOS**：独立原生 HAP（ArkTS／ArkUI + AVCodec NDK），使用 DevEco Studio 及与设备匹配的 SDK；构建与签名见 [harmony/TESTING.md](harmony/TESTING.md)。Android APK 不能替代原生 HAP。
- **构建 JDK**：**17（推荐）或 21**；AGP 8.13.1 不支持 Java 25。Gradle 8.13、Kotlin 2.2.0。
- 兼容处理：`KEY_LOW_LATENCY` 仅 API 30+、`KEY_PRIORITY` 仅 API 28+，低版本自动跳过；解码器 `csd-0/csd-1` 配置失败时回退为 in-band 参数集，并按 `MediaCodecList` 选择可用的 H.264 解码器。
- Android 8/9 没有低延迟解码提示，延迟可能偏高；R 及以上可用性最好。
- 系统同一时间只允许一块 Mirage 虚拟显示器：测试或启动新 helper 前，先退出正在运行的 Mirage.app，否则 extend 会创建失败并回退镜像。

## 结构

- `protocol/`：帧格式、消息定义与跨语言测试向量
- `mac/`：Swift Package（协议库、采集与推流 helper、SwiftUI 菜单栏 App）
- `android/`：Kotlin／Compose 客户端（连接、解码、输入和诊断）
- `harmony/`：ArkTS／ArkUI 原生客户端及 C++ 解码、USB、UDP 桥接
- `tools/`：构建与联调脚本，以及编译后随 Mac App 打包的 AOA USB 桥（`aoa_bridge.c`）
- `docs/`：现行参考、版本记录与历史设计／实施计划

## Mac 命令行

以下命令分别在 `mac/` 目录中执行；不要同时运行多个 helper 或与菜单栏服务抢占端口。

```bash
swift test
```

```bash
swift run mirage-helper --list-displays
```

```bash
swift run mirage-helper --mode extend --width 1280 --height 800 --fps 60 --bitrate 20000000
```

先列出显示器，再用 `--display <实际ID>` 选择已有屏幕；`--max-width`／`--max-height` 设置编码尺寸上限。

默认镜像主屏；`--mode extend` 创建一块虚拟显示器并推流它（在系统设置的显示器里可见）。
虚拟屏尺寸以点为单位，默认 1280×800（HiDPI 下编码 2560×1600）。
调试：`--dump-frame <png>` 保存第一帧原始画面，`--record <h264>` 保存发送的 Annex-B 码流。

### 副屏模式怎么用

1. 运行 `swift run mirage-helper --mode extend`。
2. 系统设置 → 显示器：会多出名为 Mirage 的显示器，按需要排列它的位置（通常在主屏左侧）。
3. 把窗口拖到那块屏所在的方向；Mission Control 里也能看到它。模拟器里显示的就是这块虚拟屏。
4. 新虚拟屏上没有窗口时只显示壁纸或黑色，属正常。

### 黑屏排查

- 先用 `lsof -nP -iTCP:7777 -sTCP:LISTEN` 确认端口由哪个进程持有；通过 Mirage 服务开关结束旧服务后再启动，避免误停无关进程。
- 如果 App 显示「副屏」但手机看到的是主屏，通常是另一个 helper 已经占着 7777/虚拟屏；在菜单栏或主窗口关闭「服务」后再打开。App 会自动识别并接管已在运行的 helper，开关会显示为开启。
- 重新编译后必须重启 helper，旧进程仍在用旧逻辑。
- 确认 `adb reverse tcp:7777 tcp:7777` 仍在，App 里地址是 `127.0.0.1:7777`。
- 仍黑屏时看 App 日志：`adb logcat -s Mirage`，正常应出现 `first keyframe`、`configure`、`first output`。

## 菜单栏 App

```bash
make app
```

```bash
make run
```

通过 Makefile 打包会优先选择本机 Apple Development 签名；直接运行 `tools/build_app.sh` 时若未提供 `SIGN_IDENTITY`，脚本使用 ad-hoc 签名。

开发包放在隐藏路径 `build/.Mirage.app`，避免和 `/Applications/Mirage.app` 一起出现在 Spotlight。App 是单实例的：重复启动会直接退出；helper 发现 7777 被占用时会报错退出，不会静默变成镜像。

菜单栏会出现显示器图标。App 启动后默认**只留在菜单栏**，不弹出主窗口；点菜单里的「打开主界面」打开独立操作窗口。主窗口可以：

- **服务** 开关：开启即拉起 helper，同时提供 USB（AOA 桥）与 Wi-Fi（TLS 7778 + mDNS）两条通道；关闭会结束已有的 helper 进程（包括在终端里手动启动的那个）并停掉 AOA 桥
- **启动 App 后自动启动服务** 开关：开启后，App 启动即启动 helper 并等待客户端连接（默认关闭）
- **登录时自动启动 Mirage** 开关：使用 `SMAppService` 注册登录项，适合配合 USB 模式做插线即用
- **副屏（虚拟显示器）** / **镜像主屏**：切换模式（会重启 helper；从副屏切回镜像时虚拟屏随旧进程退出消失）
- **分辨率**：默认 **自动（匹配设备）**；也可选 960×600 / 1280×720 / 1280×800 / 1600×1000 / 1920×1080（4K）/ 1920×1200（HiDPI 2x 编码）。自动模式下 helper 收到设备 HELLO 后按设备像素重建虚拟屏，App 会自动重连一次
- **旋转**：设备旋转后 App 自动重连并上报新尺寸，helper 重建对应方向的虚拟屏
- **帧率**：30 / 60 / 90 / 120 fps，切换会重启 helper
- **日志**：侧栏“日志”页显示可选中、自动滚动的日志文本；也可打开 `~/Library/Logs/Mirage/helper.log`
- **输入与权限**：侧栏集中显示输入开关、权限状态与启动选项
- **退出 Mirage**：同时结束 helper

菜单栏本身保留同样的模式、分辨率、帧率、启动/停止快捷入口。关闭或最小化主窗口不会退出 App，只保留菜单栏图标。

App 启动时默认是**副屏模式**，且默认不会自动启动服务；可在主界面打开「启动 App 后自动启动服务」，或直接用 `open build/.Mirage.app --args --autostart extend` 启动并自动开始推流。开发时可用 `--args --show` 强制显示主窗口，或用 `--args --usb` 启动服务并直接建立 AOA USB 连接。

### USB 免调试连接（AOA）

1. `brew install libusb`，重新执行 `make app`。
2. 开启服务（USB 与 Wi-Fi 同时可用），或 `open build/.Mirage.app --args --usb` 启动并直接建立 AOA 连接。
3. 手机首次会弹出 USB 授权，勾选「连接后一律打开 Mirage」并确定；之后插入 USB 会自动打开 App。
4. 手机状态栏/调试浮层显示「已连接 USB」即表示走的是 accessory 通道；此时不需要 `adb reverse`。
5. 需要开机/登录后自动可用：打开「登录时自动启动 Mirage」。通道默认常开，服务启动后自动拉起 helper、AOA 桥会常驻等待设备（没插线启动也没关系，插上即可）。登录项建议先把 App 安装到 `/Applications`（`make install.mac`）再开启。

### Wi-Fi 局域网连接

1. 开启服务后 helper 监听 Wi-Fi TLS 7778，并通过 mDNS 广播 `_mirage._tcp`；回环明文 7777 用于 AOA 桥及 adb／hdc 反向转发调试，不向局域网开放。
2. 设备与 Mac 连接同一局域网，在 Mac 的“显示与连接”页扫码或复制配对链接，向客户端导入地址和证书指纹。首次连接应完成指纹配对；“发现 Mac”只负责发现和选择地址，不能替代指纹确认。
3. 选择 Wi-Fi 或 AUTO 后连接。HarmonyOS 当前显式固定 TLS 1.2；Android 使用系统 TLS 协商，Mac 允许 TLS 1.2 及以上。
4. 调试面板可查看当前链路、帧率、端到端延迟、RTT 和 p95；实际性能随设备、显示模式与网络变化，不能将某次联调数据当作所有设备的保证。

AOA 会占用手机的 accessory 功能（adb 可能仍可用，取决于 ROM）。正常停止服务/桥接时，桥接会先发送 SIGTERM 并把 USB 设备 reset 回普通模式（实测 vivo 恢复为 `charging,adb`）；个别不支持 reset 的 ROM 才需要拔插一次。helper 因自动分辨率重启时，`mirage-aoa` 会自动重连并重放 HELLO，Android 端无需操作。

切换模式、分辨率或帧率会重启 helper，Android 端会在断开后按指数退避自动重连（首次连接失败仍需手动重试）。

首次运行需要给 **Mirage.app** 授予「屏幕录制」权限。App 默认使用本机 Apple Development 证书签名（Team ID 稳定），授权会跨启动和重新编译保留；`make run` 不会重复构建。

如果之前装过 ad-hoc 签名的版本，先在系统设置里移除旧的 Mirage 条目，或执行：

```bash
tccutil reset ScreenCapture app.mirage.menu
```

然后重新启动 App 并授权一次。没有可用证书时可 `SIGN_IDENTITY=- make app` 退回 ad-hoc 签名，但每次重新编译后需要重新授权；有多张证书时可用 `SIGN_IDENTITY=<SHA1> make app` 指定。

开发时也可以直接 `cd mac && swift run mirage-menu`（沿用终端的屏幕录制权限）。

命令行 helper 未传 `--mode extend` 时默认镜像主显示器；超过 `--max-width/--max-height`（默认 3840×2160）的画面会等比缩放。
运行时每 60 帧打印一次 `stats encode_frames=… avg_encode_ms=…`。
双端连接后均在左上角显示可展开的调试面板；无有效样本显示 `--`，实际测得的零值仍显示为 0。静止画面可能只发送少量帧，不应仅凭某次 0 fps 判断连接中断。
直接运行命令行 helper 首次捕获需要“屏幕录制”授权，授权对象按实际启动方式核对，通常是运行命令的终端 App；菜单栏安装包则按 Mirage／helper 的权限条目处理。

验证推流（另开终端，窗口保持有画面变化）：

```bash
python3 tools/mock_client.py
```

## Android

```bash
cd android
./gradlew :app:assembleDebug
```

首次构建需要联网下载依赖。

- 冷启动显示连接页，点“连接”建立会话；手动结束投屏会取消后续重连。
- 连接页竖屏单栏、横屏双栏，所选 Mac、通道、配对入口与连接按钮按同一顺序排列。地址、端口和配对链接在“手动输入地址”弹窗中编辑，点击“保存”才应用；“发现 Mac”“导入配对”为独立按钮。
- AUTO 优先 USB，其次 Wi-Fi，最后本机回环 TCP；已配对地址与指纹用于 Wi-Fi，Wi-Fi 串流时插线会尝试回切 USB，拔线后回退到可用网络通道。
- 播放页保持视频比例居中；右下角点击齿轮后横向展开“输入／键盘／调试／断开／收起”。工具条断开需在 3 秒内再次点击确认。
- 工具条收起 3 秒后齿轮淡化并去掉底图，保留可点击入口；开启态用青蓝色输入／键盘、琥珀色调试和红色断开确认，与浅色关闭态区分。
- 调试信息为左上角单面板：精简显示通道、分辨率、fps、e2e、解码类型与 p95，展开显示码率、解码耗时、RTT 和丢帧；调试开关控制整块显隐。
- USB accessory 接入可由 `USB_ACCESSORY_ATTACHED` 拉起，首次需要系统授权；AOA 通道本身不需要 adb reverse。
- 已投屏后的断线保留播放页，在 5 分钟窗口内自动退避重连。重连页可“立即重连”或“结束投屏”，正在连接时禁用立即重试，避免重复会话。
- 设备旋转会上报新尺寸并恢复画面；连接页显示系统栏，投屏页隐藏状态栏并保留导航区，连接期间保持常亮。
- 系统返回依次关闭软键盘、收起工具条、结束投屏；主屏与最近任务保留给 Android 系统。
- TCP 调试模式在设备或模拟器重启后需重新执行 `make connect.android`；可通过 `DEVICE=<串号>` 指定目标。

## 鸿蒙（HarmonyOS）

```bash
make build.harmony
```

```bash
make install.hap
```

```bash
make test.harmony
```

- 原生 HAP 的布局、手动保存、横向工具条、三秒空闲齿轮、调试面板和重连操作与 Android 对齐；使用 ArkUI 控件和平台材质，保留系统安全区。
- AUTO／Wi-Fi／TCP／USB 四种模式沿用既有选择策略。连接真实 Mac 的 Wi-Fi TLS 7778 时先扫码或导入指纹；当前客户端在没有指纹时仍允许走明文 TCP，不应把“只填了 IP 和端口”当作已经安全配对。
- TCP 是回环调试通道，先执行 `make connect.harmony HDC_DEVICE=<串号>`；它也可供模拟器连接本机 Mac，不是物理 AOA 传输。
- 设备旋转会上报新尺寸并自动重连；视频保持宽高比，固定分辨率与设备比例不同时会有黑边。
- **USB/AOA 的机型兼容性仍属实验范围**：已在 WEB-W00 真机验证授权、拔插和 AUTO 回退／回切，其他设备需单独验收；模拟器不能验证物理 AOA。
- 开启 Mac 菜单栏 App 的服务会提供 AOA 桥和 Wi-Fi；首次 USB 连接需接受系统授权。主动结束投屏会停止等待和重试，USB 模式与 AUTO 的回退行为不同，应按所选模式验收。
- 具体构建、调试转发、模拟器启动与真机测试见 [harmony/TESTING.md](harmony/TESTING.md)。

## 许可证

MIT，见 [LICENSE](LICENSE)。
