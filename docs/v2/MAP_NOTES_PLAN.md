# 地图笔记（Map Notes）与地图联动规划

> 状态：已按 P0–P2 实现（2026-12-21）。数据授权范围为**仅数据、不含图标**：
> 只转换已授权的 `HandyNotes_MapNotes` 3.8.1 Retail 静态节点数据；所有显示图标使用
> 客户端内置纹理 / 原生图标，不复制 MapNotes 的 BLP 图标。遵循 `docs/v2/CONTRACT.md`、
> `ARCHITECTURE.md`、`TERMINOLOGY.md`、`UI_STANDARD.md` 与 `WOW_API_NOTES.md`。

## 1. 目标与范围

目标：在 WarbandMate 内提供统一的**世界地图标记、标记搜索、小地图同步、一键去迷雾**
能力，并与现有地下城、路径点、传送、专业等模块联动，而不是把 MapNotes 整个插件和
它的 Options/MapGuessr/FogOfWar 代码照搬进来。

范围：

- P0 核心：宿主原生地图 Pin 框架、副本/团队副本/地下堡入口（含次要入口/通道/出口）、
  时间线安全策略、标记搜索、点击跳转副本详情、分类开关、Dungeon 迁移与去重。
- P1：服务设施、交通与传送、副本内部出口/通道、路径点服务联动、锁定状态配色与提示、
  副本/专业页面互通入口。
- P2：**仅包含**专业训练师、职业大厅、小地图同步、世界地图一键去迷雾。
  P2 不再包含其他扩展功能（不实现搜索增强/最近搜索/地图 Pin 脉冲、共存检测提示、
  额外样式与性能专项、额外地下堡/宠物对战/LFR 扩展功能等）。
- 非目标：MapGuessr、战争迷雾绘制编辑器、出租车动态状态、NPC 缓存/动态刷新、复杂
  时间线全自动判断、MapNotes Options 全量复刻。

授权约定：

- 在 `NOTICE.md` / `README` 中记录 MapNotes 作者署名、源版本（3.8.1）、授权范围与
  数据转换说明。
- 授权范围为**仅数据，不含图标**：只引入转换后的静态节点数据；不复制 MapNotes 的
  BLP 图标、Lua 代码、Options、AceDB/AceLocale 依赖、搜索 UI、MapGuessr、FogOfWar
  模块代码。节点图标改用客户端内置纹理（`Interface\MINIMAP\Dungeon/Raid`、
  官方专业/物品图标等）。
- 生成数据文件带版本头与统计注释，可用 `tools/import_mapnotes.lua` 重建。

## 2. 官方定义与分类

### 2.1 WoW 地图类型（`Enum.UIMapType`）

| 值 | 英文 | 规划中的行为 |
|---|---|---|
| 0 | Cosmic | 星空/宇宙地图；只显示该地图数据层中标记的节点（如世界地图入口/传送） |
| 1 | World | 世界地图（Azeroth，947）；显示 MapNotes 世界地图层节点并聚合 |
| 2 | Continent | 大陆地图；显示该大陆地图层节点，按距离聚合 |
| 3 | Zone | 区域地图；显示精确坐标节点，按类别/距离聚合 |
| 4 | Dungeon | 副本内部地图；显示 `Exit`/`Passage`/`Portal` 等内部节点 |
| 5 | Micro | 微缩/城市地图（如主城）；显示精确节点与服务/专业等分类 |
| 6 | Orphan | 孤立地图；只显示明确归属节点 |

地图层级由 `C_Map.GetMapInfo(mapID).mapType` 与 `showInZone/showOnContinent/showOnMinimap`
标志决定。MapNotes 数据本身已按地图层保存重复表示（zone/continent/world/minimap），
运行时按当前地图精确取用并按需聚合并用 `Dungeon:GetEntranceMarkersForMap` 的跨地图
投影结果去重；不会把区域坐标直接画到大陆地图。

### 2.2 副本与官方术语

- 副本类型：**地下城 / Dungeon**、**团队副本 / Raid**、**地下堡 / Delve**。
- 难度：**随机 / 普通 / 英雄 / 史诗**；地下城不显示随机难度；团队副本包含随机难度
  （LFR）。
