# 鸿蒙客户端构建与测试

以下命令默认在仓库根目录执行。使用原生 HAP 和 DevEco 工具链；Android 的 adb／APK 不能替代 hdc／HAP。现行功能见 [仓库 README](../README.md)，UI 验收见 [原生 UI 记录](../docs/2026-12-02-native-ui-redesign.md)。

## 工具与设备

默认 DevEco 安装位置对应：

```bash
export HDC=/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/toolchains/hdc
```

```bash
export HARMONY_EMULATOR=/Applications/DevEco-Studio.app/Contents/tools/emulator/Emulator
```

```bash
"$HDC" list targets
```

从结果选择设备，使用 `DEV` 保存真实串号；不要把 `[Empty]` 当作设备。真机日常调试优先 Wi-Fi hdc：先将 `TABLET_IP` 设为设备当前调试地址，再执行：

```bash
"$HDC" tconn "$TABLET_IP:8710"
```

确认设备端无线调试已开启，端口以设备显示为准。USB/AOA 会占用 accessory 功能，可能让 USB hdc 离线；物理拔插与授权仍需真机验收。

## 已有模拟器

在 DevEco 设备管理器中查看本机已安装的实例名。以下是已有 `Mate 90 Pro` 的可见冷启动示例，保留应用数据，并使用独立 hdc 端口，避免与 Android 模拟器默认端口冲突：

```bash
"$HARMONY_EMULATOR" -start 'Mate 90 Pro' -bootMode coldboot -hdcPort 10081
```

```bash
export DEV=127.0.0.1:10081
```

没有相应实例时先由用户在设备管理器下载安装并处理许可，不重复接受新条款或清除现有数据。需要无界面运行时可另加 `-noWindow`，但它不适合人工视觉验收。

启动后确认 `hdc list targets` 在线及系统完成启动：

```bash
"$HDC" -t "$DEV" shell param get bootevent.boot.completed
```

若从快照恢复后 shell 可用、安装或文件传输却卡住，先检查工具日志；本机曾用保留数据的 `coldboot` 恢复该问题，不应直接 wipe 或重建镜像。

## 构建、安装与启动

默认 Makefile 会设置 DevEco JBR 与 SDK；安装路径不同时使用 `DEVECO_HOME` 指向实际目录。先在 DevEco Studio 配置自己的签名；`harmony/build-profile.json5` 含本机签名信息，不提交。

```bash
make build.harmony
```

```bash
make install.hap HDC_DEVICE="$DEV"
```

```bash
"$HDC" -t "$DEV" shell aa start -a EntryAbility -b app.mirage.harmony
```

产物为 `harmony/entry/build/default/outputs/default/entry-default-signed.hap`。直接运行 hvigor 时需使用 DevEco 的 JBR、设置 `DEVECO_SDK_HOME`，并在 `harmony/` 中执行；常规使用优先走根目录 Makefile。

## 单元测试

```bash
make test.harmony HDC_DEVICE="$DEV"
```

该命令构建并安装 `harmony/entry/build/default/outputs/ohosTest/entry-ohosTest-signed.hap`，然后运行 `entry_test` 的 OpenHarmonyTestRunner；成功摘要为 `Tests run: N, Failure: 0, Error: 0`，命令退出状态也必须成功。

无设备时 `make test.harmony` 仍构建测试 HAP，随后跳过安装与执行；显式 `HDC_DEVICE=` 表示本轮不选设备。根目录 `make test` 已包括本入口，无需重复跑两遍。

## 连接真实 Mac

先开启 Mac Mirage 服务并授予屏幕录制；输入还需辅助功能权限。不要另起第二个 helper 抢占端口或虚拟显示器。

- **TCP 回环调试**：设备／模拟器连接本机 Mac 的 7777 明文开发通道，先设置反向转发，再在 App 选择 TCP 连接。

```bash
make connect.harmony HDC_DEVICE="$DEV"
```

- **Wi-Fi**：在 Mac 复制配对链接或扫码，导入 TLS 7778 的地址与指纹，再选择 Wi-Fi／AUTO。mDNS 发现只填充地址，不替代首次指纹确认。鸿蒙当前固定 TLS 1.2；无指纹时实现仍允许普通 TCP，不应据此宣称所有手动连接均为 TLS。
- **USB/AOA**：不需要上述调试反向转发；已在 WEB-W00 真机验证，其他机型兼容性仍需确认。

设备重启后重新检查转发。若添加规则提示端口已监听，先查看现有规则；只删除确认属于本轮的失效规则，再重建，不重复叠加：

```bash
"$HDC" -t "$DEV" fport ls
```

```bash
"$HDC" -t "$DEV" fport rm tcp:7777 tcp:7777
```

```bash
make connect.harmony HDC_DEVICE="$DEV"
```

通道选择中 Wi-Fi 会把表单端口改为 7778，TCP 为 7777；AUTO 恢复已保存的地址与端口，不是固定清空表单。

## 隔离的模拟服务

