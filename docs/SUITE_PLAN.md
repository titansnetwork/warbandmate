# WarbandMate 子插件规划（v1）

> 参考对象：Enhance QoL（EQOL）的模块化、设置中心、DataHub/Streams 与发布工程。
> 目标客户端：Retail 12.1.7；考古另见 Classic 分支说明。
> 本文是规划稿，不代表已全部实现。

## 当前进度（1.1.0）

- 宿主插件 API v1：注册、标签页、命令、生命周期、错误边界。
- `FishMate` 已迁移为 `WarbandMate_Fishing`，显示名 `FishingMate`，依赖宿主。
- 钓鱼插件已注册宿主标签页与 `/wm fish`，并删除重复 `ErrorLog.lua`。
- 规划文档移出 addon 目录；新增 `scripts/check.sh`、`scripts/package.sh`。
- 新增功能模块注册表与“体验增强”页；`WarbandMate_UI`、`WarbandMate_Quest`、`WarbandMate_Chat` 分别注册独立模块。
- 新增 `WarbandMate_Macros` / MacroMate：常用宏库、放大编辑器、字符计数与高亮预览。
- 新增 `WarbandMate_Inventory`：背包/银行/战团银行扫描、账号物品汇总、`inventory.items` DataHub 流与 `items` 服务。
- Tier A 子插件已全部完成 MVP：Fishing、Inventory、Cooking、Tooltip、Gold、Archaeology。
- Tier B 完成 MVP：Vendor、Teleport、Loot；窗口移动合并进 `WarbandMate_UI`，不再单独建插件。

---

## 0. 结论摘要

1. **WarbandMate 是宿主，不是“角色插件”**：负责窗口、设置中心、插件生命周期、共享数据与角色/战团上下文。
2. **专业插件采用“独立 addon + 强制依赖宿主”**，技术 ID 统一为 `WarbandMate_*`，界面品牌保留 `FishingMate / CookingMate / ArchaeologyMate`。
3. **不是每个标签页都拆插件**：角色、命名、宏、总览、缺口、配置、同步继续作为宿主内置模块。
4. **首批专业插件**：钓鱼（已有）、烹饪、考古（条件性）、库存/材料账本、Tooltip、金币账本。
5. **考古在 Retail 是遗留专业**：自 BfA 后无新内容，API 仍可用；Retail 只做“补全/成就”定位，Classic 才是主战场。
6. **工程化先做四件事**：共享插件 API、DataHub、测试/校验脚本、统一打包；再迁移 FishingMate。
7. **不要照搬 EQOL 的全部 UI 模块**：单位框架、动作条、背包 UI、伤害统计维护成本高，且与 EQOL/ElvUI 正面竞争。

---

## 1. Enhance QoL 的可借鉴点

Enhance QoL 的核心不是某个功能，而是“可组合的 QoL 工具集”：

| 做法 | 价值 | WarbandMate 的对应方案 |
|---|---|---|
| 每个功能可单独关闭 | 用户只承担自己需要的复杂度 | 插件级开关 + 插件内 feature toggles |
| 统一设置中心 | 多模块不散落 | `WarbandMate` 设置中心，插件注册页面 |
| `DataHub` + `Streams` | 数据采集与展示解耦，模块共享 | 宿主提供 DataHub，插件注册 provider |
| 模块化目录 | 功能边界清晰 | `Modules/`、`Locales/`、`Core/` |
| 可选依赖集成 | 不硬绑 ElvUI/Baganator 等 | `## OptionalDeps` + 运行时探测 |
| 多语言/多版本 | 同一套代码服务 Retail/Classic | `Locales/` + 分支 TOC |
| `.pkgmeta`/脚本/校验 | 发布可重复 | `scripts/`、`.luacheckrc`、打包脚本 |
| 功能默认保守 | 降低“装了就变样”的反感 | 所有写操作默认关闭或需确认 |

**不照搬**：

- EQOL 的 18 个 UI 模块（单位框架、动作条、背包、聊天、伤害统计）维护量巨大，且与成熟插件重叠。
- 大一统单体插件。WarbandMate 的插件应按“独立更新/独立启停”边界拆分。

