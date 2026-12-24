# WarbandMate vs Altoholic：页面映射、差异清单与重构方案

> **实施状态（2026-12-24）**：本规划的 Phase 0–3 已在当前 v2.1.0 实现中完成（见 §5.4 勾选项），当前真实实现清单与全面审计见 `QUALITY_AUDIT_2026-12-24.md`。相对初始草案的最终收敛：
> - 角色快照服务为 `roster@1`（`characters` 模块），`summary`/`grids`/`achievements` 消费同一快照；`overview`/`matrix` 并入 `warband` 分组，`characters`/`names` 为顶级标签；旧隐藏 `weekly` 模块已移除。
> - Summary profiles 为 Account / Experience & Rest / Location & Hearthstone / Guild / Equipment / Bag Usage / Skills / Currencies / Misc & Notes，Activity 为独立 `summary.activity` 视图；Alt 分组/银行标记在角色详情编辑，活动页右键清理缓存。
> - `inventory.search` 保留原搜索页并扩展位置/品质/槽位/资料片/等级/配方/角色与服务器着色；`inventory.currency` 保留账号合计与分角色详情，跨角色货币矩阵由 `grids.currencies` 提供。
> - `tooltip.inventory` 已实现存储拆分、角色/公会/页签、仓库角色、炉石、配方来源/学习状态、货币、资料片与明细条数（4–12）；采集节点计数和通用物品来源因客户端无可靠 API/数据源不伪造。
> - G-15 已实现多公会、页签筛选、品质筛选、最近访问与金币；公会成员名册/远程装备按 P3 默认不做。
> - G-00 的代码侧优化与 DataTable/List 缓存已落地；最终实机 `perf:memory`/`perf:list` 基线待 `/reload` 后复核，仍作为持续性能项跟踪。

> 对照基线（历史）：
> - Altoholic：`docs/v2/ALTOHOLIC_BREAKDOWN.md`（CurseForge 项目，官方源码 `Thaoky/Altoholic_Retail` 12.1.007）
> - WarbandMate：当前仓库 `addons/`（v2.0.0，Interface 120107；10 个伴生插件 + 宿主内置模块）
> - 运行环境日志：`tools\Get-WarbandMateLog.ps1 -Last 20 -Full`（SavedVariables 快照 2026-12-23 14:19:27）

---

## 0. 结论先行

1. **WarbandMate 不是「缺一个 Altoholic」**：当前已经有 8 个一级分类、约 50 个可见/隐藏模块、40+ 页面，覆盖角色名册、背包与搜索、货币、公会银行、拍卖账本、地下城/地下堡、收藏、专业、等级、界面优化、宏、地图旅行等；多数 Altoholic 没有的现代能力（Legion+ 专业专注值/工具、副本路线、收藏图鉴、HUD/界面配置、数据同步备份）已经领先。
2. **真正的差距集中在「跨角色档案深度」和「活动明细」**：
   - 缺少 Altoholic 式的**账户汇总表 + 多列 Profile + 全量筛选 + 服务器分组/合计**；
   - 角色登录快照字段偏少（缺休息经验、/played、最后在线排序字段、公会/炉石/子区域）；
   - 邮件/拍卖只存“物品聚合计数”，缺明细（到期/寄件人/主题/出价/一口价/剩余时间）；
   - 任务日志、天赋、法术书、声望、成就矩阵、日程缺失；
   - 对照网格只覆盖地下城进度/专业列表/收藏，缺通用「角色 × 对象」矩阵；
   - Tooltip 扩展有基础框架但内容深度低于 Altoholic（存储拆分、配方归属、可存银行角色、采集节点等）。
3. **不建议照搬 Altoholic 的信息架构**：Altoholic 的 8 个顶级 Tab（Summary/Characters/Search/Guild/Achievements/Agenda/Grids/Options）复制到 WarbandMate 会破坏现有底部 8 分类与页面分组，并与现有 Inventory/Dungeon/Collection/Professions 重叠。推荐做**增量式重构**：
   - 保留现有分类与 ID/命令/设置存储稳定；
   - 在「角色」分类新增一个页面分组 **战团汇总**（`summary` + `grids` 两个新模块），承接 Altoholic Summary + Grids；
   - 把 Altoholic Search 合并进现有 `inventory.search` 的升级，而不是另起 Search 页；
   - 把 Altoholic Characters 的明细能力拆分到 `summary`、`characters` 详情、`quest`、新 `activity` 数据快照中；
   - 把 Altoholic Guild/Achievements/Agenda 分级延后，账号共享不照搬（由 `profiles.sync` 替代）。
4. **先处理性能/内存约束再扩数据**：当前日志已显示 `addonKB=71765` 超过 65536 阈值，`WarbandMate_Dungeon` 20–38MB、`WarbandMate_Inventory` 13MB；`dungeonInstanceList` `SetData` 最高 533ms，`UPDATE_INSTANCE_INFO` 单帧 1038ms。新增跨角色数据必须采用**紧凑快照 + 懒扫描 + 限量裁剪**，不能引入 Altoholic/DataStore 的静态大表或全量常驻。

---

## 1. 当前 WarbandMate 页面与数据盘点

### 1.1 现有信息架构（底部一级分类 → 页签/视图）

| 一级分类 | 页面分组/模块 | 现有视图/页面 |
|---|---|---|
| 角色 | 战团名册（roster） | 职业分布 `overview`、种族分布 `matrix`、角色 `characters`、命名建议 `names` |
| 角色 | 升级（leveling） | 升级规划、升级记录 + 设置（HUD/自动喊话/截图等） |
| 物品 | 背包与物品（bags） | `inventory`：跨角色搜索、货币汇总、公会银行、采购清单 + 设置；`gearlv` 装备与物品等级；`itemoverlay` 物品图标角标 |
| 物品 | 商人补货（vendor） | `vendor`：补货清单 + 设置（自动补货/提醒） |
| 物品 | 拾取（loot） | `loot`：最近拾取 + 设置 |
| 物品 | 金币与账本（economy） | `gold` 余额总览；`ledger`：流水总览、拍卖行、商人往来、往来记录 + 设置 |
| 探索 | 地下城与团队副本（dungeon） | `dungeon`：副本列表、副本详情、导航规划、进度与统计、地下堡（战利品与幻化隐藏） + 设置 |
| 探索 | 地图与传送（travel） | `teleport` 传送、`mapnotes` 地图笔记、`waypoint` 路径点 |
| 探索 | 任务（quest） | `quest`：纯设置（自动接受/交付/分享/追踪器高亮） |
| 探索 | （隐藏遗留） | `weekly`（隐藏模块，后台周快照扫描器；`/wbm weekly` 已不暴露） |
| 藏品 | 藏品（collection） | `collection`：藏品目录、心愿单 + 设置 |
| 界面 | 提示信息（tooltip） | `tooltip`：13 个特性配置页 |
| 界面 | 动作条（actionbars） | `actionbars`：8 个特性配置页 |
| 界面 | 单位与姓名板（units） | `unitframes`、`resourcebars`、`nameplates`、`statspanel` |
| 界面 | 小地图与世界地图（maps） | `minimap`、`worldmap` |
| 界面 | 聊天（chat） | `chat` |
| 界面 | 自动交互（autointeraction） | `autointeraction` |
| 界面 | 画面与窗口（visuals） | `cameradisplay`、`uielements`、`windowmove` |
| 界面 | 信息栏（infobar） | `infobar`（FPS/延迟/耐久信息栏） |
| 宏 | 宏（macros） | 通用宏、常用宏 |
| 专业 | 专业总览（professions） | 14 专业总览（3 列卡片 + 资料片栏），点击跳对应专业页 |
| 专业 | 11 个制造专业 + 3 个伴生专业 | 锻造/工程/炼金/附魔/草药/采矿/制皮/裁缝/珠宝/铭文/剥皮；钓鱼/烹饪/考古学；每个专业含资料片栏、角色技能/配方总览、三级角色详情 |
| 设置 | 关于（about） | 概览、日志查看/复制/清除 |
| 设置 | 配置方案（profiles） | 方案、备份、数据同步 + 设置 |
| 设置 | WarbandMate 设置（suitesettings） | 窗口、通用、小地图按钮、调试 |