模拟服务仅用于可靠流视频／PING 联调，不完整模拟 UDP 协商和输入门控；其默认 SESSION_CONFIG 没有输入能力扩展。输入与工具门控检查应使用真实 helper 或其自检服务，不把 mock 的禁用态当作客户端缺陷。

先准备单 slice 的 Annex-B H.264 文件，并将 `H264_FILE` 设为文件路径。mock 按 VCL NAL 分组，多 slice 帧可能被分成多帧；宽高与 fps 参数应匹配码流。

```bash
python3 tools/mock_mac.py --file "$H264_FILE" --port 7790 --width 1280 --height 800 --fps 5
```

真实服务仍占用 Mac 7777 时，让独立测试会话的设备 TCP 7777 转到 mock 7790。先检查并移除该设备原有的 7777 规则，再设置：

```bash
"$HDC" -t "$DEV" rport tcp:7777 tcp:7790
```

测试结束后停止自己启动的 mock，移除这条测试规则，再用 `make connect.harmony` 恢复正常 Mac 端口；不要留下临时服务或误停用户的真实 helper。

TLS mock 使用独立的 7791：

```bash
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -keyout /tmp/mirage-test-key.pem -out /tmp/mirage-test-cert.pem -days 2 -subj '/CN=Mirage Test'
```

```bash
python3 tools/mock_mac.py --file "$H264_FILE" --port 7791 --tls-cert /tmp/mirage-test-cert.pem --tls-key /tmp/mirage-test-key.pem
```

```bash
"$HDC" -t "$DEV" rport tcp:7791 tcp:7791
```

mock 启动会打印证书 SHA-256 指纹。配对链接中的 `fp` 替换为该 64 位十六进制值；`id` 必须是 UUID：

```text
mirage://pair?v=1&host=127.0.0.1&port=7791&fp=<64位hex>&id=11111111-2222-3333-4444-555555555555&name=MockMac
```

选择 Wi-Fi 后导入该链接再连接。改错一位指纹应被拒绝，不能有 HELLO 外发。临时测试私钥不能加入仓库。

## 日志、截图与 UI 验收

```bash
"$HDC" -t "$DEV" shell hilog -x | grep -i mirage
```

```bash
"$HDC" -t "$DEV" shell snapshot_display -f /data/local/tmp/shot.jpeg
```

```bash
"$HDC" -t "$DEV" file recv /data/local/tmp/shot.jpeg /tmp/shot.jpeg
```

```bash
"$HDC" -t "$DEV" shell uitest dumpLayout -p /data/local/tmp/layout.json
```

```bash
"$HDC" -t "$DEV" file recv /data/local/tmp/layout.json /tmp/layout.json
```

先从新 UI 树取控件边界，再使用 `uitest uiInput click`／`drag`／`longClick`；不要复用旧版竖向工具条、固定平板分辨率或缩放截图的坐标。模拟器 CLI 也可用 `-instance '<实例名>' -uiLayout -i` 查看当前控件。

重点检查：横竖屏与安全区、手动弹窗草稿关闭／保存、发现／导入按钮、输入／键盘／调试状态色、单面板精简／展开、收起 3 秒后的无底图齿轮，以及重连页的“立即重连／结束投屏”。输入法遮住操作时先收键盘；当前工具条为横排，收起按钮在右端。

真实输入检查可在停止原服务后运行不注入桌面的自检服务：

```bash
/Applications/Mirage.app/Contents/MacOS/mirage-helper --serve-selftest --tls --seconds 30
```

配对 Wi-Fi 7778 后，日志中的 `input_pointer`、`input_key`、`input_text`、`input_release_all` 用于核对协议。实际桌面注入另需辅助功能授权；真机还应覆盖双指滚动／捏合、中文 IME 组合输入和手写笔能力，不能用单点模拟器点击代替。

## 旋转与 UDP 弱网检查

旋转监听使用 `windowSizeChange`，更新 HELLO 的尺寸与方向；自动分辨率下 Mac 重建虚拟屏，客户端在等待窗口内恢复并重建解码器。固定分辨率与屏幕比例不同可有黑边，不把它单独判为方向失败。

UDP 丢包注入要连接真实的 **Wi-Fi TLS** 通道；TCP／AOA 可靠流不受 UDP 丢包变量影响。先停止当前真实服务，独立启动测试 helper：

```bash
MIRAGE_UDP_LOSS=0.03 /Applications/Mirage.app/Contents/MacOS/mirage-helper --mode extend --port 7777 --fps 60 --wifi --auto-size --position right
```

在约 30 秒观察窗口内核对：通道显示 Wi-Fi UDP，NACK 计数随丢包增长，帧持续交付，认证失败计数保持 0；结束后停止该测试进程并恢复普通服务。本地 mock、静止画面或模拟器数据不作为吞吐／延迟承诺。

旧阶段验收保存在 [H1 验收记录](../docs/superpowers/plans/2026-11-15-mirage-harmony-h1-acceptance.md)，其测试数字和坐标仅代表当时环境。