---

## 2. 命名与品牌

### 2.1 命名原则

1. **文件夹/技术 ID 必须可分组**：AddOns 列表按文件夹排序，`WarbandMate_` 前缀能把套件聚在一起。
2. **显示标题保留品牌**：`FishingMate` 等名字继续出现在界面和文档里。
3. **依赖关系一眼可见**：看到 `WarbandMate_` 就知道需要宿主。
4. **命令统一入口**：`/wm fish`、`/wm cook`、`/wm arch`；保留短别名但不作为主入口。
5. **存档变量与文件夹对齐**：`WarbandMate_FishingDB`，避免全局冲突。
6. **本地化前缀统一**：`WM_FISH_*`、`WM_COOK_*`、`WM_ARCH_*`，与宿主 `WM_*` 同族。

### 2.2 候选方案对比

| 方案 | 示例 | 优点 | 缺点 | 结论 |
|---|---|---|---|---|
| A. 纯品牌 | `FishingMate`、`CookingMate`、`ArchaeologyMate` | 短、好记、品牌强 | AddOns 列表分散，依赖不明显 | 不推荐作为文件夹 |
| B. 纯套件 | `WarbandMate_Fishing` 等 | 分组清晰、依赖明确、可扩展 | 名字长、品牌弱 | 推荐作为技术 ID |
| C. 混合（推荐） | 文件夹 `WarbandMate_Fishing`，标题 `FishingMate · 钓鱼助手` | 兼顾分组与品牌 | 需要约定标题规范 | **采用** |
| D. EQOL 式拼接 | `WarbandMateFishing` | 紧凑、与 EQOL 类似 | 可读性差，长名字难扫读 | 不推荐 |

### 2.3 推荐命名矩阵

| 功能 | 文件夹 / TOC | 显示标题 | 主命令 | 别名 | SavedVariables | 本地化前缀 |
|---|---|---|---|---|---|---|
| 宿主 | `WarbandMate` | `WarbandMate 战团伙伴` | `/wm` | `/warbandmate` | `WarbandMateDB` | `WM_` |
| 钓鱼 | `WarbandMate_Fishing` | `FishingMate · 钓鱼助手` | `/wm fish` | `/fm` | `WarbandMate_FishingDB` | `WM_FISH_` |
| 烹饪 | `WarbandMate_Cooking` | `CookingMate · 烹饪助手` | `/wm cook` | `/cm` | `WarbandMate_CookingDB` | `WM_COOK_` |
| 考古 | `WarbandMate_Archaeology` | `ArchaeologyMate · 考古助手` | `/wm arch` | `/am` | `WarbandMate_ArchaeologyDB` | `WM_ARCH_` |
| 库存/材料 | `WarbandMate_Inventory` | `InventoryMate · 库存助手` | `/wm inv` | `/im` | `WarbandMate_InventoryDB` | `WM_INV_` |
| Tooltip | `WarbandMate_Tooltip` | `TipMate · 提示助手` | `/wm tip` | — | `WarbandMate_TooltipDB` | `WM_TIP_` |
| 金币账本 | `WarbandMate_Gold` | `GoldMate · 金币助手` | `/wm gold` | `/gm` | `WarbandMate_GoldDB` | `WM_GOLD_` |
| 商人/修理 | `WarbandMate_Vendor` | `VendorMate · 商人助手` | `/wm vendor` | — | `WarbandMate_VendorDB` | `WM_VENDOR_` |
| 传送 | `WarbandMate_Teleport` | `TeleportMate · 传送助手` | `/wm tp` | — | `WarbandMate_TeleportDB` | `WM_TP_` |

> 已迁移：文件夹 `WarbandMate_Fishing`，显示标题 `FishingMate · 钓鱼助手`，不做旧名兼容。

> 命名冲突提醒：CurseForge 上已有 “FishMate: One-key fishing” 和 “FisherMate”，`FishMate` 作为显示名容易混淆。`WarbandMate_Fishing` 的技术文件夹本身已足够唯一；显示名用 `FishingMate` 更准确，也更符合 “钓鱼伙伴” 的语义。

### 2.4 与 WarbandMate 的关系