### 1.2 当前已有的跨角色数据能力

| 模块 | 已有数据 | 粒度/局限 |
|---|---|---|
| `CharacterData`（角色名册/周快照/金币） | 角色 key、姓名、服务器、职业/职业 token、专精 ID、种族、阵营、等级、平均物品等级、金币、当前区域、`lastSeen`；周快照、金币流水快照；角色备注/收藏 | 只在角色登录/事件时更新；缺休息经验、/played、最后在线（可比较字段有 `lastSeen`）、公会、炉石、子区域、银行标记、Alt 分组；无装备快照 |
| `WarbandMate_Inventory` | 每角色 bag/reagent/bank/warband/equipped 物品计数；离线缓存 mail/auctions/void 物品计数；公会银行物品/金币；每角色货币；采购清单 | 只聚合物品与数量，邮件缺发件人/主题/到期/退回/附件明细；拍卖缺起拍价/一口价/出价人/剩余时间；无每角色容器槽位视图 |
| `Professions` + 伙伴 | 每专业/资料片/角色的技能等级、专注值、专业配置、工具/配饰、配方列表/记录 | 没有统一「专业 × 角色」矩阵；配方缺材料/难度颜色/槽位筛选；配方已知归属只有当前角色页内 |
| `Dungeon` | 副本数据、锁 CD、击杀、进度统计、货币/周常快照、地下堡、导航 | 进度页只读快照、已很强；缺 M+ 钥石/每周最佳/宏伟宝库奖励等 Altoholic Summary 项 |
| `Collection` | 账号级坐骑/宠物/玩具/传家宝/外观/营区 + 7 个特殊收藏组，已知/已收集快照、心愿单、获得历史 | 账号级集合，不作角色级矩阵（当前版本多数收藏已账号级，角色矩阵价值下降） |
| `Tooltip` | 物品/法术 ID、单位目标、背包总数（+最多 4 角色、4 公会银行、货币总数）、账本成交价、拍卖参考价、光标定位/隐藏、物品等级/售价、收藏状态、战团成员、货币/任务/成就 ID | 物品数量仅总数+前 4 条；缺按 Bags/Bank/Void/Reagent/Equipped/Mail/AH 的逐项拆分、公会页拆分、配方归属、可存银行角色、采集节点、炉石计数、物品来源/资料片 |
| `Ledger` | 拍卖/商人/制作订单/任务/拾取/邮件/交易/任务台资金往来流水 | 记录的是“资金流水”，不是 Altoholic 的「当前拍卖/竞价列表」 |
| `Loot` | 最近 50 条拾取（当前角色） | 仅当前角色最近记录，不按角色归档 |

### 1.3 当前运行日志约束（重构前置条件）

2026-12-23 14:19:27 快照（20 条）全部为 `perf:*`，无 `blocked`/`forbidden`/error：

- `perf:memory`：`addonKB=71765`（阈值 65536），Lua heap 约 180MB；主要占用：`WarbandMate` 19–35MB、`WarbandMate_Dungeon` 20–38MB、`WarbandMate_Inventory` 5.7–13MB。
- `perf:list`：`dungeonInstanceList` SetData 126–533ms（阈值 20ms）。
- `perf:frame`：`UPDATE_INSTANCE_INFO` 触发一帧 1038ms（阈值 100ms）。

因此重构前/重构中必须：
1. 先定位并收敛现有 `dungeonInstanceList` 重建/排序/布局开销与常驻缓存（不能只靠新功能绕开）；
2. 新数据一律做**有界快照**：不缓存完整成就/配方/外观全集；只存 ID+数量+时间戳等必要字段；超过上限按最旧淘汰；按需生成；
3. 大扫描（成就/声望/任务/容器）用分片/节流回调，不阻塞登录和 UI 切页；
4. 新功能默认遵循 QA-06 约定：仅被动数据采集可默认开，侵入式 UI/自动化默认关。

---

## 2. Altoholic 页面 → WarbandMate 映射表

状态说明：✅ 已覆盖（能力相近或更强）｜🟡 部分覆盖｜❌ 缺失｜➕ WarbandMate 独有。

