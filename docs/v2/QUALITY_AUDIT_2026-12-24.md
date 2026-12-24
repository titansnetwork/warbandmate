# WarbandMate v2 实现梳理与质量审计（2026-12-24）

> 范围：`addons/` 全部 11 个插件文件夹（宿主 + 10 个伙伴插件）、宿主 UI/设置/搜索/命令系统、本地化与数据边界、规划文档/契约文档、TOC 与测试。
> 方法：用测试桩加载全部插件并导出 manifest/feature/control 清单；子代理分别核对 Altoholic 规划、Integration 规划、实现质量和文档/UI 一致性；逐项修复可客观判定的缺陷与漂移；执行静态检查、无头回归测试和运行日志检查。
> 基线：`python scripts\check_v2.py` 通过（110 个 Lua 文件 / 11 个插件目录）；`lua tests\v2\run.lua` **148 passed, 0 failed**；修改后首次检查的运行日志快照 `2026-12-24 17:22:04`（`Logged: v2.1.0`，Interface 120107）没有 `blocked`/`forbidden`/脚本错误条目，只有 `perf:memory` 诊断（`suppressed=11`）。

## 一、当前实现规模（实测）

| 指标 | 数值 |
|---|---|
| 插件目录 | 11（`WarbandMate` + 10 个 `WarbandMate_*` 伙伴） |
| Lua 文件 | 110 |
| 可见模块 | 55（55/55 可见，无隐藏遗留 `weekly` 注册页） |
| 视图 | 64 |
| Feature | 102（默认开启 12 个，均以被动采集/基础显示为主） |
| Feature 选项 | 177 |
| 显式命令 | 18（另有自动生成的 `/wbm <module-id>` 页面打开命令） |
| 注册服务 | 11：宿主 `collection`、`diagnostics`、`game`、`prices`、`achievements`、`roster`、`ledger`、`professions`、`vendor`；伙伴 `items`、`dungeon` |

分类与页面边界以 `TERMINOLOGY.md` / `CONTRACT.md` 为准：角色（战团汇总、升级）、物品（背包与物品、商人补货、拾取、金币与账本）、探索（地下城与团队副本、地图与传送、任务、日程提醒）、藏品、界面（提示信息、动作条、单位与姓名板、小地图与世界地图、聊天、自动交互、画面与窗口、信息栏）、宏、专业（总览 + 11 个专业子页 + 3 个伴生专业）、设置（关于、配置方案、WarbandMate 设置）。

## 二、规划收口状态

### 2.1 Altoholic 规划（`ALTOHOLIC_GAP_AND_REFACTOR.md`）

Phase 0–3 全部 `[x]`，并在规划文档顶部写明最终范围收敛：

| 阶段 | 状态 | 最终落地范围 / 偏差 |
|---|---|---|
| Phase 0 | 完成 | `roster@1` 单真源服务；`characters` 快照扩展移除隐藏 `weekly` 注册页；DataTable/虚拟列表/缓存/共享首领蒙版优化。实机 perf 基线仍需 `/reload` 后复核。 |
| Phase 1 | 完成 | `summary.account` + `summary.activity`；`inventory.search` 筛选/结果/配方/着色升级；`inventory.currency` 保留账号合计 + `grids.currencies` 矩阵；`tooltip.inventory` 逐存储/角色/公会页签/仓库角色/炉石/配方状态/条数上限（4–12）/货币/资料片。 |
| Phase 2 | 完成 | 邮件/拍卖活动快照（60 邮件/120 在拍）；`grids.equipment` / `grids.reputations` / `grids.professions` / `grids.mythicplus` / `grids.quests`；`quest.log`；`grids.professions` 筛选/材料/跨角色归属；`inventory.guild` 多公会/页签元数据/页签与品质筛选。 |
| Phase 3 | 完成 | `achievements.matrix` 分片扫描；Agenda 提醒列表 + 月历；`/wbm search`、邮件收件人补全、商店/AH 配方着色；不做项已写入 `ARCHITECTURE.md`。 |