```text
WarbandMate（宿主）
├── 窗口壳 / 标签页 / 设置中心
├── 插件注册表 / 生命周期 / 错误边界
├── 角色名册 / 快照 / 覆盖 / 周常 / 配置 / 同步
├── DataHub（角色、职业、库存、金币、冷却等只读数据流）
└── 共享 UI 组件 / 本地化 / 命令路由
        ▲
        │  ## Dependencies: WarbandMate
        │
┌───────┴──────────────────────────────────────────────┐
│ WarbandMate_Fishing   WarbandMate_Cooking   ...      │
│ 各自 DB / 设置 / 事件 / 标签页 / 命令 / 按键           │
└──────────────────────────────────────────────────────┘
```

职责边界：

- **宿主不碰插件的业务数据**；插件自己声明 SavedVariables、做 schema 迁移。
- **插件不直接调用另一个插件**；需要共享数据时走宿主 `DataHub` 或 `Services`。
- **插件可以完全禁用**；禁用后宿主和其他插件不受影响。
- **插件必须能在没有第三方插件时工作**；Auctionator/TSM/Baganator 只做可选增强。
- **专业插件强制依赖宿主**，不提供“无宿主独立模式”，避免复制一套 Core/UI/设置。

---

## 3. 子插件组合（Portfolio）

### 3.1 分层

**Tier S：宿主内置模块**

- 角色 / 总览 / 缺口 / 活动 / 命名 / 宏 / 配置 / 同步 / 设置
- 这些功能共享 `WarbandMateDB` 与角色上下文，拆成插件只会增加耦合成本。

**Tier A：专业与战团数据插件**

| 插件 | 价值 | 与宿主协同 | 建议顺序 |
|---|---|---|---|
| `WarbandMate_Inventory` | 账号材料/物品账本，材料搜索 | 烹饪、钓鱼、Tooltip、金币都依赖 | 1 |
| `WarbandMate_Fishing` | 钓鱼会话、鱼饵、提醒、统计 | 现成功能，验证插件 API | 2 |
| `WarbandMate_Cooking` | 配方、材料、专注、知识、周常 | 依赖 Inventory/Recipe 数据 | 3 |
| `WarbandMate_Tooltip` | 配方已知、材料数量、角色专业 | 低风险，提升全套件体验 | 4 |
| `WarbandMate_Gold` | 战团金币账本/历史 | 复用角色金币与快照 | 5 |
| `WarbandMate_Archaeology` | 考古点、文物、Survey 辅助 | Retail 遗留，Classic 优先 | 6 |

**Tier B：可选便利模块（有需求再做）**

| 插件 | 说明 | 风险 |
|---|---|---|
| `WarbandMate_Vendor` | 修理、卖灰色垃圾、商人状态（已实现） | 手动操作，默认不自动 |
| `WarbandMate_Teleport` | 法术/物品传送汇总（已实现） | 低风险，点击使用 |
| `WarbandMate_Loot` | 拾取提示、快速拾取、掉落记录（已实现） | 快速拾取默认关闭 |
| `WarbandMate_UI` | 窗口移动已并入界面模块 | 避免独立 MoverMate 重复实现 |

**Tier C：不做或长期观察**

- 单位框架、动作条、背包 UI、伤害统计、聊天窗口、冷却面板。
- 这些是 EQOL/ElvUI/Baganator/Details 的核心战场，投入产出比低。

### 3.2 优先级评分

评分 1–5，越高越优先：

| 插件 | 用户价值 | 宿主协同 | API 风险 | 维护成本 | 合规风险 | 综合 |
|---|---:|---:|---:|---:|---:|---:|
| Inventory | 5 | 5 | 3 | 4 | 1 | **4.4** |
| Fishing | 4 | 3 | 2 | 3 | 2 | **4.0** |
| Cooking | 5 | 5 | 3 | 4 | 1 | **4.4** |
| Tooltip | 4 | 4 | 2 | 2 | 1 | **4.2** |
| Gold | 4 | 4 | 1 | 2 | 1 | **4.2** |
| Archaeology (Retail) | 2 | 2 | 3 | 3 | 2 | **2.6** |
| Archaeology (Classic) | 4 | 2 | 2 | 3 | 2 | **3.4** |
| Vendor | 3 | 2 | 3 | 3 | 3 | **2.8** |
| Teleport | 2 | 1 | 1 | 3 | 1 | **2.2** |