| # | Altoholic 页面/能力 | WarbandMate 当前对应 | 状态 | 差异/说明 | 目标落点 |
|---|---|---|---|---|---|
| 1 | Summary 账户汇总表（全部角色，按服务器分组+合计） | 角色 → 战团名册 → `characters`（角色列表：左侧列表+右侧详情卡） | 🟡 | 有角色列表、筛选（仅种族/职业/收藏）、排序（名称/等级/装等/金币/最后在线）、单角色详情；无 Alt 分组/银行标记、无服务器分组合计、无多列 Profile、无底部 Totals | 新 `summary` 模块（角色页） |
| 2 | Summary 顶部 9 类筛选图标（服务器/账号/阵营/等级/专业/职业/种族/杂项/银行） | `characters` 顶部种族/职业下拉 + 收藏勾选 | 🟡 | 缺账号/服务器/阵营/等级区间/专业/杂项（邮件等）/银行标记/Alt 分组筛选 | `summary` 筛选栏 + 共享筛选服务 |
| 3 | Summary 列 Profile：Experience/Equipment/Levels/Guild/Location/Misc/Bag Usage/Skills/Activity/Currencies | 只有角色等级/物品等级/金币/区域/最后在线/职业/种族 | ❌/🟡 | 金币有 `gold` 页；货币有 `inventory.currency`；技能/专业在 `profession` 页；其余（经验/装备/公会/位置/背包/活动）无汇总列 | `summary.account` 的多 Profile 下拉；复用 gold/currency/profession 数据 |
| 4 | Summary 角色右键菜单（View 子面板/标记银行/Alt 分组/删除） | 角色详情有收藏/备注/删除记录；`names` 页独立 | 🟡 | 缺“查看子面板”菜单、Alt 分组、职业/资料片银行标记；删除已有（移除记录） | `characters` 详情操作 + `summary` 右键菜单 |
| 5 | Summary 服务器行右键（从共享账号更新/删除服务器） | 无 | ❌ | 无账号共享/多账号数据源 | 不实现账号共享；删除过期快照可作为低优先清理动作 |
| 6 | Characters → Containers（每角色背包/银行槽位） | `inventory.search`（聚合物品搜索/详情） | 🟡 | 搜索层有 bag/bank/warband/mail/auction/equipped/void 聚合；缺每角色背包/银行网格、装备槽位展示；已有转移/整理/背包皮肤是 WM 独有优势 | 角色详情「装备/背包」页（P2）或复用 inventory 聚合 |
| 7 | Characters → Quest Log（按角色任务列表+分类+奖励） | `quest` 纯设置页；无任务日志浏览 | ❌ | `quest` 只有自动接受/交付/分享/追踪器高亮；无任务扫描/存储/展示 | `quest` 新增 `quest.log` 视图（需新扫描器）或新 `questlog` 模块 |
| 8 | Characters → Talents（专精×层×3 选） | 无 | ❌ | 无天赋扫描/存储 | 角色档案 P3 或 `summary` 扩展列 |
| 9 | Characters → Auctions/Bids（拍卖/竞价明细） | `ledger.auction`（资金流水）+ `inventory.search` 聚合计数 | 🟡 | 流水非当前挂单列表；缺每角色在拍物品、起拍/一口价、出价人、剩余时间、清理记录 | 新活动快照 `activity`（角色详情） |
| 10 | Characters → Mails（邮件列表：主题/发件人/到期/附件） | `inventory.search` 聚合 mail 物品计数；`ledger` 邮件资金流水 | 🟡 | 缺邮件明细、到期/退回/删除倒计时、发送人/主题/正文、单角色清空；已有邮件过期日志/提醒能力需核对 | 新活动快照 + 角色详情邮件页 |
| 11 | Characters → Spellbook（按学派，12/页） | 无 | ❌ | 无 | P3（按需，低优先） |
| 12 | Characters → Professions/Recipes（按颜色/槽位/分类筛选，材料，链接） | `profession` 15 个页面（总览+11 制造+3 伴生） | 🟡/✅ | 有资料片/角色技能/专注值/工具/配方列表/三级详情，强于 Altoholic 现代版本；缺配方难度颜色筛选、装备槽筛选、分类树、材料最多 12 格展示、配方链接按钮、跨角色配方归属比较 | 在现有专业页补配方筛选/材料详情；Search 接配方结果 |
| 13 | Characters → Garrison Missions / Covenant（要塞、盟约、导流、密文） | 无 | ❌ | 旧资料片系统；WM 重心是当前版本 | 延后/不做（P3，除非明确需求） |
| 14 | Search 全库搜索（AH 分类树+位置/品质/槽位/资料片/等级区间+结果列） | `inventory.search`（搜索名/分类/排序 + 右侧详情 + 转移/整理动作） | 🟡 | 搜索数据已覆盖 bag/bank/warband/mail/auction/equipped/void/guild 聚合；缺位置/品质/槽位/资料片/等级范围筛选、物品分类树、结果来源列、含邮箱/公会/已知配方开关、配方结果、按账号/服务器着色 | **升级 `inventory.search`**（不新开 Search 页） |
| 15 | Guild → Guild Members（在线/离线、阿尔特关系、装备/AiL 远程查看） | 无（`inventory.guild` 仅公会银行） | ❌ | 需要 Altoholic 公会通讯、版本广播、装备请求/响应；WM 无公会通讯框架 | P3 可选；或只做本地公会名册展示，不做远程装备 |
| 16 | Guild → Guild Banks（页签、最后访问/时间/金币、远程更新） | `inventory.guild`（当前账号公会银行扫描/汇总） | 🟡 | 有当前公会银行扫描/物品/金币聚合；缺页签网格、最后访问/时间、多公会/多服务器树、品质过滤、远程更新；**不要**把 `inventory.guild` 拆成独立 Guild 大模块 | 增强 `inventory.guild`（P2） |
| 17 | Achievements 全分类矩阵（成就×角色） | 无 | ❌ | 无成就扫描/存储/矩阵；Collection 只有收藏项不包含成就 | P2，新建 `achievements` 模块（角色或藏品/探索？建议角色→战团汇总或独立组） |
| 18 | Agenda 日历（事件列表+月历+4 类事件/警告） | `agenda.reminders` + `agenda.calendar` | 🟡 | 已有聚合提醒列表与按提醒到期日聚合的月历视图；未接游戏日历事件/物品计时 | P3（提醒列表/月历视图已完成） |
| 19 | Grids Equipment（装备槽×角色） | `characters` 只有 ilvl；`gearlv` 是配置型装备预览/等级显示 | ❌/🟡 | 缺全角色装备槽快照与矩阵；`gearlv.panel` 可复用装备图标渲染但仅当前角色相关 | `grids.equipment`（需先有角色装备快照） |
| 20 | Grids Reputations（声望×角色） | 无 | ❌ | 无声望扫描/存储 | `grids.reputations`（P2/P3） |
| 21 | Grids Currencies（货币×角色，按资料片） | `inventory.currency`（账号合计 + 分角色列表/详情） | 🟡 | 已有每角色货币数据与账号合计；缺按资料片/资料片分组矩阵、All-in-one、账号通用货币区分展示（已有 accountWide 标记） | 升级 `inventory.currency` 或 `grids.currencies` |
| 22 | Grids Quests（日常/周常/大使）×角色 | `dungeon.progress` 周常/世界事件部分快照 | 🟡/❌ | Dungeon 进度侧重副本/周常；无全专业日常任务矩阵；Quest 无扫描 | 依赖任务扫描器；`grids.quests` P2/P3 |
| 23 | Grids Companions（坐骑/宠物×角色） | `collection.catalog` 账号级收藏 | ➖ | 当前资料片收藏主要账号级，角色矩阵意义显著下降；Collection 已覆盖查询/心愿单/历史 | 不复制角色矩阵；保留 Collection |
| 24 | Grids Dungeons（副本进度×角色） | `dungeon.progress`（锁定/货币/周常/当前副本） | ✅/🟡 | WM 已有独立进度页且按角色/快照只读，部分超越 Altoholic；缺 M+ 钥石/最佳成绩/宝库奖励 | 在 `dungeon.progress` 增补 M+ 相关 |
| 25 | Grids Tradeskills（专业配方×角色） | `profession` 各专业角色技能/配方列表 | 🟡 | 有单专业按角色技能/配方进度；缺任意专业跨角色配方矩阵（已知/可学/未学）、配方难度/冷却 | 可在专业页补「配方矩阵」或复用 `grids.professions` |
| 26 | Grids Archaeology / Profession Equipment | `archaeology` + `profession` 工具/配饰 | 🟡 | 专业工具/配饰已有每个角色技能列表展示；考古有独立页面 | 保持现状；跨角色矩阵 P3 |
| 27 | Grids Garrisons / Wardrobe Sets | 无 / `collection.catalog` 外观 | ❌/➖ | 要塞旧版本不做；外观已账号级 | 不做 |
| 28 | Options 设置（Altoholic/DataStore 分组、账号共享、内存、帮助、关于） | `suitesettings` + 各模块自动设置子页 + `about` + `profiles` | 🟡/✅ | WM 设置有统一声明式渲染、搜索深链、重置/重载标记、模块分组、多语言；缺 Altoholic 式独立帮助页与世界分享设置；`memory used` 由诊断/关于页覆盖 | 保持 WM 设置架构；补帮助页/新模块选项；账号共享不照搬 |
| 29 | Options Account Sharing（跨账号数据共享） | `profiles.sync`（文本导出/导入数据同步） | 🟡 | 有配置方案+同步，不是在线双向账号共享；Altoholic 共享需要聊天通道/授权/安全策略和高复杂度 | **明确不做**在线账号共享；文档说明 `profiles.sync` 替代 |
| 30 | Tooltip 扩展（数量/来源/配方归属/银行/采集节点/货币/炉石） | `tooltip` 模块 13 个特性 | 🟡 | 已有 ID/单位/背包总数/成交价/参考价/收藏/玩家/货币等；缺细节拆分与配方归属 | 增强现有 `tooltip.inventory`、新增 tooltip 选项；不新开模块 |
| 31 | 全局入口：小地图/LDB/插件抽屉/斜杠命令/搜索框/邮件补全/商店着色/公会通讯 | `/wbm` 命令、小地图按钮、设置搜索；无 LDB/AddonCompartment/邮件补全/商店着色/公会通讯 | 🟡 | WM 有自己的入口体系；邮件自动补全、商店配方着色、聊天链接写搜索框、Altoholic 式 `/alto search` 可借鉴 | 作为细节补齐（P2/P3），入口方式沿用 WM API/命令规范 |
| 32 | 无对应 Altoholic 功能（WM 独有） | 升级/等级规划、金币账本、商人补货、拾取记录、世界地图导航与地下城路线、地下堡、传送/地图笔记/路径点、藏品图鉴/心愿单/特殊收藏、界面/动作条/单位框架/聊天/小地图/世界地图/镜头配置、自动交互、宏库与快速命令、配置方案、诊断/性能 | ➕ | 这些是 WM 的核心资产，重构必须保留、不得被 Altoholic 映射挤压入口 | 保留现有分组；只做导航/组件层面的适度整理 |