- 相关统计：**物品等级**（不使用“装等”）、**史诗钥石**（不使用“M+”）、
  **拍卖行**（不使用“AH”）、**团队副本**（不使用“团本”）。
- 副本入口与内部路线由 `WarbandMate_Dungeon` 负责，MapNotes 只补充标记与搜索。

### 2.3 专业官方页名

专业名称与图标统一使用宿主 `UI.Data` / `Professions` 服务的官方术语：

锻造、工程学、炼金术、附魔、草药学、采矿、制皮、裁缝、珠宝加工、铭文、剥皮、
钓鱼、烹饪、考古学。

MapNotes 的 `Blacksmith`、`Engineer`、`Alchemy`、`Herbalism`、`Mining` 等类型在
转换管线中映射到上述官方专业 ID / 名称；禁止使用“工程/炼金/考古”等缩写页名。

### 2.4 其他分类

- NPC/服务名称优先使用客户端 API 或 MapNotes `zhCN/enUS` 本地化文本，不自行翻译
  未确认的官方中文名（如 `Stablemaster` 使用客户端的兽栏管理员名称）。
- 页面归属遵循现有底部分类：**角色 · 界面 · 冒险 · 专业 · 设置**。
- 新模块最终放在 `adventure` → `group = "travel"`（**地图与传送 / Maps & Travel**），与
  `teleport`、`waypoint` 共用分组页和合并设置页（与早期草案的 `interface/maps` 不同，按最终 8 分类信息架构落地）。
- 模块 id：`mapnotes`；标题：**地图笔记 / Map Notes**；拥有自己的视图子页和自动
  `设置` 子页，不自定义页面壳。

## 3. 总体架构

### 3.1 宿主公共地图 Pin 框架（`mapPins` 服务 v1）

新增宿主 UI 层（`addons/WarbandMate/UI/` + 可选 XML 虚拟模板），提供：

- 基于 `MapCanvasDataProviderMixin` 的单一 `WorldMapFrame` 数据提供器。
- 基于 `MapCanvasPinMixin` 的原生地图 Pin 模板（XML 虚拟模板，不写 Blizzard 帧
  自定义字段，状态用弱表/闭包保存）。
- 服务 API：`WarbandMateAPI:GetService("mapPins")`
  - `RegisterSource(id, spec)` / `UnregisterSource(id)` / `RefreshSource(id)`
  - `GetSources()` / `IsAvailable()`
  - `OpenMap(mapID, x, y, highlightKey)`（调用 `C_Map.OpenWorldMap`，必要时回退）
- 统一能力：
  - 区域/大陆/世界/微缩/副本地图坐标解析与投影
  - 相邻点聚合（多节点 Pin，tooltip 列出全部）
  - 图标、缩放、透明度、层级（`PIN_FRAME_LEVEL_AREA_POI` 等）
  - hover tooltip、左键/右键动作分发
  - 地图切换/显示事件、Pin 池复用、刷新节流
  - 原生 Pin 不可用时保留覆盖层回退路径（测试/旧客户端）
- 现有 `worldMapOverlay` 路线线条动画保留为画布线覆盖层，放在原生 Pin 下层；点击
  副本入口仍打开 `dungeon.route`。

### 3.2 新同伴插件 `WarbandMate_MapNotes`

结构：

```text
addons/WarbandMate_MapNotes/
├── WarbandMate_MapNotes.toc       Dependencies: WarbandMate
├── Localization.lua               中/英文本与分类标签
├── Data.lua                       授权转换后的静态数据（紧凑格式）
├── Catalog.lua                    地图索引、分类过滤、搜索、时间线安全
├── Pins.lua                       向 mapPins 注册各分类数据源与交互
├── Minimap.lua                    小地图同步 Pin 层
├── Views.lua                      地图笔记搜索/浏览页
├── Manifest.lua                   module/feature/controls/commands/service
└── （无第三方图标文件：全部使用客户端内置纹理）
```