### 3.3 组合策略

- **先做“数据底座”再做“展示”**：Inventory/DataHub 是 Cooking、Tooltip、Gold 的共同依赖。
- **先迁移已有功能，再写新功能**：FishingMate 迁移验证插件 API，成本最低。
- **考古单独决策**：Retail 只做轻量补全；若要认真做，开 Classic 分支。
- Tier B 已按需求完成；后续优先稳定与兼容，不继续扩张新模块。

---

## 4. 插件 API 与运行时

### 4.1 插件描述符

```lua
local PLUGIN = {
    id = "fishing",
    pluginApi = 1,
    version = "1.0.0",
    name = "FishingMate",
    tabs = {
        {
            id = "fishing",
            name = L.WM_FISH_TAB,
            create = function(panel)
                -- 构建 UI，设置 panel.refresh
            end,
        },
    },
    OnRegister = function(plugin) end,
    OnEnable = function(plugin) end,
    OnDisable = function(plugin) end,
}

local ok, err = WarbandMateAPI:RegisterPlugin(PLUGIN)
```

### 4.2 宿主 API（v2）

```lua
WarbandMateAPI.pluginVersion = 2
WarbandMateAPI:RegisterPlugin(plugin)
WarbandMateAPI:GetPlugin(id)
WarbandMateAPI:GetPlugins()
WarbandMateAPI:RegisterTab(id, name, createFn)
WarbandMateAPI:RegisterCommand(name, spec)
WarbandMateAPI:OpenTab(id)
WarbandMateAPI:RequestRefresh()
WarbandMateAPI:GetUI()
WarbandMateAPI:Print(message)
WarbandMateAPI:Debug(message)
WarbandMateAPI:LogError(pluginID, message)
WarbandMateAPI:RegisterFeatureModule(module)
WarbandMateAPI:CreateFeatureModule(spec)
WarbandMateAPI:SetFeatureEnabled(moduleID, featureID, enabled)
```

后续扩展（规划）：

```lua
WarbandMateAPI:RegisterSettingsPage(page)
WarbandMateAPI:RegisterDashboardCard(card)
WarbandMateAPI.DataHub:RegisterStream(provider)
WarbandMateAPI.DataHub:Subscribe(streamID, callback)
local items = WarbandMateAPI:GetService("items")
items:Count(itemID)
items:Find(itemID)
```

### 4.3 生命周期

1. 宿主通过 `## Dependencies: WarbandMate` 先加载。
2. 插件文件加载时注册描述符；此时宿主 UI 表已存在。
3. 宿主 `PLAYER_LOGIN` 调用插件 `OnEnable`。
4. 插件在 `OnDisable` 保存状态、取消计时器、隐藏浮动窗口。
5. 插件错误由宿主 `SafeCall` 捕获并写入统一错误日志，带插件 ID。
6. 插件注册晚于 `PLAYER_LOGIN` 时，宿主立即补调 `OnEnable`。

### 4.4 依赖声明

```toc
## Dependencies: WarbandMate
## OptionalDeps: Auctionator, TradeSkillMaster, Baganator
```

- 专业插件必须依赖宿主。
- 第三方插件只做 `OptionalDeps`，运行时要探测 API，不允许报错。
- 不把 LibStub/Ace3 作为硬依赖；需要库时优先内嵌小型库或可选加载。

---

## 5. 专业功能深化

### 5.1 钓鱼（`WarbandMate_Fishing` / FishingMate）

**已有能力**：抛竿/收杆、双击、增强音效、上鱼提示、Soft Targeting、自动装备鱼竿、鱼饵、自动拾取、会话统计、历史、区域、技能、鱼饵记录。

**迁移目标**：

- 复用宿主设置中心、错误日志、UI 组件、DataHub。
- 保留 `/fm` 与钓鱼按键，同时增加 `/wm fish`。
- 数据迁移：`WarbandMate_FishingDB`（未发布，可直接换名）。

