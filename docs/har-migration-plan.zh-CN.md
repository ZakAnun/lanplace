# 蓝域 HAR 迁移 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 先恢复可信基线，再逐个隔离共享能力和功能，保持旧版可用。
**Architecture:** 一个 Entry HAP、五个本地 HAR。入口只负责组装和路由，模块内 MVVM，仓储实现随消费功能。
**Tech Stack:** ArkTS、ArkUI、Hvigor、Hypium、Node.js。
**Spec:** [分层设计](harmony-har-design.zh-CN.md) · [产品验收](product-review-plan.zh-CN.md)

## 工作区进度

已建立 Entry + 五个 HAR，切换 Navigation，迁移附近设备和工作台，新增检测、信号对比与报告。下列步骤保留原始设计路径，最终文件位置以 README 模块表和各模块 src/test/List.test.ets 为准。原定放在 entry 的单测已移至相应模块。单元测试和构建不能替代真实设备验收。

- 实现选择：保留原有 V1 页面，新增检测、报告面板使用 V2。设备权限与平台调用通过 entry 的 DeviceCheckSource 接入，蓝牙和 mDNS 底层在 connectivity，历史扫描门面保留以兼容旧工作台。
- 已知限制：存储的是当时语言的报告摘要，不支持自动翻译历史记录。IPP 按解析地址合并，不能据此判断物理打印机数量。报告库已由 v1 迁移至 v2，保留旧摘要并增加结构化步骤、解析进度和位置统计。
- 复查整改：已统一 ScanSession 所有权，增加 mDNS 解析等待/失败状态，提取诊断 ViewModel、UseCase 和仓储接口，报告增加 CheckKind、CheckState、CheckMetrics。面板显示恢复结果、上次结果和 IPP 工作台入口。
- 架构复审整改：nearby、diagnostics、reports 的 presentation 已移除具体 data 依赖。reports 完成 domain/data/presentation 分层。依赖检查器增加未分层文件及 presentation 层规则。旧 TestAbility UI 套件从默认设备 CI 隔离，改由可重复运行的设备脚本覆盖主路径。
- 发布前仍须验证运行中撤权、实机采样频率、升级和备份恢复、分享取消、断电重启、横竖屏和大字体。核对在线隐私页面和市场截图。未做发布或送审。

## Global Constraints

手机 Stage，target 26.0.0，compatible 6.1.1(24)。保留 default、release 产品与原有签名。无新权限和后台扫描。每项先见红再改，再验证并独立提交。修改根配置时仅暂存本次模块注册，禁止带入本地签名。每个新 HAR 的配置包含 build-profile.json5、hvigorfile.ts、oh-package.json5、src/main/module.json5、Index.ets，消费者声明 file 依赖，更新锁文件。

## Review Focus

1. 本地环境缺少平台解码器时不能让名称断言静默失败。
2. 跨包导入或平台依赖进入领域层应阻断合并。
3. 上一轮回调迟到不得污染新扫描。
4. 横屏或返回栈变化不能重复创建会话。
5. 删除报告、撤权、升级或恢复备份后不应出现旧敏感信息。

## 0 · 基线修复

- [x] 运行 rtk node scripts/verify_radar_layout_local.mjs。19 项后旧 common/RadarDeviceLayout.ets 路径触发 ENOENT。
- [x] 运行 rtk hvigorw --mode module -p module=entry@default -p product=default test --no-daemon。构建成功但日志出现 parses_complete_local_name 和 mergeScanResult_prefers_advert_name 断言失败。
- [x] 在 scripts/verify_radar_layout_local.mjs 将布局映射到 shared/layout、权限到 shared/platform、解析器到 shared/ble，发现组件、协调器和合并逻辑分别定位 features/discovery 的 presentation、data、domain。逐条验证后续断言，不能删除失败检查。
- [x] 用 entry/src/test/BleAdvertParser.test.ets 分离验证原始字节切片和 util.TextDecoder 的本地支持，补中文、多字节截断和空名称。对照设备结果决定修正实现或注入本地解码适配，不用固定返回值替代解码。
- [x] 重跑两个命令，核对 Hypium 逐项结果和注册清单，失败数须为零。记录两产品 debug/release assembleHap 和 lint 基线，单独提交修复。