- `savedVariable = "WarbandMate_MapNotesDB"`。
- `requires`：`{ id = "mapPins", min = 1, optional = true }`、
  `{ id = "waypoint", min = 1, optional = true }`；缺少服务时优雅降级（只显示搜索
  列表或直接使用 `C_Map.OpenWorldMap`/原生路径点）。实际行为见 `Pins.lua` 与 `Minimap.lua`。
- 模块注册 `mapnotes` 服务 v1：`GetNotesForMap`、`Search`、`GetCategories`、
  `OpenMarker`，供 Dungeon/搜索/其他模块消费。
- 不修改其他插件或 Blizzard 帧的自定义字段；所有 hook 使用 `hooksecurefunc`/
  `HookScript` 与弱键表。

### 3.3 与现有模块/设置的关系

| 现有模块/功能 | 规划 |
|---|---|
| `worldmap`（`worldmap.coords`、`worldmap.noFade`） | 保留现有坐标与去淡入功能；新增 `worldmap.clearFog` 一键去迷雾 feature（见 §7.4），世界地图设置仍集中在“世界地图”模块 |
| `minimap`（`minimap.zoom`、`minimap.hideChrome`） | 保留；MapNotes 增加 `mapnotes.minimap`（小地图 Pin 同步），互不覆盖，隐藏 Chrome 不影响 Pin 层位置 |
| `dungeon`（`dungeon.worldMap`、`dungeon.route`、`dungeon.loot`、`dungeon.progress`） | `dungeon.worldMap` 迁移为原生 Pin 数据源 `dungeon.entrances`；入口点击打开 `dungeon.route`；Tooltip 显示 CD/收集状态；路线覆盖层保留；官方多点入口补全 |
| `waypoint`（原生路径点/光柱/HUD） | 新增 `waypoint` 服务 v1（`SetWaypoint` 等）；MapNotes Pin 右键/搜索详情/小地图右键“设为路径点”调用该服务，复用 `showInGameNavigation` CVar 与原生用户路径点 |
| `teleport`（传送地点） | MapNotes `transport` 类别显示传送门/船/飞艇/通路等标记；不复制传送模块记录；详情可打开世界地图或设为路径点 |
| 专业模块（`professions` 服务、各专业页） | MapNotes `professions` 类别只显示专业训练师（排除采集点与专业订单工作台）；使用官方专业名/图标；详情可跳转到对应专业页 id（如 `blacksmithing`） |
| `collection`（战团收藏） | 不把收藏数据重复存进 MapNotes；副本入口沿用 Dungeon 的锁定状态显示 |
| `worldMapOverlay` 路线 | 保留画布路线线段与移动光点，位于原生 Pin 下层；不改变 `dungeon.route` 动画与 `大地图` 按钮 |

## 4. MapNotes 数据导入与分类

### 4.1 数据来源

已安装 `HandyNotes_MapNotes 3.8.1` Retail：

- 21 个 Retail 节点 Lua 文件，约 2.49MB，约 5,641 条 `nodes[...]` 匹配。
- 180 种节点类型；169 个 BLP 图标（**不复制**，全部改用客户端内置纹理）。
- 数据含 zone/continent/Azeroth/minimap 多套重复表示、阵营变体、相位/时间线备注。

转换脚本：`tools/import_mapnotes.lua`（已实现并用于生成 `Data.lua`）：

1. 在沙箱中加载授权版本的 `Nodes/Retail/*.lua`（zone/continent/Azeroth/world/dungeon/
   capitals/general/conduit 与 minimap 文件）与 `Locales/*.lua`，分别以 Alliance/Horde
   两阵营运行节点函数，捕获节点表。
2. 保留 `type`、`id/id[]`、`mnID/mnID2..`、`showInZone/showOnContinent/showOnMinimap`、
   阵营差异等字段；`name`/`dnID`/`TransportName` 仅用于时间线/相位关键词检测。
3. 归一化坐标：数字坐标 → `x = floor(coord/10000)/10000`、`y = (coord%10000)/10000`；
   合并 minimap 文件里的 `MM*` 对应节点为 `mm=1` 标志，仅 minimap 节点保留 `mmOnly`。