**增强**：

- 账号级渔获账本：按角色/区域/鱼种统计。
- 鱼饵库存与优先级；低库存提醒。
- 拍卖行估价 provider（Auctionator/TSM 可选）。
- 钓鱼成就/图鉴进度。
- 会话导出、最佳时段/天气/区域。
- DataHub stream：`fishing.session`、`fishing.catches`。

**合规**：不自动施法、不自动收杆、不自动拾取（默认关闭且仅用户触发）。

### 5.2 烹饪（`WarbandMate_Cooking` / CookingMate）

**MVP**：

- 当前角色烹饪技能、已学/未学配方。
- 配方筛选：资料片、品质、难度、可用性、材料是否齐全。
- 配方详情：材料、技能提升、品质结果、来源。
- 材料清单：背包/银行/战团银行/材料银行数量（通过 Inventory）。
- 专注（Concentration）与知识点（Profession Knowledge）概览。
- 可制作数量（`C_TradeSkillUI.GetCraftableCount`）。
- “吃饱”提醒与食物 buff 追踪。
- 烹饪火/供应商地图标记（可选）。
- 账号专业矩阵：哪个角色有烹饪、技能、知识、专注。

**进阶**：

- 制作成本/利润（需要价格 provider）。
- 团本大餐规划、合计/食物分配。
- 配方来源地图与掉落/声望追踪。
- 技能升级路径规划。
- 制作订单扫描（只读）。
- 品质模拟与材料替代。

**关键 API（需在 12.1.7 客户端验证）**：

- `C_TradeSkillUI.GetAllRecipeIDs`
- `C_TradeSkillUI.GetRecipeInfo`
- `C_TradeSkillUI.GetRecipeSchematic`
- `C_TradeSkillUI.GetCraftableCount`
- `C_TradeSkillUI.GetConcentrationCurrencyID`
- `C_ProfessionSpecUI`（知识/专精）
- `C_Item.GetItemCount` / `GetItemCount`
- `C_CurrencyInfo`

**合规**：不自动制作、不自动购买、不自动下订单；所有操作由用户点击。

### 5.3 考古（`WarbandMate_Archaeology` / ArchaeologyMate）

**重要事实**：

- 考古是 Cata 引入的次要专业；自 BfA 后没有新内容，Retail 12.x 仍保留旧世界训练师/挖掘点/API，但不是当前版本成长线。
- 12.1.5 API 仍提供 `C_ResearchInfo.GetDigSitesForMap`，以及 `GetArchaeologyRaceInfo`、`GetArtifactInfoByRace`、`CanSolveArtifact` 等旧接口。
- 若目标是“当前 Retail 主流玩法”，考古插件优先级应低于烹饪/库存。
- 若目标是 Classic（Cata/MoP），考古是活跃专业，插件价值高。

**Retail 遗留版 MVP**：

- 当前考古技能、种族碎片、文物进度、钥石数量。
- 地图/小地图挖掘点。
- 已完成的文物/种族统计。
- Survey 后的方向/距离只读提示（不自动移动、不自动施法）。
- 账号考古进度汇总。

**Classic 分支**：

- 单独 TOC/Interface，复用同一核心逻辑。
- 挖掘点、Survey 辅助、文物求解、区域完成度。
- 需要独立的 API 兼容层和测试。

**关键 API**：

- `C_ResearchInfo.GetDigSitesForMap(uiMapID)`
- `GetArchaeologyRaceInfo`
- `GetArtifactInfoByRace`
- `GetActiveArtifactByRace`
- `CanSolveArtifact`
- 事件：`ARCHAEOLOGY_SURVEY_CAST`、`ARCHAEOLOGY_FIND_COMPLETE`、`ARTIFACT_DIGSITE_COMPLETE`

**合规**：只做信息展示；不自动 Survey、不自动寻路、不自动交互。

### 5.4 库存/材料（`WarbandMate_Inventory` / InventoryMate）

这是专业插件的“数据底座”，优先级高于烹饪：

