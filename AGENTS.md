# Mirage — 项目级 Agent 规范

把 Android／HarmonyOS 平板或手机用作 Mac 的扩展屏或镜像屏。现有实现包括 Wi-Fi TLS 与 UDP 视频、USB AOA、触控／键盘／手写笔输入、AUTO 回退和回切、重连与旋转适配；不再处于 M0–M1 只做镜像的阶段。

## 交流与文档

- 默认使用中文交流。
- 设计／计划等过程文档不随实施进度提交；全部工作结束、验收通过后统一同步。
- 过程文档放 `docs/`，使用日期命名；长期使用说明保持稳定路径。
- 历史计划保留当时步骤和验收数据。当前操作见 [README](README.md)，现行 UI 见 [设计与验收记录](docs/2026-12-02-native-ui-redesign.md)。

## 模块地图

修改模块前先读对应规范或操作文档：

| 目录 | 内容 | 参考 |
|---|---|---|
| `android/` | Kotlin／Compose 客户端，会话、解码、输入、UI | [android/AGENTS.md](android/AGENTS.md) |
| `harmony/` | ArkTS／ArkUI 客户端，C++ 解码、USB 与 UDP 桥 | [harmony/TESTING.md](harmony/TESTING.md) |
| `mac/` | Swift 协议库、采集 helper、菜单栏 App | [mac/AGENTS.md](mac/AGENTS.md) |
| `protocol/` | 帧格式、消息定义、跨语言测试向量 | [protocol/AGENTS.md](protocol/AGENTS.md) |
| `tools/` | 构建、联调工具与 AOA 桥源码 | [tools/AGENTS.md](tools/AGENTS.md) |
| `docs/` | 现行参考、历史设计、计划和验收记录 | [docs/AGENTS.md](docs/AGENTS.md) |

## 跨模块硬约束

- 实际协议变更必须同步 `protocol/README.md`、`protocol/vectors.json`、Mac／Android／HarmonyOS 三端实现及对应测试。
- 核对线格式时读 [protocol/README.md](protocol/README.md)、向量和现行编解码代码；历史设计不能覆盖后续已验收的实现。未定的兼容性或产品语义再与用户确认。
- 共享行为变更（配置、输入、重连、分辨率协商）须检查服务端与两个客户端。
- Android 保持纯 Kotlin／Java、不引入 native 库；鸿蒙已有 AVCodec／USB／UDP native 桥，不混淆两端约束。
- 系统同一时间只允许一块 Mirage 虚拟显示器。
- 保持用户本机签名配置原样，尤其 `harmony/build-profile.json5` 不纳入提交；临时原型、截图、编辑器配置、MCP 配置与构建缓存也不提交。

## 工具链

[docs/agent-tooling.md](docs/agent-tooling.md) 说明可选 Skills／MCP 的用途及前置条件。以当前会话实际暴露的工具和本机配置为准，不假定克隆仓库就有 `.mcp.json`、技能目录或版本锁。

## 构建与测试

常规构建、安装和端口转发使用根目录 `Makefile`：

| 命令 | 作用 |
|---|---|
| `make build` | Mac、Android、AOA 桥与鸿蒙 HAP |
| `make test` | Swift、Android 单测及鸿蒙测试入口 |
| `make connect.android` | Android TCP 回环反向转发 |
| `make connect.harmony` | 鸿蒙 TCP 回环反向转发 |
| `make install` | 安装 Mac App、APK 和 HAP |

使用 `DEVICE`／`HDC_DEVICE` 显式选择设备；无鸿蒙设备时测试 HAP 仍构建，设备步骤跳过，有设备的执行失败必须传播。

开始实现前检查工作目录和 Git 状态，再运行相关模块的快速编译；文档修改只需核对引用、命令与代码事实，不必启动模拟器或重跑全量构建。UI 改动需要实际操作确认；无法运行时明确说明验证范围。
