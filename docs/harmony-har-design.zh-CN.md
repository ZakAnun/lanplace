# 蓝域 · HarmonyOS 模块化与再提审设计

2026-12-12 · B 方案已选，具体落地情况见[迁移记录](har-migration-plan.zh-CN.md)。配套[产品场景与验收](product-review-plan.zh-CN.md)。本设计覆盖手机端现有能力及首版三个任务。架构调整本身不能解决审核意见，交付以真实用户可完成的任务为准。

## 范围与取舍

A 保留单 entry，迁移少但目录约束容易绕过。选定 B，单 Entry HAP 加本地 HAR，以编译依赖隔离功能，沿用现有包名、签名和升级路径。C 增加 HSP，当前没有多个 HAP 共享或独立动态加载需求，暂缓。无新增账号、后端、后台扫描和权限扩张。暂不做收藏、电量和多端适配。拒绝只移动目录、重复创建扫描器或丢失旧工作台能力的交付。

基线取工作区 build-profile.json5 的 target 26.0.0、compatible 6.1.1(24)，实施前用实际 DevEco SDK 校验两个产品配置。README 已过时。保留未提交的签名与截图脚本改动，不把机器路径或密钥写入新模块。

## 模块依赖与所有权

以下名字为建议。每行一个本地模块，按迁移阶段创建。箭头只向下，基础特性之间通过 entry 调度，禁止相互导入。

| 模块 | 内容与公开接口 | 直接依赖 |
|---|---|---|
| entry | EntryAbility、隐私同意、导航栈、权限交互、创建并注入服务、跨功能事件 | 下列全部 |
| features/nearby | HomeInventory、列表、雷达、筛选、设备选择、工作台、GATT 与 LAN 操作、会话日志 | connectivity、foundation |
| features/diagnostics | 环境检查、目标选择、两点采样、建议、生成报告草稿 | connectivity、foundation |
| features/reports | 报告列表、详情、复查入口、对比、分享预览、删除、RDB 实现 | foundation |
| commons/connectivity | BLE、mDNS、GATT、LAN 适配器，扫描会话、设备快照、广播缓冲、连接状态、设备事件 | foundation |
| commons/foundation | 主题、布局、通用值类型、跨模块报告草稿与复查请求、时钟与日志接口 | 无工程依赖 |

每个 HAR 在根 build-profile 注册，由消费者 oh-package.json5 显式声明本地依赖，通过 Index.ets 白名单导出构造函数、契约、页面构建入口。资源跟随所有者并加模块前缀，权限统一核对最终 HAP 合并结果。禁止跨模块 src 深层导入、跨层相对路径和循环依赖。CI 同时检查清单和源码 import。HAR 内部不反向读取 entry 资源。

HomeInventoryCoordinator 当前调用 AdvertHistory、ScanFilter、GattFacade。拆出连接状态查询和广播流到 connectivity，筛选规则归 nearby。保持工作台和发现同模块，避免彼此导入。LogEventBus 由 entry 注入日志接收接口，内存实现归 nearby，连接模块只发事件。原静态门面作为过渡代理转发到唯一实例，最后一个调用方迁移后删除。设备键只在当前会话解析，失效时提示重新选择。

## 功能内部与数据流

- presentation 负责 ArkUI 和 ViewModel。页面传入用户事件，ViewModel 暴露只读视图状态和一次性效果。页面不得直接访问 data 或平台扫描 API。
- domain 定义用例、实体、仓储接口和失败类型。仅依赖纯 ArkTS 契约，禁止 Kit、UI 装饰器、Context 和具体数据实现。data 实现接口，映射平台错误。各功能工厂负责内部组装，entry 以构造参数注入外部接口，不引入 DI 框架。简单显示组件无需建空仓储。
- 检查示例为页面 → CheckViewModel → RunCheck → diagnostics/domain 仓储接口。diagnostics/data 实现该接口，调用 connectivity 导出的扫描契约，connectivity 无需引用业务模块。拒绝授权、蓝牙关闭、扫描启动失败、零结果、取消、超时分开表示。通过资源映射中文和英文。权限弹窗由前台 UI 响应用户操作，拒绝蓝牙不阻断打印机检查。
- 保存时 diagnostics 发出 ReportDraft，entry 调用 reports 的 SaveReport，成功返回记录 ID，失败保留草稿供重试。复查时 reports 发出带原记录 ID 和检查类型的请求，entry 打开 diagnostics，重新确认目标，再保存新记录并返回对比。旧记录缺失时仅展示新结果。

## 生命周期与持久化

