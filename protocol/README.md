# Mirage 协议 v1

控制消息与回退视频使用可靠字节流（TCP／TLS 或 USB AOA）：

```
[u32 length][u8 type][payload]
```

- 大端；`length = 1 + payload.length`，不含自身。
- `payload` 上限 8 MiB，因此 `length` 最大为 8 MiB + 1；超限视为协议错误。
- 未知 `type` 必须忽略，不得断开连接。

## 消息类型

| type | 名称 | 方向 |
|---|---|---|
| 0x01 | HELLO | 客户端 → Mac |
| 0x02 | SESSION_CONFIG | Mac → 客户端 |
| 0x03 | VIDEO | Mac → 客户端 |
| 0x04 | INPUT（v1.1） | 客户端 → Mac |
| 0x05 | FEEDBACK | 客户端 → Mac |
| 0x06 | CTRL | 双向 |
| 0x07 | PING / PONG | 双向 |
| 0x08 | BYE | 双向 |
| 0x09 | KEY（v1.1） | 客户端 → Mac |
| 0x0A | TEXT（v1.1） | 客户端 → Mac |
| 0x0B | SCROLL（v1.1） | 客户端 → Mac |
| 0x0C | UDP_CONFIG | Mac → 客户端 |

协商 UDP 后，视频分片走下述独立数据报；HELLO、配置、输入、反馈等消息仍使用可靠流，UDP 不可用时视频回退可靠流。字段布局以本文件、[vectors.json](vectors.json) 和 Mac／Android／HarmonyOS 三端编解码实现共同核对；[最初设计 §5](../docs/superpowers/specs/2026-11-13-mirage-design.md) 是历史设计参考。

## 输入消息（v1.1）

INPUT（0x04）：`u16 count` + `count × 32B`；`count` 1..32。每个采样：

```
u8 kind; u8 pointer_id; u16 buttons; f32 x, y, pressure, tilt_x, tilt_y; u64 ts_us
```

`kind`：1 down、2 move、3 up、4 cancel、5 hover。`x`/`y` 为归一化坐标（0..1，相对视频内容区，左上原点）。

KEY（0x09）18 字节：`u8 action`（1 down, 2 up）、`u8 modifiers`（bit0 Shift、bit1 Control、bit2 Option、bit3 Command、bit4 Caps Lock、bit5 Fn）、`u8 flags`（bit0 repeat、bit1 from IME）、`u8 reserved`、`u16 keycode`（Android KeyEvent）、`u32 unicode`（0 表示无）、`u64 ts_us`。

TEXT（0x0A）：`u16 byte_len`（UTF-8，1..4096）+ 文本 + `u64 ts_us`。

SCROLL（0x0B）20 字节：`u8 phase`（1 begin, 2 change, 3 end）、`u8 flags`（bit0 Command、bit1 precise）、`u16 reserved`、`f32 dx, dy`、`u64 ts_us`。

SESSION_CONFIG 末尾追加 `u8 input_caps`：bit0 指针、bit1 键盘、bit2 文本、bit3 手写笔、bit4 压感、bit5 倾斜；缺省（旧 11 字节）视为 0。

## UDP 视频数据报

TLS 控制通道完成协商后，视频可改走 UDP。当前每个数据报包含 **24 字节大端头**和载荷：

```text
u32 seq; u32 frame_id; u16 frag_idx; u16 frag_count;
u8 flags; u8 reserved; u16 payload_len; u64 captureTsMicros
```

| 偏移 | 字段 | 字节数 |
|---|---|---|
| 0 | `seq` | 4 |
| 4 | `frame_id` | 4 |
| 8 | `frag_idx` | 2 |
| 10 | `frag_count` | 2 |
| 12 | `flags` | 1 |
| 13 | `reserved` | 1 |
| 14 | `payload_len` | 2 |
| 16 | `captureTsMicros` | 8 |

加密视频分片的明文上限为 1200 字节，密文载荷额外包含 16 字节认证 tag；`payload_len` 记录含 tag 的密文长度，最大为 1216 字节，加上头后数据报最大 1240 字节。认证附加数据（AAD）覆盖完整 24 字节头。

`captureTsMicros` 是帧的采集时间戳，同一帧各分片携带相同值，用于恢复 UDP 视频的 e2e／p95；控制数据报的该字段默认为 0。旧计划中的 16 字节头不代表当前格式，三端与测试向量必须保持一致。

`flags`：bit0 SOF、bit1 EOF、bit2 KEY、bit3 NACK、bit4 HELLO、bit5 parity。NACK 时 `frag_idx` 为 bitmap 起始分片，`frag_count` 为 bitmap 字节数，载荷为 bitmap。FEEDBACK（0x05）为 28 字节，UDP_CONFIG（0x0C）为 40 字节。

## 测试向量

[vectors.json](vectors.json) 中的 `hello.hex` 是完整可靠流帧（含长度前缀）；`video.headerHex` 是 type + 18 字节 VIDEO 头的前缀样例；`udp.datagram.hex` 和 `udp.nack.hex` 的数据报都以 24 字节 UDP 头开头。Mac、Android、HarmonyOS 的实现都必须按当前向量解析相同字节。

INPUT 向量包含超出 0..1 的浮点坐标，用于编解码校验，不是实际手势坐标示例；线上输入仍按视频内容区生成归一化坐标，服务端注入时限制到该范围。