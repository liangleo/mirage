# 协议 — 修改规则

控制消息和回退视频通过可靠字节流传输：`[u32 length][u8 type][payload]`，大端，`length = 1 + payload.length`。payload 上限 8 MiB。协商后的 UDP 视频使用独立数据报，不套用此流封包。

## 不变量

- 未知消息 `type` 必须忽略，不因未知类型断开连接。
- 当前 UDP 头为 24 字节，包含采集时间戳；字段和加密长度以 [README](README.md)、[vectors.json](vectors.json) 与三端实现共同核对。
- [最初设计](../docs/superpowers/specs/2026-11-13-mirage-design.md) 是历史参考，不替代后续已验收的线格式。
- 可靠流新增字段按现有兼容约定追加，旧端忽略未知尾部；破坏性变更必须升级版本并同步三端。

## 实际协议变更

1. 更新本目录 `README.md` 的字段说明。
2. 更新 `vectors.json`，完整流帧包含长度前缀，UDP 向量使用当前头格式。
3. 同步 `mac/`、`android/`、`harmony/` 的编解码与相关 native 桥。
4. 运行三端对应测试并核对跨语言向量；根目录 `make test` 提供统一入口，鸿蒙设备选择见 [测试说明](../harmony/TESTING.md)。

仅校正文档与现有实现的出入时，可以只修改文档；不得为配合旧文档而更改已验收的线协议。
