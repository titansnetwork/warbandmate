# WarbandMate v2 第三方插件功能整合设计

> **实施状态（2026-12-24）**：阶段 1–3 均已落地并有回归测试；本文保留原始分析与设计取舍，实际实现与本文的差异如下：
> - **Chat**：已实现 `chat.timestamps`、`chat.copy`（额外增加 `timestamps` 选项并持久化 200 条记录）、`chat.classColors`、`chat.itemIcons`、`chat.linkUrls`、`chat.commandHistory`（`AddHistoryLine` + 上下键，带聊天锁定守卫）、`chat.keepEditBox`；额外新增 `chat.quickMode`（修饰键 + 上下键循环频道）。`chat.restore`、`chat.shortChannels`、`chat.compactText` 经低价值/原生过滤器限制评估后移除，不在功能清单中。
> - **Ledger**：归入 `items › economy`（与 `gold` 相邻），四个视图、八个监听器、记录上限/忽略转移/清空控件和 `ledger@1` 服务均已实现；服务暴露 `GetEntries(filter)`（快照拷贝）、`GetItemStats`、`GetSummary`、`HasData`。制作订单、贸易站、任务台、训练、修理、交通与交易监听器已包含；声望文本解析与拍卖页独立选中统计条未加入（行情统计由 `tooltip.ledger` 展示），相关细节按当前文档为准。
> - **Tooltip**：`tooltip.itemid`、`tooltip.unitInfo`、`tooltip.cursor`、`tooltip.ledger`、`tooltip.inventory`（已扩展逐存储拆分/角色/公会页签/银行角色/炉石/配方/明细条数等选项）与 `tooltip.nofade` 均已实现；另新增 `tooltip.market`、`tooltip.itemInfo`、`tooltip.collections`、`tooltip.player`、`tooltip.currencyID`、`tooltip.questID`、`tooltip.achievementID`。
> - 详细现状以 `ARCHITECTURE.md`、`TERMINOLOGY.md`、`CONTRACT.md` 与 `QUALITY_AUDIT_2026-12-24.md` 为准。

