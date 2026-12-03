# tools — 联调与验证脚本

构建脚本、联调服务和探针属于开发工具；`aoa_bridge.c` 是例外，其编译产物 `mirage-aoa` 随 Mac App 打包，属于 USB/AOA 运行时组件。

- `mock_mac.py` / `mock_client.py`：模拟两端联调。
- `verify/`：一次性 Swift/ObjC 探针（采集、虚拟屏、编码能力验证）。
- `build_app.sh`、`make_icon.swift`、`gen_testpattern.sh`：构建与素材脚本；常规打包走根目录 `make app`，以应用 Makefile 的签名选择。
- `aoa_bridge.c`：通过 libusb 桥接 USB accessory 与 helper 回环通道，静态链接 libusb。
- `test_makefile.py`／`test_mock_mac.py`：工具回归测试；前者用临时假 hdc／hvigor 检查无设备保护，不依赖真实设备。

约定：

- 脚本必须可重复运行，默认不修改源码或安装到系统目录。
- 一次性探针验证完即可保留，但不要再加抽象层；需要长期使用才考虑并入 `Makefile`。
- 新脚本用绝对路径或 `$(git rev-parse --show-toplevel)` 定位仓库，不依赖调用时的 cwd。
- 涉及设备/屏幕的脚本先检查前置条件（adb、权限、显示器是否存在），失败给出可操作提示。
- 不把密钥、设备序列号等本地信息写进脚本。