# Agent 工具链（Skills／MCP）

本文说明可选的开发辅助工具。它们不属于 Mirage 的运行时依赖，也不是构建项目的前提；构建以根目录 Makefile 和各平台 SDK 为准。`tools/aoa_bridge.c` 编译出的 USB 桥随 Mac App 打包，不属于此处的 Agent 工具。

## 配置边界

- `.mcp.json`、`.claude/`、`skills-lock.json` 是本机配置，当前由 Git 忽略；克隆仓库不能假定这些文件或插件已经存在，也不要把其中的凭据、路径和权限配置提交。
- 每次任务以当前会话实际列出的 Skills／MCP 工具为准；工具未加载或断开时，使用已有 SDK 命令完成同等检查。
- 在所用客户端的 MCP 管理界面批准并重载连接；交互式 `claude` 终端的管理命令不一定适用于桌面或 SDK 会话。

## 设备操作

| 平台／用途 | 可选辅助工具 | 无插件时的路径 |
|---|---|---|
| Android 点击、应用启动、截图、日志 | `mobile-mcp` | Android SDK 的 `adb` 与模拟器 CLI |
| Android 构建、设备管理 | `android-pilot` | Makefile／Gradle 与 `adb` |
| HarmonyOS 安装、启动、截图、UI 树 | 按会话可用工具选择 | DevEco Studio 的 `hdc`、`Emulator`，见 [测试说明](../harmony/TESTING.md) |
| Mac 原生窗口验收 | 会话可用的原生 UI 工具 | 系统窗口操作与截图；需要的辅助功能权限由用户授权 |

使用 Android 设备工具前确认 SDK 和 adb 可用。经 `npx` 启动的 MCP 另需满足对应包的 Node.js 要求；这不是 Mirage App 的依赖。

以下是可选的项目级 MCP 配置命令，在交互式 Claude Code 终端中执行，不能作为“当前已安装”的证据：

```bash
claude mcp add mobile-mcp -s project -- npx -y @mobilenext/mobile-mcp@latest
```

```bash
claude mcp add android-pilot -s project -- npx -y android-pilot-mcp
```

## Skills 的选择

先看当前会话可用列表，选择覆盖任务的最少一组；不要同时叠加互相冲突的视觉规范。已有参考来源包括：

| 用途 | 可选参考 |
|---|---|
| Android 视觉与组件设计 | [android-design](https://github.com/charliesbot/android-design)、[mobile-android-design](https://github.com/wshobson/agents) |
| Compose 边到边与 IME | [android/skills](https://github.com/android/skills) 的 `edge-to-edge` |
| 明确的 XML 页面迁移任务 | 同来源的 `migrate-xml-views-to-jetpack-compose` |
| 共享设计令牌与组件规范 | [design-system-patterns](https://github.com/wshobson/agents) |

本机可能通过 `.claude/skills/`、其他技能目录或插件缓存加载；位置与版本由实际安装方式决定。仓库没有可供新克隆环境恢复的已跟踪技能锁文件，不再要求运行某个固定的实验安装子命令。

## 使用与验收

- 构建和单测先用 Makefile／Gradle／Swift／hvigor；设备操作再选择已连接的工具，避免为验证而安装无关插件。
- Android 与鸿蒙分别使用 APK 与原生 HAP；Android 工具不能替代鸿蒙的 hdc／ArkUI 验证。
- UI 变更要实际操作并核对画面与控件状态，不能只用编译或单测通过代替；权限不足或设备不可用时明确说明范围。
- 模拟器不验证物理 USB/AOA 插拔；该项保留给真机。
- 如需从 Figma 读取规格，先确认连接与文档权限；工具不可用时使用用户提供的截图、数值或已批准原型，不推测当前席位或收费政策。