4. 跳过无用的扩张地图 Logo 与道路箭头 `Path*`/`RedPath*` 节点；合并同坐标/同分类/
   同类型节点并标注阵营变体 `f="A"/"H"`。
5. 剔除 Options/搜索依赖、MapGuessr、FogOfWar、UI 代码、图标引用与无用字段。
6. 生成紧凑 Lua 数据表：按 mapID 索引，节点数组记录坐标、类型、分类、子类型、
   时间线状态、图层标志、阵营、`instanceIDs`、`mn` 链接地图、`prof`/`cls`；
   文件头记录源版本、生成时间、节点数、分类与时间线统计。
7. 不复制任何 BLP 图标；当前输出约 4,556 个节点 / 661 张地图 / 438KB，加载后按需
   构建每地图索引与搜索索引。

### 4.2 分类映射（官方定义对齐）

| 规划分类 | 官方/项目术语 | MapNotes 类型（示例） |
|---|---|---|
| `instances` | 地下城、团队副本、地下堡 | `Dungeon`、`Raid`、`LFR`、`Delves`、`BountyDelves`、`PassageDungeon*`、`PassageRaid*`、`PassageDungeonRaidMulti`、`Exit`；宠物地下城放其他/可选 |
| `services` | 服务设施（旅店、邮箱、银行、拍卖行、修理、商人、军需官等） | `Innkeeper*`、`Mailbox*`、`Bank*`、`Auctioneer`、`Repair*`、`Stablemaster*`、`PvEVendor*`、`PvPVendor*`、`RenownQuartermaster*`、`Barber`、`Transmogger` 等 |
| `professions` | 专业训练师（仅训练师；使用官方 14 个专业名；不导入采集点和专业订单工作台） | `Blacksmith`、`Engineer`、`Alchemy`、`Enchanting`、`Herbalism`、`Mining`、`Leatherworking`、`Tailoring`、`Jewelcrafting`、`Inscription`、`Skinning`、`Fishing`、`Cooking`、`Archaeology` 等；`dnID`/名称区分训练师、供应商、采集点 |
| `classHalls` | 职业大厅 | `RetailClassHallZone.lua`、`RetailClassHallMiniMap.lua` 中的职业大厅节点；按职业映射 |
| `transport` | 传送门、船、飞艇、飞艇、地精/火箭钻机、通路、交通等 | `Portal`、`APortal`、`HPortal`、`Ship`、`Zeppelin`、`Carriage`、`OgreWaygate`、`WayGate*`、`MoleMachine`、`RocketDrill`、`Tport2`、`Mirror`、`DarkMoon`、`Travel*`、`HIcon/AIcon/HAIcon` 等；道路箭头 `Path*`/`RedPath*` 不导入 |
| `other` | 其他静态兴趣点 | 宠物对战地下城、事件/特殊地点、未归入以上类别的静态节点；默认关闭 |

分类规则说明：

- 方向/路径类（`Path*`、`Passage*`）按语义区分“交通路径”与“副本地图通道”；副本地图
  `mapType == 4` 内的通道/出口归 `instances` 的副本内部子类。
- 多副本数组节点保留为 cluster，不拆成多个重复图标；tooltip 列出全部名称/类型。
- 专业节点只映射显式训练师类型（含 `ProfessionsMixed` 多个训练师）；`ProfessionOrders`
  等工作台/非训练师节点不导入，避免错误标注为训练师。
- 所有标签、图标、分类中文名必须有本地化条目；英文/中文均完整。

### 4.3 时间线/相位安全策略（核心要求）

目标：**宁可少显示或标注，也不显示错误时间线标记**。

转换阶段为每个节点标记 `timeState`：

- `stable`：当前正式服务器静态存在的节点，默认显示。
- `conditional`：带时间线/相位/每周切换/事件备注（`dnID` 含时间线、Zidormi、
  每周、其他时间线、旧版本等）或同位置存在冲突时间线坐标的节点。
- `legacy`：旧版本/已移除/无当前地图归属的节点，默认丢弃或仅搜索提示。