---

## 3. 差异清单（Gap List）

优先级定义：
- **P0**：必须先做，否则后续功能反复返工（数据底座/性能/导航基础）。
- **P1**：高价值、复用现有数据、可在 1–2 个迭代内交付的核心对齐项。
- **P2**：重要但需要新扫描/新数据模型或较大 UI，中期交付。
- **P3**：低价值/旧版本/高风险/明确不做项。

| ID | 差异/缺口 | 现状证据 | 影响 | 优先级 | 建议落点 |
|---|---|---|---|---|---|
| G-00 | **性能/内存已超阈值**：addon 71.7MB > 64MB，Dungeon SetData 533ms/帧 1038ms | 运行日志 2026-12-23 14:19 | 任何新数据/新页面都会进一步放大卡顿与内存问题；高内存导致切页/GC 卡顿 | **P0** | 先优化 `dungeonInstanceList` 增量刷新/缓存视图、审计 Dungeon 常驻表与 Inventory 快照；给新功能定内存/耗时预算 |
| G-01 | **账户汇总数据缺失**：休息经验、/played、公会/职位/声望、炉石、子区域、最后在线完整字段、银行标记、Alt 分组 | `CharacterData.CollectCurrentCharacter` 只写 name/realm/class/race/faction/spec/level/ilvl/gold/zone/lastSeen | Summary 所有 Profile 与筛选无数据可依 | **P0** | 扩充登录快照 schema（`WarbandMateDB.characters` 或新 `summary` 数据片），一次性采集并可迁移/裁剪 |
| G-02 | **没有跨角色汇总表 UI**：无服务器分组/合计、无 12 列 Profile、无列排序/多列配置 | 角色页是“列表 + 详情卡”，不支持 Profile | 用户无法总览全部角色财务/等级/物品/活动；Altoholic 最核心入口缺位 | **P0/P1** | 新 `summary` 模块（角色 › 战团汇总） |
| G-03 | **筛选体系弱**：现有仅种族/职业/收藏 | `characters` 顶部仅 2 下拉 + 收藏 | 多角色/多服务器无法按阵营、等级区间、专业、银行标记、Alt 分组、邮件状态筛选 | **P1** | `summary` + 共享筛选组件；`characters` 复用同套筛选器 |
| G-04 | **Alt 分组/银行角色标记缺失** | 无数据字段、无 UI | Altoholic 的 alt 管理/银行标记/可存放银行 Tooltip 无法实现 | **P1** | 角色数据增加 `groups[]`/`bankTypes[]`；菜单放在 `summary`/`characters` 行右键 |
| G-05 | **搜索过滤维度不足**：缺位置/品质/槽位/资料片/等级区间/邮箱/公会/配方检索/分类树 | `inventory.search` 仅名称+分类+排序+聚合展示 | "找某角色背包/银行/邮箱/拍卖里的某物品"场景弱于 Altoholic；当前搜索已覆盖数据但过滤/呈现不够 | **P1** | 升级 `inventory.search`（数据已大多具备；见 §5.2） |
| G-06 | **邮件/拍卖只有物品聚合计数，无元数据** | `Service.CollectMailItems/CollectAuctionItems` 只 AddItem 计数 | 无法展示每角色邮件到期/退回/删除、拍卖价格/竞价/剩余时间；无法做 Altoholic Activity 页 | **P1/P2** | 在 Inventory/新 activity 快照中存紧凑元数据（限条数/过期淘汰）；不阻塞登录 |
| G-07 | **任务日志缺失** | `quest` 纯配置；无任务扫描/存储 | 跨角色任务追踪（Alt 在哪个任务）是 Altoholic 核心之一；WM 任务页无日志入口 | **P2** | 给 `quest` 增 `quest.log` 视图或新模块；新增安全的事件/打开任务日志扫描器 |
| G-08 | **装备槽位快照/装备矩阵缺失** | 只有 `ilvl` 与当前角色装备预览 `gearlv.panel`；无全角色装备快照 | 无法做 Altoholic Grids Equipment / 远程装备查看 | **P2** | 登录时可选扫描 19 槽位 ID（紧凑、低开销），`grids.equipment` + `characters` 装备详情 |
| G-09 | **声望缺失** | 无抓取/存储 | 无 Reputations 矩阵/汇总列 | **P2/P3** | 可选稀疏扫描（只存已跟踪/已交锋阵营）+ `grids.reputations` |
| G-10 | **成就矩阵缺失** | 无成就抓取/存储 | 缺失 Altoholic 高价值功能；但数据体量大 | **P2** | 独立 `achievements` 模块；只存账号/角色完成状态位图/ID 列表；分片扫描与索引 |
| G-11 | **通用「对象×角色」矩阵组件缺失** | 只有专属页面（Dungeon progress、Profession 列表），无可复用 matrix UI | 每新增一种矩阵都要重写布局/分页/列选择 | **P1（组件）→ P2（页面）** | 在宿主 UI 增加 `UI:CreateMatrixGrid` 或封装现有 `CreateList`/`CreateTable`；先服务 `grids.currencies`/`grids.equipment` |
| G-12 | **货币只有账号汇总 + 分角色详情，无资料片矩阵** | `inventory.currency` 列表+右侧详情；数据按 char/currency 存但缺资料片映射 | Altoholic Currencies 按资料片/赛季横比缺失 | **P2** | 复用/扩展 `inventory.currency` 或 `grids.currencies`；需要货币→资料片分类映射（本地轻量映射，不引大表） |
| G-13 | **专业配方筛选/材料详情深度不足** | 专业页有配方列表，但无颜色/槽位/分类筛选、无材料格展示/材料清单、无配方归属跨角色 Tooltip | 用户查"谁会做/谁能学/需要什么材料"仍要逐角色翻页 | **P1/P2** | 现有专业页补筛选/材料；Search 增加已知配方结果；Tooltip 增加配方归属 |
| G-14 | **Tooltip 持有量信息深度不足** | `tooltip.inventory` 只显示总数+最多 4 角色/4 公会；无逐存储拆分、公会页拆分、可存银行角色、采集节点、炉石、配方/来源 | Altoholic 的"鼠标一放就知道在哪"体验打了折扣 | **P1** | 增强 `Tooltip.lua` 的 `tooltip.inventory` / 新选项（分组子选项），复用 Inventory 各 kind 计数和 Profession 配方索引 |
| G-15 | **公会成员/公会银行能力弱** | 只有 `inventory.guild` 当前公会银行聚合；无成员名册/跨角色关系/远程装备/多公会页签 | Guild 两大核心页面缺失；但远程通讯复杂度高 | **P2/P3** | 先增强 `inventory.guild`（页签/最后访问/品质筛选，若 API 可用）；公会成员名单/装备远程查看单独评估（P3） |
| G-16 | **日程/日历（P3 已完成基础版）** | `agenda.reminders` + `agenda.calendar`（聚合邮件/拍卖/副本锁定/宝库/专注值/任务提醒与月历视图） | 未接游戏日历事件/物品计时 | **P3** | 已实现提醒与轻量月历视图；后续仅按需接游戏日历事件 |
| G-17 | **天赋/法术书缺失** | 完全无数据 | 低使用频率，Altoholic 也已较边缘化 | **P3** | 不做，或仅作为 `summary` 可选只读详情 |
| G-18 | **旧资料片系统（要塞/盟约/导流/密文/神器的考古/幻化套装矩阵）** | 无 | 维护成本高、当前版本几乎不用 | **P3/不做** | 不建议实现；保留 Collection 的账号级外观 |
| G-19 | **账号共享/跨账号同步** | `profiles.sync` 支持文本导出/导入；无在线通讯 | 在线共享有安全/隐私/性能/复杂性风险；Altoholic 也只支持有限单向通道 | **不做（P3-）** | 文档化 `profiles.sync` 替代；如未来有强需求单独立项安全设计 |
| G-20 | **全局小入口缺失**（LDB/插件抽屉/邮件补全/商店配方着色/搜索框链接） | WM 有 `/wbm`、搜索、小地图按钮；无 Altoholic 的 `/alto search` 等价命令、邮件自动补全、商人/AH 配方着色、全局搜索框 | 属于体验细节，不影响核心 | **P2/P3** | 按需补：`/wbm search <item>`、邮件收件人补全、商店/AH 配方着色（注意 Hook 安全与 CVar 恢复） |
| G-21 | **隐藏 `weekly` 模块遗留** | `CharacterData.lua` 注册 hidden `weekly`；QA 审计指出历史入口已移除 | 维护困惑；但它是后台快照扫描器，随意删会断数据 | **P1（技术债）** | 将扫描器能力迁入 `characters`/`summary` 数据服务，再移除 hidden 模块或保留但明确文档化 |
| G-22 | **默认侵入式设置/设置依赖历史债** | 审计报告 QA-06/07/08/11/13 已完成主要整改；仍有命令/文案历史兼容项 | 新模块可能重复旧模式 | **P0（规范）** | 新功能遵守：被动采集默认开、UI/自动化默认关；设置项显式 `parent`/`dependsOn`；复用宿主组件；测试覆盖 |
| G-23 | **缺少「数据导入/重扫/清理」统一运维入口** | 各模块各有清理/刷新；无全局“重建战团快照/清理过期缓存” | 快照型数据增多后用户排障困难 | **P1** | 在 `summary`/`WarbandMate 设置`提供只读统计 + 清理过期快照/重扫当前角色按钮；不默认清空 |

