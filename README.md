# 蓝域 · BlueScopes

HarmonyOS 手机应用，提供附近设备发现、蓝牙配件信号对比、打印服务检查和本机报告。工程采用 Stage 模型，目标 SDK 26.0.0，兼容 6.1.1(24)。

## 使用路径

- 首页 → 检测与报告 → 蓝牙环境检查或打印机发现检查。手动发起约 10 秒的检查，打印机检查独立于蓝牙授权。未发现服务不代表设备离线。
- 首页 → 检测与报告 → 对比两个摆放位置。搜索并选择一个持续广播的配件，在 A、B 各测 20 秒。每段至少 5 个有效样本。结果仅表示手机接收情况，不估算距离。
- 结果 → 保存报告 → 我的报告。可再检查、查看前后摘要、预览分享、单条删除或清空。报告库与内存日志分开。分享摘要不含用户备注。
- 附近设备 → 工作台。按设备类型展示广播、GATT、网络和会话日志。局域网发现仅覆盖主动宣告的受支持服务，不代表全部终端。

## 模块与开发

| 模块 | 职责 |
| --- | --- |
| entry | UIAbility、导航、隐私同意、权限和模块组装 |
| commons/foundation | 主题、窗口状态、报告传递契约 |
| commons/connectivity | 扫描会话、BLE、mDNS、GATT、广播缓冲、局域网适配 |
| features/nearby | 雷达、筛选、设备工作台、会话日志、发现视图模型 |
| features/diagnostics | 环境检查与分段信号测量 |
| features/reports | RDB、复查记录、分享预览和删除 |

使用 DevEco Studio 打开根工程，配置本机签名。修改前阅读 [ArkUI 规则](AGENTS.md)。项目依赖通过各模块的 Index.ets 公开。请勿提交签名材料、模拟数据或生成目录。

安装 RTK，使用 DevEco 自带工具链。非默认安装位置可设置 DEVECO_HOME 指向 DevEco Studio 的 Contents 目录。

```bash
rtk node --test scripts/*.test.mjs
rtk node scripts/verify_radar_layout_local.mjs
rtk bash scripts/verify_modules.sh
```

完整脚本逐模块核对 Hypium 的实际结果，再构建 HAR 和两种产品的 Debug、Release HAP。设备测试需单独执行。发布前验证前后台打断、权限拒绝与恢复、真实 IPP 和 BLE、报告持久化、备份恢复、横竖屏和系统分享。对照[产品验收](docs/product-review-plan.zh-CN.md)、[架构设计](docs/harmony-har-design.zh-CN.md)与[迁移计划](docs/har-migration-plan.zh-CN.md)。