运行策略：

1. 只显示当前地图 `mapID` 及其祖先投影中合法的节点；不把旧地图 ID 强行映射。
2. `conditional` 节点默认**不显示为确定标记**；可在搜索/详情中标注“时间线/相位
   可能不同”并默认不激活地图 Pin，或由“显示时间线/相位标记”开关显式开启
   （开启后 tooltip 必须显示时间线警告）。
3. 能用官方 API 简单确认的条件才自动判断；不建立不可靠的全局相位推断。无法确认
   时按 `conditional` 处理，绝不静默显示错误位置。
4. 提供调试/回归测试：旧世界常见相位区域（如祖达萨/希利苏斯/提瑞斯法/黑海岸/
   奥丹姆等）不得出现错误入口；`legacy` 节点不进入地图渲染索引。

## 5. 地图笔记视图与交互

### 5.1 视图 `mapnotes.search`（地图笔记）

- 948px 标准布局（不自定义页面壳，不使用 `UI:AddPageHeader`）。
- 顶部：搜索框（名称/地图/类别/坐标）、分类筛选下拉、地图筛选下拉、时间线筛选
  （默认排除 conditional/legacy 或明确“包含时间线标记”）、结果计数。
- 左侧列表（`UI:CreateList` 虚拟列表）：图标、名称、类别、地图名、坐标。
- 右侧详情面板（标准 448/456 或 468/456 双栏）：
  - 图标、名称、类别（官方术语）、所属地图/区域、坐标
  - 时间线/相位状态与说明（如有）
  - 来源/备注（MapNotes 转换后的 note）
  - 操作：`打开地图`（`mapPins.OpenMap`）、`设为路径点`（`waypoint` 服务；
    无服务时原生 `C_Map.SetUserWaypoint`）、副本类 `打开副本`（Dungeon）、
    专业类 `打开<专业名>`（如 `打开工程学`、`打开钓鱼`）、可复制坐标（`UI:ShowCopyDialog`）
- 空状态：无匹配、无数据、类别全部关闭时显示对应本地化提示。
- 搜索性能：懒构建按名称/类别/地图索引；中英文 lower-case 缓存；不引入 MapNotes
  677KB 全量搜索名称表；结果限制与现有列表策略一致。

### 5.2 地图 Pin 交互

- 左键：
  - 副本/团队副本/地下堡入口：选中并打开 `dungeon.route` 实例详情；
  - 其他类别：打开 MapNotes 搜索视图并定位到该标记详情；
  - 多节点 cluster：打开详情列表，由详情面板选择具体条目。
- 右键 / 搜索详情“设为路径点”：调用 `waypoint` 服务设置原生路径点与导航标记；
  战斗中按现有路径点规范延迟/提示。
- 悬停 tooltip：
  - 单节点：名称、类别（地下城/团队副本/地下堡/专业/训练师/服务/传送门/
    职业大厅等）、地图与坐标、时间线提示；
  - 多节点：标题 `<N> 个标记` + 逐行名称/类别；
  - 副本入口额外显示当前角色 CD/锁定状态（已锁定/可刷）与收集/掉落入口提示；
  - footer 提示左键/右键操作。
- 图标：副本/团本优先使用客户端内置 `Interface\MINIMAP\Dungeon/Raid`；
  其他类别使用转换后的 MapNotes 对应图标；按类别/缩放/透明度设置。

### 5.3 小地图同步（`mapnotes.minimap`）

- 独立 feature，默认关闭（避免小地图拥挤；用户可一键开启），选项：
  - `scale`（缩放）、`alpha`（透明度）
  - `maxPins`（同屏最多数量，防止旧世界密集区域卡顿）
  - 类别过滤继承 MapNotes 地图类别开关
- 只显示当前角色所在区域/微缩地图（`C_Map.GetBestMapForUnit("player")`）的匹配节点；
  使用 `C_Map.GetPlayerMapPosition`、`C_Minimap.GetViewRadius`、`rotateMinimap`/
  `GetPlayerFacing` 计算屏幕位置（复用 Waypoint 已有的安全坐标换算逻辑，独立成
  共享函数）。