---

## 4. 优先级建议

### P0（本次重构必须先做，1 个迭代内）

1. **性能与内存止血**（G-00）
   -  измерять baseline：`dungeonInstanceList` SetData 目标 < 20ms；单帧 < 100ms；addon 内存回落到阈值以下或至少新增数据有预算。
   - 修复/优化：避免切页或刷新时全量重建副本列表；缓存已构建 view、按可见行绑定；检查 Dungeon/Inventory 的大型持久化表裁剪、惰性解码；`perf:list` 诊断路径保留。
2. **数据契约与快照底座**（G-01/G-04/G-21/G-23）
   - 设计 `WarbandMateDB.characters` v2 字段与上限（compact schema + migration）；新增 `summary` 数据服务（`summary@1` 或复用 `characters` 数据接口），扫描/快照/清理 API 化；将 `weekly` 的扫描职责收拢。
   - 只存必要字段：等级、经验百分比、休息 XP、金币、物品等级、装备槽位 ID（可选开关）、最后在线、区域/子区域、炉石、公会名/职位/声望（可空）、专精/职业/种族/阵营、银行标记、Alt 分组。
3. **新导航骨架与共用组件**
   - 角色分类新增页面分组 `warband`（战团汇总/汇总与对照）→ `summary` 模块 + `grids` 模块（先声明/占位，逐步落视图）；
   - 新增/扩展宿主组件：`UI:CreateMatrixGrid`（虚拟化行/列/分页、列选择持久化）、筛选弹层（复用现有 `CreateDropdown`/section bar/弹窗；不新增私有原始 CreateFrame）；所有新文本双语、加搜索关键词。
4. **无侵入性/可清理性**
   - 新功能主动扫描默认仅记录登录角色快照（被动）；详细扫描（邮件/拍卖/任务/装备）遵循打开界面才刷新，禁止战斗/受保护状态下调用；提供过期清理；不写暴雪帧字段。

### P1（核心对齐，下一个迭代）

1. **`summary` 模块（Altoholic Summary 对齐）**（G-01/G-02/G-03/G-04）
   - `summary.account`：全宽汇总表；section bar 左侧标题+角色/服务器计数，右侧「筛选」popover + 「视图」下拉（Account Summary / Experience / Equipment / Levels / Guild / Location / Misc / Bag Usage / Skills / Activity）。
   - 分组行：按账号/服务器分组可折叠；组内角色行；服务器合计行；底部 Totals（总等级/总金币/总时长）。
   - 筛选：账号/服务器、阵营、等级区间、职业、种族、专业、Misc（有邮件/可升级骑术等）、银行标记、Alt 分组；结合现有收藏/备注。
   - 列交互：可排序列头（悬停说明），点击等级/装等小数、休息 XP 100/150%、游戏时间显示模式；右键角色菜单（打开对应明细页、加入/移出 Alt 组、标记银行、删除过期快照、备注/收藏）。
   - 复用：金币显示/货币/专业/装备/背包等级数据从现有模块服务取；不复制数据表。