明确不伪造 / 按设计不做：

- Tooltip **采集节点计数** 与 **通用物品来源库**：客户端没有可靠的节点→物品 ID API 或完整来源库。
- 公会成员名册/远程装备请求：不做公会通讯框架；`inventory.guild` 聚焦本地公会银行快照。
- 在线账号共享：由 `profiles.sync` 文本导出/导入替代。
- 旧资料片要塞/盟约/天赋/法术书、游戏日历事件接入、第三方库/静态数据库（Altoholic/DataStore）。
- 概览/配方低价值扩展（装备槽筛选、AH 分类树、配方链接按钮）未展开，已在 Phase 1/2 勾选项中标注。

### 2.2 第三方整合规划（`INTEGRATION_DESIGN.md`）

| 来源 | 最终状态 | 说明 |
|---|---|---|
| Ledger（Journalator） | 完成 | `items › economy`；`ledger.summary` / `ledger.auction` / `ledger.vendors` / `ledger.records`；8 个默认关闭的监听 feature（拍卖/商人/制作/任务/拾取/邮件/交易/任务台）；`ledger.maxEntries` 500–5000（默认 2000）、`ledger.ignoreTransfers` 默认开、清空确认；`ledger@1` 服务返回隔离快照；行来源子标签本地化。 |
| Tooltip（TinyTooltip-Remake） | 完成 | 13 个默认关闭 feature：`tooltip.itemid`、`.unitInfo`、`.inventory`、`.ledger`、`.market`、`.cursor`、`.nofade`、`.itemInfo`、`.collections`、`.player`、`.currencyID`、`.questID`、`.achievementID`。 |
| Chat（Chattynator） | 完成（裁剪） | 保留/实现 `chat.timestamps`、`chat.copy`（200 条 + 时间戳）、`chat.classColors`、`chat.itemIcons`、`chat.linkUrls`、`chat.commandHistory`（锁定守卫）、`chat.keepEditBox`、`chat.quickMode`。`chat.restore`、`chat.shortChannels`、`chat.compactText` 按既有测试/决策移除，不再作为回归目标；未保留的还有聊天框整体替换、皮肤、标签页/窗口布局等侵入式行为。 |

## 三、本轮修复的客观缺陷与一致性项

### 3.1 服务快照隔离与状态污染

| 编号 | 问题 | 修复 |
|---|---|---|
| QA24-01 | `Dungeon/Tracker.lua` 的 `GetCharacters()` 把 `isCurrent` 直接写到持久化角色表上，调用方拿到的也是内部表 | 改为 `CopyTable(snapshot)` 后在副本上计算 `isCurrent`；锁定行/角色嵌套字段均隔离 |
| QA24-02 | `Achievements` 读取接口会创建/修改 `db.achievements`，且扫描直接改持久表；消失分类不清理 | 新增 `PeekDB()` 只读访问；`GetCategories`/`GetCharacters`/`GetCharacter` 返回深拷贝且不创建 DB；扫描期间构建新的 `scan.categories` 并在完成时整体替换、清理旧分类 |
| QA24-03 | `Professions` 的 bucket 条目、`Get*Entry`、`GetRecords` 返回内部引用，调用方可改坏存档 | 统一 `ns.CopyTable` 深拷贝 |
| QA24-04 | `Inventory/Service.lua` 的聚合/查询/getter 暴露缓存表；公会页签缺名称时把英文 `Tab N` 写进存档 | `GetAggregated`/`GetAggregatedList`/`Find`/`Query`/`Search`/`GetGuilds`/`GetGuildItems`/`GetGuildTabs` 全部返回深拷贝；内部改用 `GetAggregateCache`/`GetAggregateRowsSorted`；缺失页签名存 `nil`，渲染时本地化回退 `页签 N / Tab N`；移除无效的 `Runtime:SetAutoScan`/`SetBagSkin` |
| QA24-05 | `Ledger` 只有摘要 getter，没有完整流水快照接口供外部安全读取 | 新增 `GetEntries(filter)` 深拷贝快照和本地化来源子标签，测试覆盖快照隔离与本地化子标签 |
| QA24-06 | `Summary` roster 缓存只在 revision 变化时刷新，标签筛选可能读到旧行数据 | 每次 `Refresh` 清空/重建缓存（保留 revision 复用路径的失效修复） |
| QA24-07 | `Agenda` 把收藏/无锁定/非正重置时间的伪锁定行也生成提醒 | 跳过 `shopping`/无 `lockout`/`resetSeconds<=0` 的行，清理重复分支 |