- 在自己的透明层上复用按钮池；`OnUpdate` 做节流或事件驱动（`ZONE_CHANGED_NEW_AREA`、
  `PLAYER_ENTERING_WORLD`、`CVAR_UPDATE`、`PLAYER_LOGIN`、`UNIT_POSITION` 等），
  不修改 Blizzard Minimap 帧字段；关闭/切换区域时清理 Pin。
- 悬停 tooltip 与地图 Pin 一致；左键/右键动作与地图 Pin 一致；与
  `minimap.hideChrome` 互不干扰。

### 5.4 一键去迷雾（`worldmap.clearFog`）

- 归属 `worldmap` 模块（与 `worldmap.coords`、`worldmap.noFade` 同属世界地图设置），
  feature 名称“一键去迷雾 / Clear world map fog”，默认关闭。
- 一键入口：
  - `世界地图` 设置页开关（单次点击生效）
  - MapNotes 视图顶部操作按钮“一键去迷雾 / 恢复地图迷雾”，切换同一 feature 状态
  - `/wbm mapnotes fog` 命令（可选，便于快速切换）
- 行为：仅客户端视觉隐藏世界地图 `MapExplorationPinTemplate` 的未探索迷雾遮罩，
  不改变真实探索状态、成就或服务器数据；tooltip/说明中明确提示。
- 技术：`hooksecurefunc` 挂钩 `MapExplorationPinTemplate` 的
  `RefreshOverlays`，在弱键表中记录/隐藏活跃 overlays；关闭时调用
  `pin:RefreshOverlays(true)` 恢复；处理地图延迟加载、显示/隐藏、`/reload` 恢复；
  不写 Blizzard 帧字段，不直接覆盖脚本；具体 API 在实现前查官方生成文档并记入
  `WOW_API_NOTES.md`。

## 6. P0–P2 实施阶段

### P0 核心（先落地）

1. 宿主 `mapPins` 原生 Pin 框架 + XML 模板 + 测试桩。
2. `WarbandMate_MapNotes` 数据转换管线：先导入 `instances`、`services`、
   `professions`、`classHalls`、`transport`、`other` 静态数据，带分类/去重/时间线
   元数据与图标映射。
3. `dungeon.worldMap` 迁移到 `mapPins` 原生 Pin；扩展官方多点入口；入口 tooltip
   显示 CD/收集状态；点击进入 `dungeon.route`。
4. MapNotes `instances` 类别与 Dungeon 入口去重（Dungeon 优先）；MapNotes 补充
   次要入口/通道/出口/地下堡。
5. 搜索视图 `mapnotes.search`：名称/类别/地图/坐标搜索、详情、打开地图、打开副本、
   设为路径点、复制坐标等；
6. 时间线安全：`stable/conditional/legacy` 过滤策略与测试。
7. `mapnotes` 模块分类开关（`instances`、`services`、`professions`、`classHalls`、
   `transport`、`other`）。

**验收**：旧世界区域/大陆地图显示正确入口与图标；搜索到副本并定位地图；点击入口
打开副本详情；时间线错误节点不显示；Dungeon 原有 `dungeon.worldMap` 设置仍有效；
无重复 Pin。

### P1 常用与联动

1. 服务设施、交通/传送门、副本出口/通道的完整分类与设置。
2. `waypoint` 服务 v1：MapNotes 地图 Pin 右键、搜索详情按钮、小地图右键“设为路径点”，
   复用路径点光柱/HUD/原生用户路径点与 CVar；战斗/不可设点地图安全提示。
3. 锁定/收集状态提示：副本节点换行显示锁定/可进入状态与收藏进度，已锁定入口 Pin 变灰。
4. MapNotes 与 Dungeon / 专业模块互通入口（副本详情、专业页面）。

**验收**：旧世界刷幻化常用路线可在世界地图和搜索中完成：找副本入口→看 CD 状态→
打开掉落/路线→设路径点；服务/交通/专业/职业大厅分类可独立开关；小地图与大地图
标记状态同步；去迷雾一键切换并可恢复。