2. **升级 `inventory.search`（Altoholic Search 对齐）**（G-05）
   - 增加筛选条/筛选 popover：搜索位置（本角色/本服本阵营/本服双方/本账号全服/全部账号）、品质（>=）、装备槽、资料片、等级范围、含邮箱/公会银行/已知配方/无等级要求开关；角色/服务器颜色开关。
   - 左侧/结果分类：保留现有搜索+分类，升级为 AH 风格物品大类/子类/槽位筛选项；结果行增加来源位置（背包/银行/战团/材料/虚空/装备/邮件/拍卖/公会银行页）与所有者/服务器列，支持排序。
   - 已知配方结果：从 Professions 服务查询已学配方匹配，显示专业+配方链接（可 Shift 点击）；不要复制配方静态数据。
   - 结果详情保留现有转移/整理动作（WM 优势），并在行/详情显示数量与位置明细。
3. **货币视图补齐**（G-12 简版）
   - `inventory.currency` 增加按资料片/分类分组视图或筛选；保留账号合计+分角色明细；账号通用货币清晰标记。
4. **Tooltip 增强**（G-14）
   - 扩展现有 `tooltip.inventory`：逐存储拆分（Bags/Bank/Void/Reagent/Equipped/Mail/AH/Warband）、公会银行按页可切、总计数可配置；`showChars` 提升为可配置条数（上限受性能约束）。
   - 新增：配方归属（Already known / Could learn / Will learn；来自专业服务按需计算，不缓存大表）、可存银行角色（基于银行标记+物品类型映射，映射表轻量）、物品来源/资料片（需可用的客户端数据/轻量查询，缺少数据时优雅隐藏）、采集节点计数、炉石计数（若数据可用）。
   - 所有补充信息集中在设置项/子选项，默认关闭或保持现有工具默认策略；新 Hook 遵守 `TooltipDataProcessor`/`HookScript` 只读、秘密值守卫、上下线清理。
5. **专业与配方增强**（G-13）
   - 现专业页增加配方视图筛选（已学/未学、颜色难度、装备槽、分类）与材料/材料图标展示；补“贴配方链接”交互；Search 接已知配方。
6. **隐藏 `weekly` 技术债清理**（G-21）并入 P0 数据服务。

### P2（中期，需新增扫描/存储）

1. **活动快照与角色明细页**（G-06 + G-09/G-11）
   - 扩展开启邮箱/拍卖/公会银行等界面时的快照：邮件元数据、拍卖/竞价元数据、到期倒计时；只存最近 N 条 + 过期淘汰；提供活动总览（`summary.activity` 或 `characters` 详情）。
   - 登录/打开装备界面时可选记录 19 件装备槽位（装备矩阵基础）；`grids.equipment` + `characters` 装备详情。
   - 任务日志：`quest.log` 视图（分区/日常/周常/奖励/其他角色同任务），需任务日志扫描与紧凑存储；`grids.quests` 建立在同一数据上。
   - 声望可选稀疏快照；`grids.reputations`。
   - 通用矩阵组件先落地 `grids.currencies`、`grids.equipment`、`grids.professions`，再扩到 reputations/quests/dungeons（dungeon 已有 progress，可直接接或复用）。
2. **M+ / 每周奖励补齐**（G-24 补充）
   - 在 `dungeon.progress` 或 `grids` 增加 M+ 钥石、每周最佳层数/时间、每周宝库奖励；复用 Dungeon 快照框架，不新建重复大模块。
3. **成就矩阵**（G-10）
   - 独立模块（建议放角色分类的「战团汇总」或新建分组），只存按角色/账号的成就完成状态（紧凑 bitset/ID 集合），按成就分类树展示矩阵；分片扫描避免卡顿；首版可只覆盖当前资料片+常见分类，全量索引延后。
4. **公会增强**（G-15）
   - 先增强 `inventory.guild`：多公会/服务器记录、页签物品网格、最后访问/时间/金币（若 API 可得）、品质筛选、已缓存公会银行 Tooltip 隐藏；远程更新/公会成员装备查看标为后续独立评估（不做公会通讯框架）。
5. **小型入口补齐**（G-20）
   - `/wbm search <item>`（调用 inventory.search 并填词）；邮件收件人自动补全（可选、只读 Hook、保护安全命令）；商人/AH 配方着色（可选，CVar/受保护帧安全，默认关）。

### P3 / 不做

- 天赋、法术书、要塞任务、盟约/导流/密文、旧版考古种族矩阵、幻化套装矩阵：不做或仅作为个人按需扩展。
- Agenda 日历：轻量月历视图（`agenda.calendar`，按提醒到期日聚合、选中日列表、月份导航）已实现；不接游戏日历事件、不建独立大 UI。
- Guild 成员关系/远程装备：高复杂、需通讯与安全策略；除非明确需要。
- Account Sharing：明确不做在线共享，文档指向 `profiles.sync`。
- 不复制 Altoholic/DataStore 静态库与数据；不引入新第三方库。

---

## 5. 重构方案

### 5.1 目标信息架构

保持现有 8 个底部一级分类与页面分组规则，**不新增顶级分类**，增量调整：

```
角色（character）
├── 战团名册（roster，保持现状）
│   ├── 职业分布 / 种族分布 / 角色 / 命名建议
├── 战团汇总（新 group: warband，order 20）
│   ├── summary 模块（新）
│   │   ├── summary.account 账户汇总（含视图下拉 Profile + 筛选）
│   │   └── summary.activity 活动总览（P2：邮件/拍卖/活动状态）
│   └── grids 模块（新）
│       ├── grids.equipment（P2）
│       ├── grids.currencies（P1/P2）
│       ├── grids.professions（P2）
│       ├── grids.reputations（P2/P3）
│       └── grids.quests（P2/P3）
└── 升级（leveling，保持现状）

物品（items）
├── 背包与物品：inventory（搜索/货币/公会银行/采购清单 + 设置，升级 search/currency/guild）
├── 装备与物品等级：gearlv
├── 物品图标角标：itemoverlay
├── 商人补货 / 拾取 / 金币 / 收支账本（保持）

探索（adventure）
├── 地下城与团队副本：dungeon（progress 补 M+）
├── 地图与传送（保持）
└── 任务：quest（P2 增 quest.log 视图，保留自动设置）
└── agenda（P3 可选已实现：提醒列表 + 轻量日历视图）

藏品 / 界面 / 宏 / 专业 / 设置：保持现有结构与页面，不做迁移。
```

要点：
- `summary` 放「角色」分类页面分组 `warband`，不占用顶级 Tab；与 `roster` 并列，避免把战团名册挤成 10 个子页签。
- Altoholic 的 `Summary / Grids` 都归入 `warband` group 下的两个模块，模块内用视图子页；`summary.account` 用**视图下拉**切换 Profile，避免复制 Altoholic 左侧长分类树到 sub-tab。
- `inventory.search` 保持既有模块/视图 ID，只增强 UI/过滤；避免重复 Search 页。
- `quest` 从 config-only 变为「任务日志 + 自动设置」时，需确认现有设置子页 key/`hasSettings` 变更兼容（保留 feature id 和选项 key；`quest.log` 作为首个/默认视图或次视图需在计划中明确；建议默认仍打开日志但保留 `/wbm quest` 进入方式说明，或首个视图为日志并保留设置子页）。
- 不改变任何既有 module id、view id、feature/option/control key、`/wbm` 命令和 SavedVariables 结构；新增字段做向后兼容读取/一次性迁移；`summary`/`grids` 为新模块，各自设置 slice 独立。