- 账号级物品数量：背包、银行、战团银行、材料银行。
- 按角色/服务器/物品搜索。
- 材料清单与“谁有”。
- 库存变化事件与缓存。
- 为 Cooking/Tooltip/Gold 提供 `Items:Count`、`Items:Find`。
- 缓存上限与失效策略，避免 SavedVariables 膨胀。

### 5.5 Tooltip（`WarbandMate_Tooltip` / TipMate）

- 物品：配方是否已知、哪个角色会、材料数量、来源。
- 法术/配方：所属专业、所需等级、是否可学。
- 钓鱼/烹饪/考古相关物品：用途与库存。
- 使用 `TooltipDataProcessor`（Retail）而不是暴力 hook，降低污染风险。
- 所有附加行可单独关闭。

### 5.6 金币（`WarbandMate_Gold` / GoldMate）

- 战团总金币与分角色金币。
- 日/周/资料片收支账本（估算，标注来源）。
- 修理/拍卖/邮件/商人分类（可选）。
- 复用宿主 `characters` 数据；角色未登录时显示最近快照。
- 不读取他人数据，不做金币交易自动化。

---

## 6. 跨插件共享服务

### 6.1 DataHub

借鉴 EQOL 的 Streams：

```lua
local provider = {
    id = "inventory.reagents",
    version = 1,
    title = "Reagents",
    poll = 5,
    columns = { { key = "itemID", title = "Item" }, { key = "count", title = "Count" } },
    collect = function(ctx)
        -- ctx.acquireRow(...)
    end,
}

WarbandMateAPI.DataHub:RegisterStream(provider)
```

规则：

- `poll` 是建议间隔，宿主可合并/节流。
- `collect` 只读，不修改游戏状态。
- 数据快照带 `updatedAt` 与 `version`。
- 订阅者收到 `streamID`、`rows`、`updatedAt`。
- 事件驱动失效优先于轮询。

### 6.2 首批 provider

| Provider | 数据 | 失效事件 |
|---|---|---|
| `characters` | 角色列表、职业、专精、装等、金币 | 登录/角色更新 |
| `professions` | 各角色专业、技能、知识 | `SKILL_LINES_CHANGED` |
| `inventory.items` | 物品数量/位置 | `BAG_UPDATE_DELAYED`、银行事件 |
| `recipes.known` | 已学配方 | `TRADE_SKILL_UPDATE`、`SPELLS_CHANGED` |
| `cooldowns` | 专注、周常、专业冷却 | `CURRENCY_DISPLAY_UPDATE`、登录 |
| `gold.ledger` | 金币变化 | `PLAYER_MONEY` |

### 6.3 服务边界

- `Items`：数量、位置、缓存、失效。
- `Recipes`：配方元数据、已知状态、材料。
- `Professions`：技能、知识、专注、周常。
- `Prices`：可选 provider（Auctionator/TSM/自建扫描），无 provider 时返回 `nil`。
- `Characters`：角色上下文、当前角色、切换事件。

插件只依赖服务接口，不依赖其他插件的全局变量。

---

## 7. UX / 信息架构

### 7.1 标签页

宿主内置：

- 总览、角色、活动、缺口、命名、宏、配置、同步。

插件标签：

- 钓鱼、烹饪、考古、库存、金币、Tooltip 设置（或并入设置中心）。

标签数量控制在 12 个以内；超过后使用二级导航或“专业”分组。

### 7.2 总览仪表盘

借鉴 EQOL DataPanel：

- 账号总金币、平均装等、宝库可领。
- 今日专业冷却/专注。
- 钓鱼会话、烹饪周常、考古进度卡片。
- 卡片由插件注册，宿主只负责布局。

### 7.3 设置中心

- 左侧：通用、角色、专业、插件、高级。
- 插件注册设置页，宿主提供统一控件。
- 每个开关有 tooltip 说明与默认值。
- 支持搜索设置项（后期）。
- 提供“重置本插件设置”。

### 7.4 命令

```text
/wm                 打开/关闭
/wm fish            钓鱼
/wm cook            烹饪
/wm arch            考古
/wm inv             库存
/wm gold            金币
/wm tip             Tooltip
/wm plugins         列出插件与版本
/wm errors          错误日志
```