EntryAbility.onCreate 组装每个 Ability 的服务，前台同时仅允许一个扫描任务。普通发现离页停止并保留快照。进入测量先释放发现，再开始独立采样。测量流程内换步骤保持任务，离开流程或 onBackground 取消当前段并释放监听和计时器。onDestroy 兜底释放连接、订阅与存储。停止幂等，用递增会话号过滤旧回调，回前台由用户重启。工作台查看历史不自动恢复扫描。GATT 连接独立于扫描，维持既有显式连接策略。

A、B 各 20 秒，仅统计当前目标新回调，少于 5 个样本或四分位区间重叠按产品文档处理。测试注入时钟与固定样本，实机校准后再定阈值。UI 限频与原始样本计数分离。

Preferences 保留隐私标记。reports 独占本地关系库，已从 v1 迁移到 v2，按 ID 主键保存时间、类型、步骤状态、统计、可选备注和可空来源记录 ID。事务写入，删除来源时解除关联，不级联删除复查结果。按时间分页，升级做版本迁移，失败保留旧数据。默认无设备键、SSID、IP、广播、特征值及原始日志。分享需预览，默认排除备注。backup_config.json 允许其他数据备份，同时排除整个 EL2 数据库目录。同步中英文隐私文本与市场说明。

## 迁移与放行条件

| 阶段 | 交付与验证 |
|---|---|
| 0 基线 | 记录双产品构建、现有 Hypium 和 lint 结果，真机录制发现、工作台、横屏、日志导出。确认现有后台处理和权限表现 |
| 1 公共能力 | 先抽 foundation，再抽 connectivity，原页面通过代理运行。迁移解析、RSSI、GattWriteQueue 等测试并注册各模块 List.test。验证重复启停、延迟回调、连接状态和无重复扫描 |
| 2 现有业务 | 将发现与工作台移到 nearby，提取 ViewModel。先保留现有 Router 壳，独立提交切换 Navigation，验证返回栈、设备参数、隐私门禁、横竖屏和日志导出后移除旧入口 |
| 3 首版任务 | diagnostics 先接环境自检，再做两点测量。reports 接保存与复查，最后切换首页。覆盖无外设、拒权、打断、样本不足、删除重启、分享取消、数据库升级失败 |
| 4 发布 | 每个产品编译 Debug 与 Release，校验依赖图、资源、签名包权限、测试数据隔离、升级安装和备份恢复。按产品文档真机复核截图与说明 |

每阶段单独提交且保持可构建。旧入口在替代路径通过测试前保留，失败回退当阶段代码，已写入的数据库保留，不以清库回滚。现有测试不得静默移除。实现者可自行决定内部类名、目录细节和批处理大小。

## 鸿蒙规范复核记录

下列是文档与源码的静态对照。官方建议、项目选择和必须实测的事项分开记录，不能据此宣称通过审核。

| 官方依据 | 当前判断和项目选择 |
|---|---|
| [分层架构](https://developer.huawei.com/consumer/cn/doc/best-practices/bpta-layered-architecture-design/) 与 [HAR](https://developer.huawei.com/consumer/cn/doc/harmonyos-Guides/har-package/) | 三层方向与 B 一致。五个 HAR、MVVM 和依赖白名单为本项目选择 |
| [路由选型](https://developer.huawei.com/consumer/cn/doc/harmonyos-faqs-V14/faqs-arkui-299-0000001971846741-V14/) | 已由 Router 迁移为 Home 持有的 Navigation/NavPathStack，设备和工具页面作为 NavDestination |
| [状态管理](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-Guides/arkts-state-management-overview/) | 现有 @State 页面保留至迁移，新页面采用 @ComponentV2 与 @Local，复杂对象按需 @ObservedV2 和 @Trace。新旧边界传普通快照与回调，逐组件验证 |
| [UIAbility 生命周期](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-Guides/uiability-lifecycle/) | 区分页面隐藏与应用后台。检查现有 onDestroy 仅记录日志的路径，补资源释放测试 |

补充复核

- [权限使用原则](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/app-permission-mgmt-overview/)要求最小化。module.json5 声明 ACCESS_BLUETOOTH、INTERNET、GET_WIFI_INFO。核对蓝牙用途说明覆盖扫描和用户主动连接，Wi-Fi 名称不可读时不阻塞检查，移除展示需求时复查权限必要性。
- [备份恢复配置](https://developer.huawei.com/consumer/cn/doc/harmonyOS-Guides/app-file-backup-extension/)支持 excludes。实测报告库目录匹配，含事务日志和共享内存文件。EntryAbility.onBackground 已调用 stopForBackground，接入新会话管理后保留等效行为。

尚待实施验证的项目包括 API 24 可用性、权限声明与实际调用、备份排除规则、数据库迁移、ArkTS 编译、真机性能和无障碍。code-linter.json5 排除测试目录，须另跑 Hypium。以无新增 lint 错误、测试全通过、真机大字体及深色模式下关键操作可达为项目放行条件。