### 5.2 数据层设计（核心）

#### 5.2.1 扩展角色快照（P0）

建议统一在现有 `CharacterData` 数据基础上扩展字段，并暴露服务 `rosterSummary@1`（或 `summary@1`），避免新建平行角色库：

```lua
-- WarbandMateDB.characters[charKey] / summary 服务读模型
{
  name, realm, class, classToken, classID, specID, raceName, raceFile, raceID,
  faction, level, ilvl, gold, zone, subZone, hearthstone,
  restXP = { percent, state, isFullyRested, timeUntilFullyRested }, -- 可空
  playedSeconds,                    -- GetTimePlayed，可在登录时取
  lastSeen,                         -- 已有；区分 lastLogin / lastScan
  guild = { name, rank, rankIndex, rep }, -- 可空
  bankTypes = { [typeID] = true },  -- 角色标记
  altGroups = { "main", "bank" },   -- 分组 id 列表（新增 AltGroups 数据）
  sourceVersion = 2,
}
```

采集时机：
- 登录/进入世界/升级/装备变化（可选、节流）时刷新当前角色；城镇/炉石/公会变更事件可刷新对应字段；
- 只读 API；任何新 API（`GetTimePlayed`、`GetXPExhaustion`、`GetRestState`、`GetBindLocation`、`GetGuildInfo`、`GetSubZoneText`）实现前按 `AGENTS.md` 先写 `WOW_API_NOTES.md` 新 `WOW-xxx` 并验证返回值/秘密值；
- 字段缺失时 UI 显示 `--` 或隐藏列，不报错。

#### 5.2.2 活动明细快照（P1/P2）

独立于 Inventory 聚合物品表，增加 per-character 活动缓存（可放 `WarbandMateDB.activity` 或 `summary` 模块数据，尽量与现有 `WarbandMate_InventoryDB` 解耦）：

```lua
activity[charKey] = {
  mail = { scannedAt, entries = { {i, sender, subject, money, expiry, wasReturned, attachments = {{itemID, count}}}, ... } }, -- max N
  auctions = { scannedAt, lastVisit, entries = { {itemID, count, bid, buyout, timeLeft, highBidder}, ... } },
  bids = { ... },
}
```

- 仅在打开邮箱/拍卖行界面时扫描；最多保留如 100 条/角色；过期/超限淘汰；
- 与现有 Inventory 聚合表同步或以其为写入源，避免重复采集；不改变现有 `inventory.search` 数据接口；
- UI：`summary.activity` / 角色详情；提供「清除该角色缓存」。

#### 5.2.3 仓库与数据预算

- 硬性预算：新增快照总占用目标 < 1–2MB/大量角色（例如 5 个角色 < 100KB）；超过上限按最旧裁剪；
- 不保存完整配方/成就/外观/物品静态信息；只保存 ID/状态/计数；
- 大列表（成就/矩阵/任务）用虚拟化列表 + 按可见窗口查询；
- 数据结构版本化：`characters.schema = 2`、`activity.schema = 1`；迁移一次性执行且幂等；
- 所有写入放 `PLAYER_LOGIN`/模块启用/打开面板后的安全时机；战斗锁定、秘密值一律跳过。

### 5.3 UI/组件复用方案

遵守 `docs/v2/UI_STANDARD.md`：

- 页面宽度 948；汇总表全宽使用 `UI:CreateList`/`UI:CreateTable`（如 `CreateTable` 尚不支持分组行/多列概览，可在宿主 `UI/Components.lua` 增加 `CreateSummaryTable` 或扩展 `CreateTable`，绝不在模块里 `CreateFrame`）。
- 2 列布局沿用 `468 + 24 + 456`；`summary.account` 可用「section bar + 全宽虚拟化表格」；若做左侧 Profile 栏，用 220 宽 rail + 704 内容（Collection/Profession 已用模式），不新增第三列。
- 筛选使用宿主已有 `CreateDropdown`/`CreateCheckbox`/弹窗或统一新增 `CreateFilterPopover`（宿主 UI），替代 Altoholic 顶部 9 个悬停图标菜单；顶部 section bar 保持「左标题+统计，右筛选/动作」规范。
- 右键菜单若实现，使用宿主弹窗链（`SetActivePopup`/`CloseActivePopup`）新增共享 `UI:ShowContextMenu`；模块不得保存状态到暴雪帧（弱表状态）。
- 行/列：
  - 分组表：账号/服务器头行 + 角色行 + 服务器合计行；可折叠状态持久化；
  - 所有表格列头可排序，悬停显示列说明；单元格点击交互（等级小数、休息 XP 100/150%、游戏时间真实/隐藏）沿用 WM 选项存储；
  - 数值统一用 `UI:Format*` / money 组件；图标用 `UI:CreateIcon`/业务行；不重复造轮子。
- 搜索：
  - `inventory.search` 顶部/左栏增加「筛选」按钮+popover（位置/品质/槽位/资料片/等级范围/包含邮件/公会/已知配方）；保留现有搜索框、分类/排序下拉、转移整理动作；
  - 结果列表行具备：图标+数量、品质色名称、装等、来源/所有者/服务器（可选列）；右侧详情保持现有结构并显示位置明细；
  - 物品类别树若保留，作为左侧筛选面板/菜单，不复制 Altoholic 的整棵 AH 左树压窄内容区；
  - 配方结果行显示专业+配方名，支持 Shift 贴链接，复用专业服务。
- 空状态：所有列表/矩阵必须提供明确 `emptyText` 与引导（如“登录角色后自动生成快照”“打开邮箱后刷新邮件缓存”）。
- 本地化：所有新字符串 `ns.T(en, zh)`，关键词中英；术语遵循 `TERMINOLOGY.md`（角色/首领/战利品/专业工具/专业配饰/专注值等，避免禁用词如 Boss/掉落等）。

### 5.4 分阶段实施与验收

#### Phase 0：基线、性能与数据底座
- [x] 修复/优化 `dungeonInstanceList` 卡顿和现有内存热点；记录新 baseline（代码侧：虚拟列表 `overscan=0`、plain Frame、共享首领蒙版、DataTable 缓存、有界数据缓存；最新实机 `perf:*` 数值待 `/reload` 后复核）。
- [x] 定义并实现 `characters` 快照扩展（等级/物品等级/金币/位置/子区域/炉石/经验与休息/游戏时长/公会/装备 19 槽/稀疏声望/任务日志/Alt 分组/银行标记）与读取服务（最终收敛为 `roster@1`，由 Summary/Grids/Achievements 消费；筛选/排序在视图快照上完成）。
- [x] 设计并加入 `AltGroups`/`bankTypes` 数据结构与 API；隐藏的 `weekly` 模块已移除，快照能力归入常驻 `characters` 扫描器，旧 `db.weekly` 仅作兼容数据保留。
- [x] 宿主 UI 扩展：`UI:CreateMatrixGrid` 兼容辅助、DataTable 筛选/列配置/右键回调、统一组件契约与测试；同步 `COMPONENTS.md`/`CONTRACT.md`。
- [x] 验收：`python scripts\check_v2.py`、`lua tests\v2\run.lua` 通过；新增迁移与数据预算/缓存上限测试；实机 perf 基线仍需 `/reload` 后跟踪。