别名：`/fm`、`/cm`、`/am`、`/im`、`/gm` 由插件注册，不占用宿主命令。

### 7.5 按键

- 钓鱼按键归 `WarbandMate_Fishing`，通过其 `Bindings.xml` 注册。
- 宿主不接管专业输入。
- 每个插件最多一个主按键，避免冲突。

---

## 8. 工程化路线

### 8.1 当前问题

| 问题 | 影响 | 处理 |
|---|---|---|
| `WarbandMate` 与 `FishingMate` 各有一套 Core/ErrorLog/Options/UI | 重复代码、行为漂移 | 宿主提供服务，插件瘦身 |
| 规划文档在 addon 目录内 | 被打进发布包 | 移到 `docs/`，打包排除 |
| 没有仓库级测试/校验 | 回归靠手工 | 增加 `tests/` + `scripts/check` |
| 版本号在 TOC 与 Lua 重复 | 易不一致 | 脚本校验/单一来源 |
| 没有 `.luacheckrc`/格式化配置 | 风格漂移 | 加入 luacheck/stylua |
| 打包靠手工 zip | 易带错文件 | `scripts/package.sh` |
| 没有插件 API/DataHub | 每个插件重复造轮子 | 宿主提供 v1 API |
| 外部 harness 不在仓库 | 新人无法复现 | 移入 `tests/` |
| 缺少根 README | 项目入口不清 | 增加根 README |
| 没有可选依赖探测规范 | 第三方集成易报错 | 统一 `Services`/`OptionalDeps` |

### 8.2 目标仓库结构

```text
wow/
├── WarbandMate/                 # 宿主 addon
│   ├── WarbandMate.toc
│   ├── Core/                    # Init/Database/PluginRegistry/DataHub/Settings/Widgets
│   ├── Modules/                 # 角色、命名、宏、总览、缺口、活动、配置、同步
│   ├── Locales/
│   ├── media/
│   └── README.md
├── WarbandMate_Fishing/
├── WarbandMate_Cooking/
├── WarbandMate_Archaeology/
├── WarbandMate_Inventory/
├── WarbandMate_Tooltip/
├── WarbandMate_Gold/
├── docs/
│   ├── SUITE_PLAN.md
│   ├── ENGINEERING.md
│   ├── PLUGIN_API.md
│   ├── CHARACTER_PLAN.md
│   └── MACRO_PLAN.md
├── tests/
│   ├── stubs/
│   ├── cases/
│   └── run.lua
├── scripts/
│   ├── check.sh
│   ├── check_project.py
│   └── package.sh
├── dist/                        # 打包产物，不入库
├── .luacheckrc
├── stylua.toml
├── .pkgmeta
├── README.md
└── CHANGELOG.md
```

### 8.3 共享核心拆分

宿主提供：

- `Core/Init.lua`：命名空间、事件、命令、错误边界。
- `Core/Database.lua`：`WarbandMateDB`、schema、迁移。
- `Core/PluginRegistry.lua`：注册、生命周期、标签页、设置页、命令。
- `Core/DataHub.lua`：stream 注册、轮询、订阅、失效。
- `Core/Settings.lua`：统一设置窗口。
- `Core/Widgets.lua`：按钮、复选框、下拉、滚动列表。
- `Core/Services/`：Items、Recipes、Professions、Prices、Characters。

插件只保留：

- 业务逻辑、领域 UI、自己的 DB/设置、按键。
- 不复制宿主 Core/ErrorLog/Localization/Options。

### 8.4 测试

- Lua 5.1 语法检查（luaparse）。
- 无头 UI harness（fengari + WoW stub）。
- 单元测试：DB 迁移、插件注册、DataHub、配方筛选、库存计数。
- 本地化键 parity：enUS/zhCN 键集合一致。
- 版本校验：TOC ↔ Core.lua。
- 兼容性冒烟：API 缺失、旧存档、空角色、战斗中。

### 8.5 打包

- `scripts/package.sh` 生成 `dist/WarbandMate-<version>.zip`。
- 默认包含宿主 + 已发布插件；可参数化只打某个插件。
- 排除 `docs/`、`tests/`、`scripts/`、`.git`、`.DS_Store`。
- 每个 addon 保留自己的 README/CHANGELOG/图标。
- 发布前跑 `scripts/check.sh`。