回归：新增 `service getters return isolated snapshots`，覆盖 Tracker 角色/锁定、Achievements 分类/角色/嵌套分类、Inventory 搜索/查询/公会页签/物品、Professions 技能与记录；既有测试同步修正因深拷贝改变的引用断言。

### 3.2 数据边界、术语与行为

| 编号 | 问题 | 修复 |
|---|---|---|
| QA24-08 | 仍有直接读物品字段、资料片名表、堆叠数或链接解析的路径 | Inventory 的链接/名称/拍卖导出清洗、Ledger 的物品名解析与贸易站物品、Collection 资料片标签、Tooltip 物品图标 ID、`GetMaxStack` 等统一走 `UI.Data.ItemProfile` / `UI.Data.ExpansionName` / `UI:FormatMoney`；删除 `Core/Collection.lua` 私有 `EXPANSION_NAMES` |
| QA24-09 | `Vendor.vendor.alerts` 默认值与管理文档的 opt-in 约定不一致 | 默认改为 `false` |
| QA24-10 | 旧术语仍有残留（`账号通用`、`战团共享`、`Warband Shared`、`Warband shared`、`商人售价` 等） | 批量替换为 `账号共享/Account-wide`、`出售价格`、`黑市拍卖行`、`藏品`；`scripts/check_v2.py` 新增禁止 `账号通用`、`战团共享`、`Warband Shared`、`Warband shared` 校验；README/TOC/文档同步 |
| QA24-11 | 聊天输入历史 hook 没有检查聊天消息锁定 | `Chat` 的 `AddHistoryLine` 钩子增加 `IsInChatLockdown()` 守卫并补测试；移除无引用 `GROUP_FILTERS` 和未实现描述 |
| QA24-12 | `Tooltip.inventory` 明细行依赖 `items` 服务存在，导致配方/仓库角色/炉石行在缺少服务时也不显示 | 拆成 `AddStorageItemLines` 与外层 `AddInventoryItemLines`；新增 `listLimit`（4/8/12，默认 4）应用于角色/公会/仓库角色/炉石明细；`tooltip.itemInfo` 文案统一为“物品等级与出售价格” |
| QA24-13 | `Inventory.guild` 缺少页签筛选；公会页签回退文案依赖存档 | 视图增加公会银行页签下拉（全部页签 + 页签名，可与品质筛选组合），补本地化键与测试；页签名渲染时本地化回退 |
| QA24-14 | `UI/Window.lua` 切换子页时未关闭活动弹窗/焦点；`UI/DataTable.lua` 拖拽的 `OnUpdate` 安装/清理不完整 | `ShowModuleSubtab` 前调用 `CloseActivePopup()`/`ClearFocus()`；水平滚动拖拽仅在 `OnDragStart` 安装 `OnUpdate`、`OnDragStop` 清空 |

### 3.3 文档、TOC 与 WoW 机制记录