#### Phase 1：`summary` + `inventory.search` + Tooltip（最高用户价值）
- [x] 新增 `summary` 模块（角色 → `warband` 分组）与 `summary.account` 视图：
  - [x] 表格：服务器分组/角色行/合计/表尾合计/空状态/列配置与 Profile 下拉（Account/Experience & Rest/Location & Hearthstone/Guild/Equipment/Bag Usage/Skills/Currencies/Misc & Notes；Activity 作为独立 `summary.activity` 视图）。
  - [x] 筛选 popover：服务器/阵营/等级区间/职业/种族/专业/银行标记/Alt 分组/收藏/备注（账号过滤按单账号模型未单列；`characters` 保留原有筛选下拉）。
  - [x] 行交互：排序、点击跳转 `characters`、角色详情内编辑 Alt 分组/银行标记/备注/收藏；Summary 右键保留活动缓存清理确认（未新增多动作右键菜单，按角色详情编辑收敛）。
- [x] 升级 `inventory.search`：位置/品质/槽位/资料片/等级范围/配方结果/邮箱/公会/角色/服务器着色与详情展示；保留转移/整理动作（未单独增加所有者列和“无等级要求”开关，已在详情与筛选收敛）。
- [x] 货币视图补齐：`grids.currencies` 提供跨角色货币矩阵（分组/账号通用/可转移筛选）；`inventory.currency` 保留账号合计 + 分角色详情。
- [x] 增强 `tooltip.inventory`：逐存储拆分、角色/公会/公会页签、仓库角色、炉石、配方来源/学习状态、货币总数、明细条数（4–12）、资料片（经 `tooltip.itemid`）；新增选项默认关闭并保留父依赖。采集节点与通用物品来源因客户端无可靠 API/数据源不伪造。
- [x] `/wbm summary`、`/wbm grids` 自动命令；搜索关键词与全局搜索深链；本地化。
- [x] 验收：测试覆盖新视图/筛选/列/点击跳转/搜索过滤/Tooltip 行；新功能均有回归；实机 perf 复核保留为持续项。

#### Phase 2：活动明细、装备/任务/声望矩阵、M+ 补齐
- [x] 邮件/拍卖元数据快照采集（上限 60 邮件/120 在拍，含到期/金额/买价/状态）+ `summary.activity`；到期提醒接入 Agenda；活动缓存单角色/全部清理动作。
- [x] 装备槽位快照 + `grids.equipment`；声望稀疏快照 + `grids.reputations`（账号共享/稀疏迁移）。
- [x] `quest.log`（`quest` 模块新增视图；保留自动设置子页） + `grids.quests`；日常/周常/大使/战役聚合计。
- [x] `grids.professions` + 专业页配方搜索/仅已学筛选/材料卡/跨角色配方归属；`grids.currencies` 全矩阵（颜色难度/装备槽/分类树与配方贴链接按数据/低价值未扩展）。
- [x] `dungeon.progress` 与 `grids.mythicplus` 补齐史诗钥石/周最佳/宏伟宝库奖励（复用 Dungeon 史诗钥石快照框架）。
- [x] 增强 `inventory.guild`：多公会/页签元信息/页签筛选/品质筛选/最后访问/金币/页签物品列表（API 允许范围内）；Tooltip 隐藏指定公会未加入。
- [x] 验收：大列表虚拟化、数据边界/隐私（本地上传无通讯），实机 perf 基线持续跟踪。

#### Phase 3：可选/低优先
- [x] 成就矩阵模块（分类快照 + 分片扫描 + 虚拟化矩阵）。
- [x] 公会成员名册/远程装备：已评估，默认不做（无公会通讯框架，`inventory.guild` 聚焦本地公会银行快照）。
- [x] Agenda/提醒与日历（提醒列表 + 轻量月历视图；未接游戏日历事件）。
- [x] 入口细节：`/wbm search`、邮件收件人补全、商店/AH 配方着色。
- [x] 文档化不做项：账号共享→`profiles.sync`；要塞/盟约/天赋/法术书/旧版考古等（见 `ARCHITECTURE.md` Scope boundaries）。

### 5.5 风险与不做清单

| 风险/决策 | 说明 | 缓解 |
|---|---|---|
| 内存/性能继续恶化 | 日志已显示 addon 超阈值、Dungeon 单次 SetData 533ms | Phase 0 止血；新数据按预算/上限/懒加载；每次变更跑 perf 日志检查；新增回归 |
| 数据结构与旧版兼容 | 用户已有 SavedVariables；修改 `characters` 字段可能影响现有模块/测试 | schema 版本 + 幂等迁移；保留旧字段读取；不重命名现有 key/module/view |
| 扫 API 受限/秘密值/战斗锁定 | 部分 API 在战斗/受限状态不可用；新增扫描可能触发 taint/报错 | 按 `WOW_API_NOTES.md` 先验证并记录；只读、pcall/守卫、战斗中跳过；只存可访问值 |
| 重复页面/入口膨胀 | 直接按 Altoholic 建 8 个 Tab 会与现有页面重叠 | 新模块只放 `warband` 分组；复用的直接升级现有 `inventory`/`quest`/`dungeon`/`tooltip` 页面 |
| 公会通讯/账号共享安全 | 远程请求、跨账号数据传递复杂且易被滥用 | 不在本期做；明确由 `profiles.sync` 替代；未来独立评审 |
| 版本演进/插件体积 | 成就/任务/配方矩阵若存全量会放大 SavedVariables 和内存 | 只存 ID/状态、紧凑字符串/位图、限量、过期清理；不抄 DataStore 静态数据 |
| 玩家预期管理 | WarbandMate 与 Altoholic 的 UI 语言不同（WM 自绘统一暗色风格，非拍卖行框架） | 用 WM 组件/风格实现能力，不复制 Altoholic 仿 AH 外观；在发布说明中写清对标能力与替代方案 |

---

## 6. 建议立即启动的最小切片（MVP）

若只先做一个迭代，建议交付顺序：

1. **修现有 perf 热点** + `characters` schema v2 数据字段与服务；
2. **`summary` 模块 → `summary.account`**（Account Summary + Experience + Skills + Activity 基础列；服务器分组/合计；核心筛选：阵营/等级/职业/种族/收藏；Alt 分组/银行标记数据先预留）——这是 Altoholic 与 WarbandMate 差距最大、用户感知最强的一块；
3. **`inventory.search` 筛选与结果列升级**（位置/品质/槽位/资料片/等级/邮箱/公会/已知配方）；
4. **Tooltip 逐存储拆分与配方归属**；
5. 补齐测试、文档（`CONTRACT.md`/`TERMINOLOGY.md`/`ARCHITECTURE.md`/`UI_STANDARD.md`/`COMPONENTS.md`/`CHANGELOG.md`）与部署验证。

此切片完成后，WarbandMate 即覆盖 Altoholic 最核心的“账户汇总 + 全库搜索 + 数量 Tooltip”体验，同时不破坏现有 8 分类体系与独有功能。