### P2 范围（仅以下四项）

1. 专业训练师：官方 14 专业映射、分类开关、搜索与详情、专业页跳转（不包含采集点/专业订单）。
2. 职业大厅：分类开关、当前角色职业/全部职业筛选。
3. 小地图同步 `mapnotes.minimap`：当前地图/区域标记、缩放/透明度/同屏上限、
   tooltip/点击/右键路径点。
4. 一键去迷雾 `worldmap.clearFog`：仅视觉隐藏 `MapExplorationPinTemplate` 未探索遮罩，
   可恢复，不改变真实探索状态/成就/服务器数据；MapNotes 视图顶部按钮与 `/wbm mapnotes fog`。

**明确不做（已从 P2 移除）**：搜索增强/最近搜索、Pin 高亮脉冲、共存检测与重复提示、
样式/性能专项、额外地下堡/宠物对战/LFR 扩展分类功能。

## 7. 关键实现细节与规范

### 7.1 数据分类与地图索引

- 数据按 `mapID` 建表；每个节点：
  ```lua
  {
    key, mapID, x, y,
    categoryGroup = "instances" | "services" | ...,
    subType = "dungeon" | "raid" | "delve" | "portal" | "trainer" | ...,
    name, localizedName, note,
    instanceIDs = { ... }, npcID, classID, professionKey,
    iconKey, timeState = "stable" | "conditional" | "legacy", timeNote,
    layers = { zone = true, continent = true, minimap = false },
    faction = "A" | "H" | nil,
  }
  ```
- 运行时 `Catalog:GetMapNotes(mapID, filters)` 做精确节点 + 祖先投影 + 聚合；结果缓存
  以 `mapID + filterVersion` 为键，设置变动递增版本。

### 7.2 事件与生命周期

- feature `activate` 中注册事件/hook，`deactivate` 清理；所有外部 API `pcall`/类型检查。
- 地图显示：`ADDON_LOADED`（Blizzard_WorldMap/Blizzard_MapCanvas）、`PLAYER_LOGIN`、
  `WorldMapFrame:HookScript("OnShow"/"OnHide")`、地图变化/尺寸变化触发 provider 刷新。
- 小地图：`ZONE_CHANGED_NEW_AREA`、`PLAYER_ENTERING_WORLD`、`CVAR_UPDATE`（仅
  minimap 相关）、玩家位置更新节流；不长期运行高开销 `OnUpdate`。
- 时间线/相位：不引入后台轮询；只依赖客户端地图 ID/简单可验证状态；条件节点默认
  安全过滤。
- 战斗：原生 Pin 点击、路径点设置、页面打开遵循现有战斗锁定/defer 规范；禁用
  `SetPassThroughButtons` 等已知兼容 hack 必须 `pcall` 包裹。
- 严禁向 Blizzard 帧写自定义字段；使用弱键表保存 pin 状态；`hooksecurefunc` 而不是
  覆盖 Blizzard 脚本。

### 7.3 设置与存储

`mapnotes` 模块建议：

- `features`（独立开关，默认值标注）：
  - `mapnotes.instances` 副本与入口（默认开；含地下城/团队副本/通道/出口子选项）
  - `mapnotes.services` 服务设施（默认开）
  - `mapnotes.professions` 专业训练师（默认开；仅训练师，不含采集点/专业订单）
  - `mapnotes.classHalls` 职业大厅（默认开；`classFilter = current|all`）
  - `mapnotes.transport` 交通与传送（默认开）
  - `mapnotes.other` 其他标记（默认关）
  - `mapnotes.minimap` 小地图同步（默认关；options: scale/alpha/maxPins）
  - `mapnotes.showConditional` 显示时间线/相位标记（默认关；开启后 tooltip 警告）
- `worldmap` 模块新增：
  - `worldmap.clearFog` 一键去迷雾（默认关）
- `mapnotes.search` 视图与 `设置` 子页自动渲染；不把设置塞进视图正文。
- 设置变更通过 `applyOption`/`RefreshSource` 立即刷新地图与搜索，不要求 `/reload`。