### 8.6 版本与发布

- 宿主版本：`WarbandMate`；插件各自版本。
- 套件包版本取宿主版本。
- 每个插件 `## Dependencies: WarbandMate`，并声明最低 API 版本。
- 发布说明按插件分组，避免“套件更新但某个插件没变”造成困惑。
- 可选：CurseForge 单项目多文件夹（EQOL 模式）或每个插件独立项目；先采用单项目套件包。

### 8.7 性能与合规

- 登录时不扫全部配方/背包；按需加载。
- 事件节流：`BAG_UPDATE_DELAYED` 合并，`PLAYER_EQUIPMENT_CHANGED` 去抖。
- 物品缓存上限与淘汰；历史记录上限。
- 不在 `OnUpdate` 做重活。
- 不在战斗中修改受保护框架。
- 不自动施法/交互/购买/制作/考古。
- 不发送任何外部网络请求。

---

## 9. 路线图

### Phase 0：工程底座（部分完成）

- 根 README、`docs/`、`.gitignore`、`scripts/check`、`scripts/package`。
- 宿主插件 API v1（`RegisterPlugin`、标签页、生命周期）。
- 规划文档迁移出 addon 目录。
- 验收：`/wm` 正常，插件注册测试通过，打包排除文档。

### Phase 1：FishingMate 迁移（已完成）

- 新建 `WarbandMate_Fishing`，依赖宿主。
- 删除重复 Core/ErrorLog/Options/Localization。
- 命令 `/wm fish` + `/fm`，按键保留。
- 验收：钓鱼功能等价；禁用插件后宿主正常。

### Phase 2：Inventory / DataHub（已完成 MVP）

- 物品数量、位置、账号搜索、材料缓存。
- DataHub provider：`characters`、`inventory.items`。
- 验收：材料数量准确；缓存可失效；无 SavedVariables 膨胀。

### Phase 3：Cooking MVP（已完成 MVP）

- 配方浏览/筛选/详情、材料清单、可制作数量、专注/知识。
- 依赖 Inventory；`/wm cook`。
- 验收：配方数据正确；材料缺失/API 缺失不报错。

### Phase 4：Tooltip + Gold（已完成 MVP）

- Tooltip 配方/材料/角色信息。
- 金币账本与战团汇总。
- 验收：tooltip 可关闭；金币变化准确到角色。

### Phase 5：Archaeology（已完成 Retail 遗留版 MVP）

- 先做 Retail 遗留版地图/文物/进度。
- 若确认 Classic，再开 `WarbandMate_Archaeology_Classic` 分支。
- 验收：挖掘点/文物数据正确；不自动 Survey。

### Phase 6：可选功能模块

- Vendor、Teleport、Loot，按用户需求。
- 不进入首个套件版本。

---

## 10. 验收标准

- [ ] 只装宿主：功能与 1.0.0 等价。
- [ ] 装宿主 + 任一插件：插件标签/命令/设置可用。
- [ ] 禁用任一插件：宿主和其他插件无报错。
- [ ] 插件 API 版本不匹配：拒绝注册并给出错误日志。
- [ ] 旧存档/空数据/API 缺失：不产生 Lua 错误。
- [ ] 本地化键 enUS/zhCN 一致。
- [ ] 打包产物不含 docs/tests/scripts。
- [ ] 钓鱼/烹饪/考古均不自动执行游戏操作。

---

## 11. 待决策

1. **考古目标**：Retail 遗留补全，还是同时做 Classic？建议先 Retail 轻量，Classic 单独立项。
2. **套件发布方式**：单项目多文件夹（EQOL 模式）还是每插件独立项目？建议先套件包。
3. **是否保留 `FishingMate` 品牌**：建议保留显示名，技术 ID 用 `WarbandMate_Fishing`。
4. **Inventory 是否作为插件**：建议是；它是 Cooking/Tooltip 的数据底座。
5. **Tier B 范围**：已完成 Vendor/Teleport/Loot；窗口移动并入 UIMate，不再单独维护。
```