- 重写 9 个损坏的伙伴 TOC 头部为正确 UTF-8（`## Title: WarbandMate · <Name>` + 中文标题/说明），保留全部文件清单；`WarbandMate_Leveling.toc` 不加载已废弃的 `Shout.lua`。
- `ALTOHOLIC_GAP_AND_REFACTOR.md`、`INTEGRATION_DESIGN.md` 增加顶部实施状态；`ARCHITECTURE.md` 增加 Scope boundaries / non-goals 并补 Ledger、Tooltip 功能清单、DataTable 会话列可见性；`CONTRACT.md` 增加 ledger/vendor 服务、Summary/Grids/Achievements/Agenda 描述、`SetFeatureEnabled`、Manifest 示例修正；`TERMINOLOGY.md` 补缺失页面标题/专业页签列表、修正声誉矩阵账户列命名、更新 Vendor Restock 与 dungeon 多视图；`UI_STANDARD.md` / `COMPONENTS.md` 修正滚动条/首领头像尺寸、delveHelper 默认值、DataTable 模块列表并补全基础控件与业务/数据组件目录；`README.md` / `README.zhCN.md`、`MAP_NOTES_PLAN.md`、`RETRORUNS_BREAKDOWN.md`、`AGENTS.md` 同步现状与版本。
- `WOW_API_NOTES.md`：新增 `WOW-155` 记录 `GetGuildBankItemInfo` 返回值顺序及 `pcall` 包装后的索引偏移（quality 在 `results[6]`）与公会页签英文回退坑；新增 `WOW-154`；修正 `WOW-082`（`dungeon.worldMap` 默认关闭）与 `WOW-139` 的旧术语/资料片解析描述。

## 四、设计取舍、已知限制与后续风险

1. **实机性能基线未完成**：最新可读日志（17:22 保存，用户尚未 `/reload` 刷新）仍只有 `perf:memory`：`WarbandMate` addonKB 在 42–107MB 间大幅波动、`addonKB` 超过 65536 阈值、`suppressed=11`；`WarbandMate_Inventory` 稳定约 12.3MB、`WarbandMate_Dungeon` 约 10.2MB。该轮修复未引入大缓存（反而统一有界快照），但 host 内存摆动来源（Collection/Grid/窗口缓存）仍需在新日志里复核；新部署后请在游戏内 `/reload`，打开主要页面，再检查 `perf:memory` / `perf:list` / `perf:frame`。
2. **历史 `WOW_API_NOTES.md` 文档债**：表内旧条目存在重复编号（`WOW-034/036/037/043/044/060/061/062` 各出现两次）和少量早期乱码行。本轮只保证新增/修改条目的正确性并修正相关旧描述；重编号会涉及历史交叉引用，留作纯文档清理任务，不影响运行时代码。
3. **设计非目标**：Tooltip 采集节点/通用来源库、公会成员名册/远程装备、聊天框整体替换、账号共享、第三方库与静态数据库均明确不做，详见 `ARCHITECTURE.md` Scope boundaries。
4. **保留的入口/兼容性**：现有模块、视图、feature、option ID、`/wbm` 命令、`db.weekly` 兼容数据与存档字段保持兼容；旧 `weekly` 不再注册隐藏页面。

## 五、验证与部署

- 静态检查：`python scripts\check_v2.py` → 通过（110 Lua 文件 / 11 插件目录）。
- 无头回归：`lua tests\v2\run.lua` → **148 passed, 0 failed**（本轮新增 1 个服务快照隔离测试，并扩展了 Tooltip/Inventory/Ledger/Chat/Agenda/Tooltip 设置等相关断言）。
- 运行日志：`tools\Get-WarbandMateLog.ps1 -Last 20 -Full` → 最新快照 `2026-12-24 17:22:04`，无 `blocked`/`forbidden`/错误；仅 `perf:memory` 诊断待实机复核。
- 部署：`tools\deploy.ps1` 已部署本轮代码（backup `backups\AddOns-20261224-174459.zip`；11 个插件均为 2.1.0）；部署后请游戏内 `/reload`，复查 `tools\Get-WarbandMateLog.ps1` 与关键页面。