来源插件（本地安装目录 `D:\Program\World of Warcraft\_retail_\Interface\AddOns\`）：

- `Journalator` + `Journalator_Display` / `Journalator_OptionsUI` / `Journalator_Statistics`
- `Chattynator`
- `TinyTooltip-Remake`

目标：只提取对 WarbandMate（下称 WM）用户有价值、且能按 v2 契约低风险实现的功能；
不复制它们的完整窗口/换肤/框架替换实现，不引入第三方库（Archivist、LibDeflate、
LibSerialize、LibStub、LibDataBroker、LibDBIcon 等）。

## 1. 结论摘要

| 来源 | 采用 | 暂不采用 | 落点 |
|---|---|---|---|
| Journalator | 收支记录（拍卖行、商人、修理、交通、训练、邮件、交易、制作订单、任务、拾取、贸易站、时光徽章、任务台）、时间/角色筛选、按类型汇总、拍卖成交率与最近成交/买入价、物品提示行情行 | 压缩归档存储、独立主窗口、小地图图标、DataBroker、CSV 导出对话框、独立统计插件、忽略角色明细编辑器 | 新模块 `ledger`（收支账本）+ `Tooltip` 模块新增行情特性 + `ledger` 服务 |
| Chattynator | 聊天输入历史、复制聊天增强（条数/时间戳/清理）、频道简称、紧凑提示文本、玩家名职业着色、消息内物品图标、URL 可点击复制、编辑框常显 | 替换暴雪聊天框/皮肤/自定义标签页/窗口布局、消息淡出、按钮栏、标签闪烁、密语新标签、战斗记录标签、导入导出、自定义字体颜色编辑 | 现有 `Chat` 模块（配置页）扩展 |
| TinyTooltip-Remake | 物品/法术提示扩展（ID、图标 ID、最大堆叠、资料片、加成/宝石/强化 ID）、单位提示目标与“被谁选中”、鼠标锚定增强（光标右侧、战斗中隐藏/修饰键显示、单位框架回退默认）、禁用淡出（已有） | 整体换肤/字体/边框/背景、生命条重绘、完整单位元素构建器、模型、快速焦点、跨插件异步查询（物品等级/成就点）、坐骑/区域/M+ 分数、导入导出、按角色配置、公告 | 现有 `Tooltip` 模块（配置页）扩展 |

另外：`Loot` 与 `Vendor` 模块继续负责“最近拾取 / 补货 / 自动修理与出售”等操作型功能，
`ledger` 只负责“记录与查询资金/物品往来”，不把 Journalator 的 15 个标签页照搬进
`Loot` / `Vendor`，避免同一事件出现两套记录。

## 2. 现状与差距

- `addons/WarbandMate/Modules/Chat.lua`：仅有 `chat.timestamps`、`chat.copy`（内存最多
  20 条）、`chat.restore`（存档 100 条）；复制通过 `WarbandMateAPI:CopyText` 直接写剪贴板。
- `addons/WarbandMate/Modules/Tooltip.lua`：已有 `tooltip.itemid`（仅物品/法术 ID）、
  `tooltip.inventory`（背包/货币总数）、`tooltip.cursor`（角落/光标中心 + 战斗中保持默认）、
  `tooltip.nofade`（立即隐藏）。扩展点集中在 `TooltipDataProcessor` 回调与
  `GameTooltip_SetDefaultAnchor` 只读 hook，已处理秘密值与受限框架。
- `addons/WarbandMate/Modules/CharacterData.lua` 的 `gold` 页：记录金币快照和简单
  `goldLedger.entries`，没有交易级流水、没有筛选与分类汇总，也没有拍卖行情统计。
- `addons/WarbandMate/Modules/Loot.lua` / `Vendor.lua`：仅记录 `LOOT_OPENED` 最近 50 条
  与补货清单，不做金额核算。
- 文档 `docs/v2/TERMINOLOGY.md` / `CONTRACT.md` 的已批准页面列表目前没有 `ledger`。

## 3. 源插件分析

### 3.1 Journalator（+ Display / OptionsUI / Statistics）

核心构成：

- 监听器（`Source/Monitor/*.lua`）在游戏事件发生时写入环形日志：
  - 拍卖行：收件箱成交/买入/过期/取消（`AuctionMail` 解析 `MAIL_INBOX_UPDATE`、
    `CLOSE_INBOX_ITEM`），寄售费用（hook `PostItem` / `PostCommodity`），
    购买时光徽章（`TOKEN_BUY_RESULT`）。
  - 商人：出售/购买/退款（hook 商人按钮与 `C_Container`，结合 bag/equipment GUID
    追踪物品变化），修理（hook `RepairAllItems`/`AttemptAutoRepair` 等并监听
    `PLAYER_MONEY`、`UPDATE_INVENTORY_DURABILITY`）。
  - 其他：交通（`TakeTaxiNode` + `PLAYER_INTERACTION_MANAGER_FRAME_HIDE`）、训练
    （`BUY_TRAINER_SERVICE`/`PLAYER_MONEY`/`TRAINER_UPDATE`）、贸易站
    （`PERKS_PROGRAM_PURCHASE_SUCCESS`/`REFUND_SUCCESS`）、普通邮件（hook `SendMail`、
    `TakeInboxItem`、`TakeInboxMoney`、`AutoLootMailItem`）、交易
    （`TRADE_SHOW`/`TRADE_*`/`ERR_TRADE_COMPLETE`）、制作订单（hook
    `PlaceNewOrder`、`FulfillOrder`、`CraftRecipe`/`RecraftRecipeForOrder` 与订单邮件）、
    任务（`QUEST_TURNED_IN`/`QUEST_LOOT_RECEIVED`/`QUEST_CURRENCY_LOOT_RECEIVED` 以及
    声望文本解析）、拾取（`LOOT_READY`/`LOOT_OPENED`/`LOOT_SLOT_CLEARED`/`LOOT_CLOSED`
    与 `GetLootSourceInfo`）、任务台（`GARRISON_MISSION_BONUS_ROLL_*`）。
- 存储：`Archivist` + `LibSerialize` + `LibDeflate` 把日志分片压缩进
  `SavedVariables`（`STORE_SIZE_LIMIT = 1500` 条/片），展示时按时间范围懒加载。
- Display：独立的 `ButtonFrameTemplate` 窗口，8 个主标签（Summary、Auction House、
  Vendors、Crafting Orders、Questing、Looting、Mail、Trades）及子标签；支持时间范围
  （1 小时～全部）、服务器/角色/阵营筛选、按类型/角色/日/月汇总、累计金额与 CSV 导出。
- Statistics：额外缓存每个服务器每个物品名的成交/失败次数、最近成交/买入价、
  最高/最低/均价，并挂到物品提示。
- OptionsUI：基础选项（详细状态、忽略角色间转移、小地图图标）、提示选项（7 个开关）、
  监听器开关。

可整合价值高，但必须简化实现：

- WM 不需要 `LibSerialize/LibDeflate`：条目上限 + 紧凑字段即可；
- WM 已有统一窗口/UI 组件，不需要独立窗口、小地图图标和 DataBroker；
- 解析式监听器（商人、邮件、制作订单）在 12.x 存在 API 变动和秘密值风险，
  需要统一 `pcall` + `issecretvalue` + “只读 hook、不改暴雪帧”的保护层，并分阶段上线。

### 3.2 Chattynator

核心构成：

- 用自建 `ChatFramePool` 聊天框替换暴雪聊天框，把 `ChatFrame1/2..` 与标签按钮挂到隐藏
  父级、重写 `GeneralDockManager` 行为，并自行存储/渲染消息（`Core/Messages.lua` 约 58KB）。
- 配置（`Core/Config.lua`）：窗口位置/尺寸/标签/频道分组/颜色、编辑框位置尺寸与常显、
  皮肤（Blizzard/Dark/Boxed/ElvUI/GW2）、行距/字距/对齐/淡出/字体/描边、时间戳格式与
  位置、消息修饰（缩短频道、职业着色、等级、物品图标、隐藏姓氏、URL 链接、紧凑文本、
  隐藏冗余）、按钮栏/标签栏/密语新标签/提示音/战斗记录标签/复制时间戳等。
- 独立功能：命令输入历史（`Core/CommandHistory.lua`，200 条，上下键，排除安全命令、
  战斗中锁定）、复制聊天对话框（最近 200 条，带时间戳与链接清理）、
  API（`Chattynator.API` 修饰器/过滤器/自定义标签）。

采用策略：WM 不替换聊天框，只在暴雪原生聊天管线上做增量：

- 消息类功能使用 `ChatFrame_AddMessageEventFilter`（`ChatFrameUtil.AddMessageEventFilter`
  存在时按运行时能力判断）在消息进入聊天框前修改文本；停用时
  `ChatFrame_RemoveMessageEventFilter`，不改帧结构、不改 `GeneralDockManager`；
- 输入历史 hook `ChatFrame1EditBox` 的 `AddHistoryLine` / `OnKeyDown` / `OnHide`，
  带 `issecretvalue` 与 `C_ChatInfo.InChatMessagingLockdown()` 守卫；
- URL 链接用自有 `addon:warbandmateurl:` 协议，点击后打开 WM 复制对话框；
- 所有消息过滤器都做 `pcall` 包裹，遇到秘密值或格式字符串缺失时原样放行。

### 3.3 TinyTooltip-Remake

核心构成：

- 替换/增强 `GameTooltip` 及多个 `SharedTooltip` 实例：样式（背景/边框/字体/缩放/
  顶部遮罩/更多框架换肤）、鼠标锚定（角落、光标右侧、光标中心、静态位置；战斗中隐藏、
  修饰键临时显示、战斗中回默认、单位框架回默认）、生命条（`GameTooltipStatusBar`
  高度/颜色/文字/百分比/材质/位置）、单位提示元素构建器（玩家/NPC 几十种字段）、
  目标与被选中人数（0.2 秒刷新）、物品/法术/任务/战宠/坐骑/链接 ID 附加、模型、快速焦点、
  跨插件查询（物品等级、成就点、M+ 分数）、导入导出、按角色配置、公告。
- 物品信息通过 `OnTooltipSetItem` / `TooltipDataProcessor` 后置回调追加；ID/扩展信息
  在 `LinkID.lua` 中解析链接里的强化 ID、宝石 ID、加成 ID、图标 ID、最大堆叠、资料片。

采用策略：保持 WM 现有“只追加、不换肤”的方向，提取信息类和锚定类能力，跳过整套皮肤与
单位元素构建器；新增实现沿用 `Tooltip.lua` 已有的弱表状态、上下线清理和秘密值守卫模式。

## 4. 整合方案

### 4.1 模块与文档映射

| 类型 | id / 名称 | 变化 |
|---|---|---|
| 新内置模块 | `ledger` 收支账本 / Ledger | 新增 `addons/WarbandMate/Modules/Ledger.lua`，加入 `WarbandMate.toc`；分类 `items`、分组 `economy`、order 55（紧邻 `gold`；与初始草案的 `character` 不同，按最终 8 分类信息架构落地） |
| 现有模块 | `chat` 聊天 / Chat | 归入 `interface` › `chat`，精简配置分组并支持说/队/团/副/会/官/喊/密快速频道切换 |
| 现有模块 | `tooltip` 提示信息 / Tooltips | 扩展特性与选项，仍为配置页 |
| 文档 | `TERMINOLOGY.md` / `CONTRACT.md` | 已批准页面列表新增 `ledger`；服务列表补充 `ledger` v1 |
| 服务 | `WarbandMateAPI:RegisterService("ledger", 1, api)` | 供 `tooltip.ledger` 等特性按 `requires` 可选依赖 |

`ledger` 模块视图（都使用 948 宽度、1:1 双栏或单栏列表、`UI:CreateList` / `UI:CreateTable`
/ `UI:CreateDropdown` / `UI:CreatePanel`，不调用 `UI:AddPageHeader`）：

1. `ledger.summary` 总览
   - 左侧：筛选区（时间范围：全部/最近一年/6 个月/3 个月/1 个月/1 周/1 天/1 小时；角色
     下拉；刷新按钮），收入/支出/净额/记录数统计卡，当前时间范围内的按类型汇总列表。
   - 右侧：按角色汇总列表；底部提示当前启用的监听器数量与记录上限。
2. `ledger.auction` 拍卖行
   - 顶部筛选下拉：成交（发票）、寄售、失败（过期/取消）、时光徽章。
   - 列表列：时间、物品、数量、单价、收入/支出、角色、来源；失败行显示过期/取消。
   - 页面下方或顶部统计行显示所选物品的成交率/最近成交/最近买入（由行情缓存实时计算）。
3. `ledger.vendors` 商人
   - 筛选下拉：出售、购买、修理、交通、训练、贸易站。
   - 列表列：时间、物品/目的地/训练项、数量、金额、角色/来源。
4. `ledger.records` 往来
   - 筛选下拉：邮件、交易、制作订单、任务、拾取、任务台。
   - 列表按类别复用统一字段：时间、物品/对象、数量、价值、对方/来源、角色。
   - 空状态用 `UI:CreateEmptyState` 明确提示“先在设置中开启对应监听器”。

设置（模块自动生成的“设置”子页）：

- 特性（全部默认关闭，符合 WM“写入/记录类默认关闭”的习惯；每个特性带中文/英文关键词）：
  - `ledger.monitor.auction` 拍卖行记录：选项 `invoices`、`postings`、`failures`、`tokens`
    （默认 true）。
  - `ledger.monitor.vendor` 商人记录：选项 `items`、`repairs`、`taxis`、`training`、
    `tradingPost`（默认 true）。
  - `ledger.monitor.crafting` 制作订单记录：选项 `placing`、`fulfilling`、`mail`
    （默认 true）。
  - `ledger.monitor.quest` 任务记录：选项 `rewards`（默认 true）。
  - `ledger.monitor.loot` 拾取记录（默认 true）。
  - `ledger.monitor.mail` 邮件记录：选项 `sent`、`received`（默认 true）。
  - `ledger.monitor.trade` 交易记录（默认 true）。
  - `ledger.monitor.mission` 任务台记录（默认 true）。
- 自定义控件（`controls`）：
  - 标题“记录与存储”；
  - `ledger.maxEntries` 滑块：500–5000，步长 500，默认 2000（超出后按最旧条目淘汰）；
  - `ledger.ignoreTransfers` 布尔：忽略战团角色之间的转移（默认 true；按
    `GetCharacterKey` 判断双方是否均为本战团已记录角色，不改变原始条目，只在汇总/筛选
    时排除，避免“把金币从 A 邮寄给 B”被算成支出+收入）；
  - `ledger.clear` 按钮：`UI:ShowConfirmDialog` 二次确认后清空 `data.entries` 和行情缓存。
- 命令：`/wbm ledger` 自动注册；不增加旧式斜杠命令。

数据模型（`WarbandMateDB.modules.ledger.data`）：

```lua
data = {
  version = 1,
  entries = { -- 环形/淘汰数组，最新在末尾，最多 maxEntries 条
    {
      t = 1700000000,          -- 服务器时间
      kind = "ah_sale",        -- ah_sale/ah_buy/ah_posting/ah_fail/vendor_sell/vendor_buy/
                               -- repair/taxi/training/tradingpost/mail_sent/mail_recv/
                               -- trade/craft_place/craft_fulfill/quest/loot/mission/token
      amount = 12345,          -- 铜币，正=收入，负=支出
      itemID = 12345,          -- 可空
      itemLink = "|c...|Hitem:...|h[...]|h|r", -- 可空，入库前去掉易变信息或保留链接
      itemName = "...",        -- 可空
      count = 1,
      char = "Name-Realm",     -- 角色键
      other = "Name-Realm",    -- 对方角色/来源名（可空）
      sub = "expired",         -- 失败原因等细分类（可空）
      src = "VendorName",      -- 来源名称（可空）
      detail = { ... },        -- 可选：制作订单/任务等额外字段，保持小体积
    },
  },
  market = {                   -- 行情缓存：按服务器 + 物品键（itemID 或 itemName）聚合
    ["Realm"] = {
      [itemKey] = {
        successes = 0, failures = 0,
        lastSold = { value = 0, time = 0 },
        lastBought = { value = 0, time = 0 },
        sold = { min = nil, max = nil, sum = 0, count = 0 },
        bought = { min = nil, max = nil, sum = 0, count = 0 },
      },
    },
  },
}
```

- 服务 `ledger` v1：`GetItemStats(itemIDOrLinkOrName, realm)`、`GetEntries(filter)`、
  `GetSummary(filter)`、`HasData()`；所有查询只读。
- 写入路径统一走内部 `AppendEntry(entry)`：秘密值/非字符串/NaN 金额直接丢弃，
  `pcall` 保护，写入后只在账本页可见时请求刷新，避免每条记录都重建 UI。
- 解析式监听器风险控制：优先使用官方事件与安全 API；对必须 hook 的全局函数用
  `hooksecurefunc` 只读监听，不覆盖全局函数；战斗锁定内不修改任何帧；邮件/制作订单/
  商人解析失败只跳过当次记录并写入 `ctx:LogError`（限频），不影响游戏功能。
- `Loot` / `Vendor` 现有功能保留，不互相依赖；后续可在 `ledger.records` 内复用它们的
  物品展示风格，但不共享事件状态。

`Tooltip` 模块新增 `tooltip.ledger` 市场行情特性：

- `requires = { { id = "ledger", min = 1, optional = true } }`，服务不可用时静默跳过。
- 选项：`lastSold`（默认 true）、`lastBought`（默认 true）、`saleRate`、`successes`、
  `failures`、`soldStats`、`boughtStats`（默认 false）；另外提供“按住修饰键才显示”可
  作为后续选项，不在首版加入。
- 输出到物品提示末尾（追加行、不修改原行）：最近成交价、最近买入价、成交率、
  成功/失败次数、成交/买入最低-最高-均价；价格用 `UI:FormatMoney`，颜色使用中性提示色。
- 以物品链接解析 itemID + 品质（链接键）优先，其次物品名回退；只有当前服务器有数据时
  才显示；去重避免 `TooltipDataProcessor` 和 `OnTooltipSetItem` 回退路径重复追加。

### 4.2 Chat 模块扩展（Chattynator）

保留现有 3 个特性 id 与命令 `/wbm chatcopy`、`/wbm chathistory`，向后兼容已保存选项：

| 特性 id | 名称（中/英） | 默认 | 说明 / 选项 |
|---|---|---|---|
| `chat.timestamps`（升级） | 聊天时间戳 / Chat Timestamps | false | 移除无效的 `mode`（全部/当前窗口）选项并向后兼容旧存档值 `default/all/current`：显示前归一化为合法格式；保留 `format` 下拉：24 小时制 `%H:%M`（默认）、12 小时制 `%I:%M %p`、带秒 `%H:%M:%S`。`showTimestamps` CVar 仅接受 strftime 格式串或 `none`，不能写入 all/current；启用时用合法格式覆盖遗留值，停用时恢复旧 CVar（遗留 all/current 恢复为 none） |
| `chat.copy`（升级） | 复制最近聊天 / Copy Recent Chat | false | 选项 `count`（滑块 20–200，默认 50）；复制对话框改用 `UI:ShowCopyDialog`，附带可复制的时间戳与链接清理；过滤 `issecretvalue` 文本为 `???` |
| `chat.restore`（已移除） | 保存聊天记录 / Save Chat History | 已移除 | 低价值/与持久化聊天记录重叠，最终功能清单不包含；历史存档字段保留兼容 |
| `chat.commandHistory`（新增） | 聊天输入历史 / Chat Input History | false | 每角色保存最近 200 条已发送输入（`db.data.chat.commandHistory[charKey]`），在聊天编辑框按上下键调出；选项 `limit` 滑块 20–300，默认 200。排除安全命令，`issecretvalue` 与 `C_ChatInfo.InChatMessagingLockdown()` 时跳过；关闭编辑框时恢复临时草稿（与 Chattynator 行为一致） |
| `chat.shortChannels`（已移除） | 精简频道前缀 / Short Channel Tags | 已移除 | 原生聊天前缀由客户端渲染，过滤器无法稳定重写所有频道前缀，且低价值；最终不实现 |
| `chat.compactText`（已移除） | 精简提示文本 / Compact System Messages | 已移除 | 依赖大量本地化格式串替换且易随版本失真，低价值；最终不实现 |
| `chat.classColors`（新增） | 玩家名职业着色 / Class-Color Player Names | false | 在消息文本的 `|Hplayer:...|h...|h` 链接中按职业色着色（队伍/团队/公会/密语等事件过滤器通用）；不改变暴雪聊天框颜色配置 |
| `chat.itemIcons`（新增） | 消息物品图标 / Item Icons in Chat | false | 在 `|Hitem:...|h[...]|h` 链接前插入内联物品图标；`C_Item.GetItemInfoInstant` 不可用或缺图标时保持原文 |
| `chat.linkUrls`（新增） | 链接化网址 / Clickable URLs | false | 把 `http://`、`https://`、`www.` 文本变为 `|Haddon:warbandmateurl:...|h[...]|h` 链接；hook 只读聊天链接入口，命中自有协议时打开 `UI:ShowCopyDialog(url)`；不拦截其他链接 |
| `chat.keepEditBox`（新增） | 保持编辑框显示 / Keep Edit Box Visible | false | hook 原生 `ChatEdit_DeactivateChat` / `ChatFrameUtil.DeactivateChat` 与激活函数，使聊天输入框不自动隐藏（停用后恢复默认行为）；不移动/缩放编辑框 |

实现约束：

- 在 `activate` 中才注册 `ChatFrame_AddMessageEventFilter`，`deactivate` 中移除；过滤器
  只返回 `false, 新文本, select(2, ...)`，不吞消息；
- 多个特性同时启用时共享一个内部过滤器分发器或按特性独立注册，任一特性关闭即可独立移除；
- 所有字符串/事件参数先用 `issecretvalue` 检查，非字符串/受保护值直接原样返回；
- 不替换聊天框、不修改 `ChatFrame1`/标签栏/按钮的父级或事件注册，因此不会与
  Chattynator/TinyTooltip 发生框架所有权冲突；如果用户同时启用 Chattynator，消息过滤器
  仍可叠加，但 WM 不承诺修改 Chattynator 自绘消息（在文档中说明）。

暂不整合（说明原因）：

- 聊天框皮肤/标签页/窗口布局/字体/淡出/按钮栏/标签闪烁/密语独立标签/战斗记录标签：
  需要替换暴雪聊天框，属于大范围框架所有权改造，超出轻量配置页定位且与原生体验冲突；
- 按角色保存历史/头发名后缀隐藏/等级前缀/时间戳右对齐/时间戳分隔符：依赖
  Chattynator 自建消息管线的 `typeInfo` 或 Forevername 特性，原生过滤器拿不到同等数据
  或收益低，后续如确有需要再单独评估。

### 4.3 Tooltip 模块扩展（TinyTooltip-Remake）

现有 `tooltip.itemid`、`tooltip.inventory`、`tooltip.cursor`、`tooltip.nofade` 保持 id：

| 特性 id | 变化 | 选项 / 行为 |
|---|---|---|
| `tooltip.itemid` | 升级 | 追加内容选项（布尔）：`spellID`（默认 true）、`iconID`、`maxStack`、`expansion`、`bonusID`、`gemID`、`enhancementID`、`itemIconInTitle`（默认 false，首版不修改原行，仅当显式开启时才安全地给第一行加图标并 `pcall`，失败则跳过）、`modifierShowAll`（按住 Shift/Ctrl/Alt 显示全部，默认 false）。物品 ID 作为特性开关本身；法术 ID 保留原选项语义，默认在开启后显示。通过 `TooltipDataProcessor` 的 Item/Spell 后置回调追加，回退到 `OnTooltipSetItem`/`OnTooltipSetSpell`；用“字段标签”去重；不修改暴雪原有行（除显式开启的标题图标） |
| `tooltip.unitInfo` | 新增 | 单位提示追加：`target`（目标行，默认 true）、`targetedBy`（被选中人数，默认 true）、`refreshInterval` 固定 0.2 秒。实现用 `TooltipDataProcessor` 的 Unit 后置回调/`GameTooltip:HookScript("OnTooltipSetUnit")` 识别当前 `unit`，目标变化时在有限时长的 ticker 内节流刷新（只对当前显示的 `GameTooltip`）；用 `UnitExists`/`UnitName`/`UnitIsUnit` 等结果先做秘密值判断，全部失败则隐藏附加行；不绘制生命条和模型；停用即清理 Hook/定时器状态 |
| `tooltip.cursor` | 升级 | 选项 `anchor` 扩展为 `corner`（鼠标角落，默认）、`cursor`（光标中心）、`cursorRight`（光标右侧）；保留 `noCombat`（战斗中保持默认位置）；新增 `hideInCombat`（战斗中隐藏提示，默认 false）、`modifierShowInCombat`（select：`none`/`alt`/`ctrl`/`shift`，默认 `none`；仅与 `hideInCombat` 生效）、`returnOnUnitFrame`（单位框架提示回退到默认位置，默认 false）。通过 `GameTooltip_SetDefaultAnchor` 只读 hook，判断 `IsForbidden`、`InCombatLockdown`、单位框架来源后决定锚点或跳过；不接管暴雪默认锚点逻辑，停用后立即恢复 |
| `tooltip.ledger` | 新增 | 引用 `ledger` 服务显示市场行情行（见 4.1），选项见上；服务缺失或无数据时不显示任何行 |
| `tooltip.inventory` / `tooltip.nofade` | 保持 | 现有行为、选项、默认值不变 |

单位提示实现注意：

- `GameTooltip:GetUnit()` 与 `GetMouseFocus().unit` 可能返回受保护或秘密值，取不到单位时
  不追加任何内容；
- 被选中人数通过 `GetNumGroupMembers()` 遍历团队/小队单位目标匹配（`UnitIsUnit(unit.."target", target)`），
  单人和团队场景分别处理，最多遍历固定数量单位，避免每帧轮询；
- 不修改 `GameTooltipStatusBar`（暴雪创建的框架只读，不写自定义字段）。

暂不整合：整体皮肤/字体/缩放/边框/遮罩/背景、生命条自定义（位置/材质/颜色/文字/百分比）、
完整玩家/NPC元素构建器（图标/头衔/公会/移动速度/M+分数/坐骑/区域等）、模型显示、
灰色死亡目标、快速焦点、物品等级/成就点异步查询、战宠来源、任务边框、导入导出、
按角色配置、公告、更多框架换肤。

## 5. 交互与 UI 规范落地

- 新页 `ledger` 4 个视图 + 自动“设置”子标签；配置页 `chat`、`tooltip` 不新增视图。
- 筛选/下拉/按钮/统计卡使用现有组件：`UI:CreatePanel`、`UI:CreateLabel`、
  `UI:CreateDropdown`、`UI:CreateButton`、`UI:CreateList`、`UI:CreateEmptyState`、
  `UI:ShowConfirmDialog`、`UI:ShowCopyDialog`、`UI:FormatMoney`、`UI:FormatDateTime`。
- 列表行复用 `onBind` 中的 `if not row.name then ... end` 模式；金额列右对齐；
  空状态文案提示对应监听器；筛选状态保存在视图局部闭包，不写入存档。
- 所有新文本走 `ns.T(en, zh)`，关键词中英文齐全，禁止 `AH`、`M+`、`装等` 等术语；
  一律用“拍卖行 / 史诗钥石 / 物品等级 / 战团”。
- 新特性/选项默认关闭；记录类特性关闭时不得注册任何事件或 hook。
- `ledger` 设置中的“清空记录”使用确认对话框，避免误删。
- 视图 `refresh` 仅在账本页可见且数据变化时重绘列表；条目写入不直接操作 UI。

## 6. 测试与验收

1. `tests/v2/run.lua`：
   - `ledger` 模块注册、4 个视图与设置页可创建/刷新（空数据、有数据、超上限淘汰）；
   - `AppendEntry` 过滤秘密值/非法金额/超限淘汰、`ignoreTransfers` 汇总过滤、行情统计增量、
     服务只读 API；
   - Chat 过滤器的文本变换（频道简称/职业色/物品图标/URL）与移除后不再生效、输入历史
     上下键与秘密值/锁定守卫、时间戳 CVar 恢复；
   - Tooltip 追加行去重、`tooltip.ledger` 无服务降级、锚点选项中战斗/隐藏/单位框架回退、
     停用后状态清理。
2. `python scripts/check_v2.py`（TOC 文件列表、banned 词、术语）与 `lua tests/v2/run.lua`。
3. 部署后游戏内 `/reload`，再执行
   `powershell -NoProfile -ExecutionPolicy Bypass -File tools\Get-WarbandMateLog.ps1 -Last 20 -Full`；
   当前存档中的 `UNKNOWN() blocked`、`VOID_TRANSFER_DONE`、`Frame:UnregisterEvent() blocked`
   属于旧版 1.6.26 记录且 v2 源码中不存在这些路径，本次改动不得引入新的 blocked/forbidden/error 条目。
4. 手动验收清单：拍卖行成交/寄售/失败与邮件收取、商人出售/购买/修理、交易完成、任务与拾取、
   聊天过滤器各开关与共存插件、提示框物品/法术/单位/锚定/行情显示。
5. 更新 `CHANGELOG.md` 记录运行时日志检查结果与新功能；版本号如发布则同步
   `WarbandMate.toc`、`Core/Init.lua`、伴随插件 `.toc` 与 `docs/v2/CONTRACT.md`。

## 7. 分阶段实施计划

| 阶段 | 内容 |
|---|---|
| 阶段 1（低风险、纯增量） | `Tooltip` 扩展（`tooltip.itemid` 选项、`tooltip.unitInfo`、`tooltip.cursor` 锚定增强）；`Chat` 扩展（时间戳格式、复制聊天升级、输入历史、频道简称、紧凑文本、职业色、物品图标、URL、编辑框常显）；补测试与文档 |
| 阶段 2（账本核心） | 新增 `ledger` 模块、存储/服务/清空与上限控件；监听器：拍卖行（成交/寄售/失败/时光徽章）、商人（买卖/修理/交通/训练）、交易、邮件、任务、拾取；4 个视图 + 设置页；`tooltip.ledger` 行情行 |
| 阶段 3（长尾记账） | 制作订单（下单/完成/邮件成功失败）、贸易站、任务台、声望、详细状态/忽略转移完善；补全手动验收与性能/存档大小检查 |

## 8. 已确认决定

1. Journalator 记账功能采用“新增独立顶层页面 `ledger`（收支账本）”，不并入现有 `gold`
   页；`gold` 保持战团金币快照总览，二者在角色分类中相邻。
2. 原始设计阶段仅完成分析与设计；现已按阶段 1 → 阶段 2 → 阶段 3 完成实现（当前最终状态见本文顶部“实施状态”）。