## 1 · 依赖防线和 foundation

- [x] scripts/check-har-boundaries.test.mjs 构造反向引用、兄弟功能引用、导入 src、循环、domain 引用 Kit、合法公开导出六类夹具。rtk node --test scripts/check-har-boundaries.test.mjs 应先因无检查器失败。
- [x] scripts/check-har-boundaries.mjs 实现 checkGraph(root) 返回违规文件与规则，检查 JSON5 清单与 ArkTS 导入及再导出。测试通过后接入仓库验证脚本，违规退出非零。
- [x] 先让 entry 通过 foundation 引用 AppleTheme 和 WindowLayoutStore 并验证缺包失败。创建 commons/foundation，移动通用主题和窗口尺寸状态。雷达几何、选择面板尺寸保留到 nearby，避免公共包承载业务。迁移引用和测试，运行依赖检查、模块测试和 entry 构建后提交。

## 2 · connectivity

- [x] commons/connectivity/src/test/ScanSession.test.ets 用假时钟和假传输验证连续 stop、旧回调、撤权、后台取消、扫描与 GATT 独立。确认缺少实现时失败。
- [x] 在 src/main/ets/ScanSession.ets 实现 start(request, listener) 返回带 stop() 的句柄，停止先失效令牌再解监听。entry 的 EntryAbility 创建唯一实例并注入，保留 stopForBackground 行为。
- [x] 分批移动 shared/ble、发现传输、广播缓冲、GATT 和 LAN 平台适配。解析器返回无名称结果，由 UI 填本地化名称。迁移相应 Hypium 用例和 List.test.ets，旧门面仅转发。验证扫描、断连和工作台后提交。

## 3 · nearby 和导航

- [x] features/nearby/src/test/InventoryViewModel.test.ets 先覆盖拒权仍可使用 LAN、过期设备键、返回时保留快照。再从 HomeInventory 提取 InventoryViewModel 和用例，移动工作台、筛选、日志和雷达。无旧调用后删除代理。
- [x] 先录制旧路由用例。entry/src/main/ets/pages/Home.ets 承载 Navigation，入口构建 NavPathStack，设备页仅传会话键。更新 main_pages.json。用横竖屏、连续返回、隐私拒绝、日志导出测试验证，再单独提交导航切换。

## 4 · diagnostics 与 reports

- [x] features/diagnostics/src/test/RunCheck.test.ets 先覆盖未启动、零结果、超时与取消。实现 domain/RunCheck.ets 及 data 内仓储实现，调用 connectivity，不反向引用。
- [x] SignalComparison.test.ets 先覆盖 4/5 样本、区间重叠、目标变化与中断，再实现 SignalComparison.ets 两段各 20 秒采样，验证 −78 到 −64 dBm 差值为 +14 dB。
- [x] reports 的 Hypium、SQLite 迁移夹具和设备 UI 自动化共同验证事务失败、来源删除、备注脱敏、RDB v1→v2、保存与复查，entry 组装首页。按设计配置备份排除。系统分享面板和备份恢复仍需最终设备验收。

## 5 · 发布复核

- [x] 各模块运行 Hypium，检查实际失败数。双产品分别用 -p product=<产品> -p buildMode=<模式> assembleHap 验证，检查权限、模拟数据和依赖图。无可用签名或设备时记录未验证项。
- [ ] 按产品文档复测真实 BLE、IPP、无外设路径，更新 README、隐私文案和市场说明。API 26 模拟器已通过无 Wi-Fi、保存、重启复查和附近设备 mock 路径；真实外设、系统分享和备份恢复仍未验证。