### 7.4 与既有地图设置项的组合

- 分组页面“界面 → 地图与出行”继续统一展示 `minimap`、`worldmap`、`teleport`、
  `waypoint`、`mapnotes`（按模块 order 排序），不新增独立顶层分类。
- 世界地图坐标（`worldmap.coords`）、去淡入（`worldmap.noFade`）、去迷雾
  （`worldmap.clearFog`）与 MapNotes Pin 可同时启用；坐标文字在画布左下，Pin 层级
  不遮挡坐标。
- 小地图缩放/隐藏装饰与 MapNotes 小地图 Pin 互不覆盖；`minimap.hideChrome` 只影响
  装饰，不移除 MapNotes Pin。
- 路径点导航（原生用户路径点 + 光柱 + HUD）优先通过 `waypoint` 服务，保持
  `waypoint.nativePin` 各选项（光柱/距离/颜色/缩放/透明度/隐藏原生箭头）有效。
- 副本路线覆盖层与原生入口 Pin 共存：路线线段在 Pin 下，Pin 点击不遮挡地图拖拽
  之外的区域；副本入口点击打开 `dungeon.route`。

## 8. 测试与文档要求

- 数据导入脚本单元测试/校验：节点计数、类别覆盖、去重、版本头、时间线/专业范围
  统计、无未授权代码/图标资源。
- Lua 测试（`tests/v2/run.lua` + `tests/v2/stub.lua`）：
  - `mapPins` provider/native pin 生命周期、地图切换、投影、聚合、点击/右键。
  - MapNotes 分类过滤、时间线安全过滤、搜索/详情、打开地图/路径点、设置开关。
  - 小地图 Pin 坐标/旋转/CVar/区域切换/上限。
  - `worldmap.clearFog` hook/恢复、不改变探索数据、无 taint/日志错误。
  - Dungeon 多入口、CD/收集状态、与 MapNotes 去重、原有 `dungeon.worldMap` 开关。
  - `waypoint` 服务、战斗/不可设点地图安全路径。
- 所有新增 API/机制记录 `WOW_API_NOTES.md`（建议新增 `WOW-083`+）：
  - 原生 `MapCanvasDataProviderMixin`/`MapCanvasPinMixin` 模板与 combat 兼容
  - 小地图 Pin 坐标/旋转/`C_Minimap.GetViewRadius`
  - `MapExplorationPinTemplate`/`RefreshOverlays` 去迷雾钩子（`WorldMapFrame` 及 `BattlefieldMapFrame`/`AreaMapFrame` 候选框架）
  - MapNotes 数据授权/版本/时间线元数据规则
- 运行日志检查、`CHANGELOG.md`、`TERMINOLOGY.md` 增补 `mapnotes` 页面与分类；
  `NOTICE.md` 记录授权署名。

## 9. 风险与待确认

1. **授权范围文档化**：已确认授权范围为**仅数据、不含图标**；已在 `NOTICE.md` 记录
   作者署名、源版本 3.8.1、数据格式转换/修改/再分发与不复制图标的范围。
2. **MapNotes 类型到官方分类的映射**：部分节点名称/类型存在历史差异（尤其是专业
   训练师 vs 供应商/采集点、阵营变体、`Passage*` 多义）；转换脚本需可审计映射表，
   不猜测未确认内容。
3. **时间线/相位**：完整自动判断不现实；采用保守 `conditional/legacy` 过滤与提示，
   确保不显示错误标记；用户可显式开启带警告的条件标记。
4. **内存与地图性能**：转换后约 4,556 个节点 / 438KB，无第三方图标；按需构建地图/
   搜索索引；实机可用 `perf:memory`/`perf:list` 日志复核。
5. **原生 Pin API 兼容**：模板 XML、地图加载顺序、战斗中 `SetPassThroughButtons`
   兼容、与 HandyNotes/MapNotes 自带 Pin 共存需实测。
6. **MapNotes 图标/本地化体积**：不复制任何图标；名字/类型文本由节点类型、客户端
   地图/副本名称与本地化表生成，不带入 677KB 搜索 locale 表。
