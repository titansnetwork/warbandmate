# WoW API / 游戏机制查阅与踩坑登记

本文件解决两个问题：

1. **新功能动手前先查权威来源并规划**：在写新 API、事件、CVar、安全按钮、Hook、受保护 UI 或战斗相关逻辑前，先按下面的来源顺序核实，再落代码。
2. **发现一个记录一个**：开发/调试中每次确认到新的 WoW 机制或 API 坑，都必须在“机制/API 登记表”新增一条 `WOW-xxx`，写清现象、根因、固定防护方式和回归测试位置，避免以后重复踩坑。

## 1. 权威来源与查阅顺序

> 结论：Blizzard **没有**单独面向插件 Lua UI API 的统一公开网页目录；官方随客户端提供的是自动生成的 API 文档与 Blizzard UI 源码，社区镜像让它们可以在线检索。Battle.net Developer Portal（`developers.battle.net` / `community.developer.battle.net`）是战网 Web/游戏数据 API，**不是**插件 UI API，不能拿来查 `C_*` / FrameXML。

按可信度从高到低查阅：

1. **客户端实际运行版本的生成文档（最权威）**
   - 游戏内命令：`/api search <名称>`、`/api s <名称>`、`/api system list`。
   - 客户端文件：`Interface/AddOns/Blizzard_APIDocumentationGenerated/`。
   - 在线镜像：<https://github.com/Gethe/wow-ui-source/tree/live/Interface/AddOns/Blizzard_APIDocumentationGenerated>
     （分支与客户端对应：Retail live = `live`，PTR = `ptr`/`ptr2`，Beta = `beta`，Classic = `classic`）。
   - 用来确认：函数/事件/枚举/结构是否存在、参数和返回值、是否可返回 secret 值、所在版本。
2. **Blizzard 自身 UI 源码 / FrameXML（确认官方用法）**
   - 客户端导出的 FrameXML 与 `Blizzard_*` 插件源码；在线浏览
     <https://github.com/Gethe/wow-ui-source/tree/live/Interface> 和
     <https://townlong-yak.com/framexml/live/>。
   - 用来确认：官方如何处理保护帧、战斗锁定、Hook 顺序、CVar、UI 生命周期与回退。
   - 生成文档与源码不一致时，以当前目标客户端的生成文档/源码为准。
3. **Warcraft Wiki（社区维护，查背景和迁移说明）**
   - API 总表：<https://warcraft.wiki.gg/wiki/World_of_Warcraft_API>
   - Widget API：<https://warcraft.wiki.gg/wiki/Widget_API>
   - 事件：<https://warcraft.wiki.gg/wiki/Events>
   - CVar：<https://warcraft.wiki.gg/wiki/CVars>
   - 版本 API 改动：`https://warcraft.wiki.gg/wiki/Patch_<版本>/API_changes`
   - 用来查：保护/污染限制、历史变更、注意事项、示例；若与生成文档冲突，**生成文档/源码优先**（Wiki 可能滞后）。
4. **Blizzard 官方补丁说明 / 官方公告**
   - 用来查接口版本（TOC `## Interface`）、新版本 API 变更与已知问题；本仓库当前目标为 `120107`。
5. **客户端实测验证**
   - `/console scriptErrors 1`、`/etrace`、`/dump <expr>`、`/fstack`、`/reload`，配合
     `tools\Get-WarbandMateLog.ps1` 查看 `blocked`/`forbidden`/错误日志。
   - 部署后必须 `/reload` 让 SavedVariables 落盘，再检查日志。

## 2. 新功能动手前检查（Pre-flight）

在实现前先用几行写清楚（可放任务说明或 `CHANGELOG.md` 对应更新里）：

- **目标版本**：TOC `Interface`（当前 `120107`）与对应分支（`live`/`ptr`/`beta`）。
- **机制/API**：需要哪些函数、事件、CVar、Hook、安全按钮或受保护操作？
- **权威核实**：`/api search` 或生成文档链接；官方源码中的实际用法位置。
- **限制条件**：是否可能返回 secret 值？是否受战斗锁定/污染保护？是否要求 `RegisterForClicks` 状态？事件参数是否可空/受保护？
- **CVar 影响**：作用域（账号/角色/临时）、默认值、是否需要临时修改并在停用/`PLAYER_LOGOUT` 恢复、是否允许战斗内设置。
- **生命周期**：功能停用、界面隐藏、登录/重载、`PLAYER_REGEN_ENABLED` 时如何清理/补刷。
- **降级方案**：可选 API 的 `type` 检查、`pcall`、`issecretvalue` 守卫、旧客户端/缺服务回退。
- **测试计划**：`tests/v2/stub.lua` 需要补的模拟行为 + `tests/v2/run.lua` 的回归断言。
- **踩坑登记**：如发现新的机制/API 坑，新增 `WOW-xxx` 条目和测试，再提交。

## 3. 机制/API 登记表（发现一个记录一个）

每条必须包含：现象/日志、根因、以后必须遵守的规则、回归测试位置。新增条目顺延编号，不要合并成模糊的一条。

| 编号 | 机制 / API | 现象与根因 | 必须做法 | 回归测试 |
|---|---|---|---|---|
| `WOW-001` | 战斗锁定 / 受保护 UI 变更 | 战斗中 `Hide`/`Show`、切换标签/刷新、`SetVerticalScroll` 修改了含安全按钮的祖先帧或受保护帧，触发 `ADDON_ACTION_BLOCKED`（如 `WarbandMateFrame:Hide() blocked`、`Frame:Hide() blocked`、`ScrollFrame:SetVerticalScroll() blocked`） | 受保护/可能受保护的显隐、切页、滚动写入等在 `InCombatLockdown()` 时入队，监听 `PLAYER_REGEN_ENABLED` 延后执行；滚动统一走战斗安全包装 | `tests/v2/run.lua`: `window and scroll mutations defer during combat` |
| `WOW-002` | 战斗加载/锚定 Blizzard 帧 | 战斗中 `ADDON_LOADED`/`LoadAddOn` 后创建或锚定子帧（如 `CreateMoveHandle`），即使目标帧 `IsProtected()` 为 false 也可能报 `UNKNOWN() blocked` | 战斗中不让 `CreateMoveHandle` 创建句柄；`WindowMove` 等把挂载、拖拽、缩放、恢复、重置全部延后到 `PLAYER_REGEN_ENABLED` | `tests/v2/run.lua`: `window move creation defers while in combat` |
| `WOW-003` | 战斗中的 secret 值 | 战斗中 `UnitStat`、`UnitArmor`、暴击等 API 可能返回 secret number，直接比较/算术会抛错（如 `attempt to compare ... secret number value`），也会导致面板行消失 | 任何外部数值先检查 `type(issecretvalue) == "function"` 并用 `pcall(issecretvalue, value)`；secret 值不比较、不做算术、不转文本；用上次非 secret 缓存并在 `PLAYER_REGEN_ENABLED` 补刷 | `tests/v2/run.lua`: `stats panel ignores secret numbers safely`；各模块 `ReadNumber`/`ToNumber` 守卫 |
| `WOW-004` | 安全按钮点击与 `ActionButtonUseKeyDown` | 不同客户端设置下安全按钮按下/松开触发时机不同；注册错事件会导致技能/物品不施放；受保护属性残留会导致污染或误触发 | `SecureActionButtonTemplate` 同时注册 `AnyUp` 和 `AnyDown`；技能用 `type1=spell`/`spell1`/`unit=player`/`checkselfcast`，物品用 `type1=macro` + `/use item:<id>`；不可用条目清空属性；右键属性（`type2`/`macrotext2`）保持 nil | `tests/v2/run.lua`: `teleport compendium groups grid rows and casts securely`；物品/玩具/宠物安全行相关断言 |
| `WOW-005` | `showInGameNavigation` CVar | 账号配置为 `showInGameNavigation "0"` 时，仅调用 `C_Map.SetUserWaypoint` + `C_SuperTrack.SetSuperTrackedUserWaypoint(true)` 不会显示世界内导航箭头/3D 路径点，看起来完全无效 | 原生导航功能激活/追踪时临时把该 CVar 设为 `1`，停用/清理时恢复原值；写入后必须回读验证，`C_CVar.SetCVar` 失败/未生效时回退 `SetCVar`；用 `C_CVar.GetCVar` 并保留 `GetCVar` 回退 | `tests/v2/run.lua`: Waypoint 迁移/同步测试中断言启用设为 `1`（含 `C_CVar.SetCVar` 失败回退）、停用恢复 `0` |
| `WOW-006` | 原生 `GameTooltip` 所有权 | 相邻可悬停控件切换时，旧控件 `OnLeave` 直接 `Hide()` 会关掉新控件的原生提示；`SetOwner` 与 `IsOwned` 不一致也会错误隐藏 | 原生预览统一通过 `UI:AttachTooltip` 分发，`SetOwner(owner, "ANCHOR_RIGHT")`；隐藏前检查 `IsOwned(owner)`；只在仍属于该 owner 时隐藏；离开/隐藏清理自己的 token | `tests/v2/run.lua`: `native GameTooltip previews for item toy mount pet spell transmog and recipe buttons`（含相邻 owner 切换） |
| `WOW-007` | Blizzard 帧 Hook 与自定义字段 | 覆盖 Blizzard 脚本/函数、或在 Blizzard 创建的帧/区域上写自定义字段，会造成污染、`forbidden`、版本冲突或卸载残留 | 只读 Hook 用 `HookScript` / `hooksecurefunc` 并 `pcall`；绝不覆写全局/脚本；状态放弱键表（weak table），不放 Blizzard 帧字段；功能停用/清理时解除/失效并清理 | 各功能生命周期测试；`tests/v2/run.lua`: `window core ...`、`item level badges ...`、`all module features enable and disable cleanly` |
| `WOW-008` | CVar 临时修改、持久化与恢复 | CVar 只有登出/重载时才会从内存写入 `Config.wtf`；战斗内不能改安全 CVar；用户或其他插件在期间改值，直接恢复旧值会把别人的修改改回去 | 保存原值并用 `pcall` 读取/设置；停用/清理恢复；必要时监听 `PLAYER_LOGOUT` 恢复；若期间被外部改成新值，把“原值”更新为新值而不是盲恢复；安全 CVar 不在战斗内写 | `tests/v2/run.lua`: Waypoint CVar 启用/恢复；`chat timestamps` CVar 等 |
| `WOW-009` | 可选 API 与版本漂移 | 不同补丁/客户端缺少函数、字段或返回空值；直接调用会报错或导致整个视图加载失败 | 调用前 `type(fn) == "function"` 检查并用 `pcall`；可空返回值逐层回退；以目标 `## Interface` 的生成文档为准，Wiki 仅作参考；stub 补上被模拟的 API | `tests/v2/run.lua`: 各模块回退/可选 API/无运行时错误断言；`python scripts\check_v2.py` |
| `WOW-010` | 聊天/消息锁定与 secret 文本 | 聊天消息或文本可能为 secret 值；聊天消息锁定期间发送/回显/记录历史可能被阻止或污染 | 文本先 `issecretvalue` + `pcall` 检查；锁定状态下跳过发送/历史写入，使用 `C_ChatInfo.InChatMessagingLockdown()` 守卫；不把 secret 值直接拼接/比较 | `tests/v2/run.lua`: `chat timestamps, copy, history, command history and filters`；各模块 secret 文本断言 |
| `WOW-011` | `C_Map` 玩家位置返回向量/secret 值 | 新版本地图坐标可能不是普通 `x/y` 或受 secret 保护；直接运算/访问字段可能报错或返回无意义坐标 | 先尝试 vector `GetXY` 并用 `pcall`，再回退普通 `x`/`y` 读取；任何参与运算的数值先过 secret 守卫，失败则跳过本次更新 | `tests/v2/run.lua`: Waypoint 坐标/图钉与安全值相关断言；`Modules\MapConfig.lua` 守卫 |
| `WOW-012` | 插件版本 / 接口号与扩展加载顺序 | TOC `Interface` 与客户端不匹配会导致插件被标记过期/不加载；`LoadOnDemand`、依赖与 `ADDON_LOADED` 时序错误会读取未初始化数据 | 以目标客户端接口号更新 `## Interface`（当前 `120107`），保持 `Dependencies`、`LoadOnDemand` 与 `ns.version` 一致；需要其他插件/服务时声明可选依赖并在激活后再取用 | `tests/v2/run.lua`: `expected host and companion modules are registered`、`module manifests have valid shape`、`companion addons own separate SavedVariables`；`scripts/check_v2.py` |
| `WOW-013` | 原生导航箭头显示状态（`SuperTrackedFrame` / `C_Navigation`） | Blizzard 的 `SuperTrackedFrame` 把 `NavigationState.Invalid`（0）和 `Disabled`（3）映射为 alpha 0；某些客户端/场景下即使已 supertrack 任务、世界任务、事件或 user waypoint，`C_Navigation.GetTargetState()` 仍为 Invalid，导致世界里完全看不到导航标记（但距离/屏幕位置有效） | 功能启用期间只要存在任意 supertrack 目标（任务/世界任务/事件/地图图钉/自定义路径点等），调用受保护的 `SuperTrackedFrame:SetTargetAlphaForState(Invalid/Disabled, 1)` 临时抬升不可见状态；互动结束时恢复原 alpha；`SUPER_TRACKING_CHANGED` / `NAVIGATION_FRAME_CREATED` 时刷新；不覆盖 Blizzard 脚本、不写帧自定义字段 | `tests/v2/run.lua`: `waypoint companion rebinds SavedVariables and migrates legacy pins`（断言自定义追踪与系统追踪时 Invalid/Disabled alpha 为 1，停用/取消追踪恢复 0） |
| `WOW-014` | 全窗口鼠标覆盖层与鼠标滚轮 / 拖动句柄 | `WindowMove` 给非受保护暴雪窗口创建 `SetAllPoints` 的 `PanelDragBarTemplate` 覆盖子帧后，位于 `useParentLevel` 子内容（如冒险指南 `EncounterJournal.suggestFrame`、旅程进度条）上方的覆盖层会截获滚轮，且 `SetPropagateMouseClicks` / `SetPropagateMouseMotion` 只传播点击与悬停、不传播滚轮，导致“推荐内容/活动/旅程”滚轮切换失效 | 非受保护窗口直接把 `OnMouseDown`/`OnMouseUp`/`OnMouseWheel` 挂到原窗口（开启窗口鼠标并记录/停用恢复原 `EnableMouse` / `EnableMouseWheel` 状态），不要添加全窗口覆盖层；只有受保护窗口才使用独立覆盖句柄；不要把点击/悬停传播当成滚轮传播 | `tests/v2/run.lua`: `window move preserves Adventure Guide suggested content wheel`（断言不创建覆盖层、原生滚轮仍执行、Ctrl+滚轮仍缩放）；`window move keeps isolated overlay for protected frames` |
| `WOW-015` | 原生路径点 / 世界内导航帧（`C_Map`、`C_SuperTrack`、`C_Navigation.GetFrame`） | 仅调用 `C_Map.SetUserWaypoint` + `C_SuperTrack.SetSuperTrackedUserWaypoint(true)` 时，即使原生 pin 设置成功，客户端也可能不显示原生 `SuperTrackedFrame` 箭头（状态 Invalid/Disabled、屏幕位置无效或 `showInGameNavigation` 未及时生效）；`C_Navigation.GetFrame()` 返回的导航区域才是世界内路标定位的可信锚点；子地图/副本微地图还可能不允许直接设置 user waypoint；若原生箭头已可见又叠加自定义图标/文字，会出现重复重叠效果 | 追踪路径点时同时：用 `UiMapPoint.CreateFromVector2D`（回退 `CreateFromCoordinates`）设置原生点；`showInGameNavigation` 通过 `SetCVar(..., true)`/字符串与 `C_CVar.SetCVar` 回退并回读；禁止设置时用 `C_Map.GetWorldPosFromMapPos` 将坐标换算到可设置 pin 的父地图；用 `C_Navigation.GetFrame()` 锚定自定义世界内标记并更新 `C_Navigation.GetDistance()`；隐藏原生箭头可选，未隐藏且检测到原生箭头 `IsShown()` 且 `GetAlpha() > 0.05` 时仅保留柔和光柱、隐藏自定义图标/描边文字，原生不可见时再回退完整自定义标记；清空/停用时恢复 | `tests/v2/run.lua`: `waypoint world marker follows navigation frame and settings`、`waypoint companion rebinds SavedVariables and migrates legacy pins` |
| `WOW-016` | 物品等级角标颜色 / 物品品质与升级轨道 | 物品等级角标曾优先用 `C_Item.GetItemUpgradeInfo` 的升级轨道颜色（如冒险者绿）覆盖物品品质颜色（如精良蓝），并信任按钮缓存的旧 quality，导致蓝装显示绿色角标；轨道颜色与装备品质是两套独立配色 | 物品等级文字/角标颜色必须优先按链接实际品质 `C_Item.GetItemInfo` 的 quality + `Data.QualityColor` 计算；`GetItemQuality` 先解析 link，再回退缓存的 fallback quality；不要把升级轨道颜色用于装等文字 | `tests/v2/run.lua`: `item level badges cover character slots, native item buttons and host item buttons`（含蓝装绿色冒险者轨道回归与旧缓存 quality 覆盖断言） |

| `WOW-017` | ?? `SuperTrackedFrame` ???????????/?? | `SuperTrackedFrame` ? XML ??? `parent=UIParent`?`frameStrata=BACKGROUND`??? frameLevel 1????????????? level+1..+5?????????????????????????????????? `+24`?????? `-25` ????????????? | ?????? WaypointUI ? `50 x 500` ????? `-25` ???????????????????????????????????/?????? `SetNativeArrowMode(true, SuperTrackedFrame)` ???????????? level ????? level 1 ??? 0????????????????????/??????????? | `tests/v2/run.lua`: `waypoint world marker follows navigation frame and settings`??????? beam Y=-25??? 500?native ??????????????/????? |
| `WOW-018` | ???????????/??????`C_Navigation.HasValidScreenPosition`?`WasClampedToScreen`? | ???????????? `C_Navigation.GetFrame()` ???????????????????????????? `SuperTrackedFrame` ????????????????? `WasClampedToScreen()` ?? `SuperTrackedFrameMixin:ClampElliptical` ???????????? `Arrow` | ??????? `HasValidScreenPosition()` ? `WasClampedToScreen()`??????????? clamped ????????????? `SetNativeArrowHidden(false)` ???????????????????????????????????????????? clamped ??????????????????? clamped ??? invalid ?? | `tests/v2/run.lua`: `waypoint world marker follows navigation frame and settings`??? clamped ??????/?????????????????????????invalid ????? |
| `WOW-019` | ???? footer ???????????`SetIgnoreParentScale`? | ?????????? `markerScale` ???footer ?????????`markerScale = 0.5` ?? 12 px ??/??????? 6 px??? 100 px ????????????? | footer ??????? `SetIgnoreParentScale(true)`?? WaypointUI Footer ? `ignoreParentScale` ?????????? `markerScale` ?????/?????? `GetStringWidth()`???????????? footer??? 100?360 px?`SetTitle`/`SetDistance` ???????? | `tests/v2/run.lua`: `waypoint world marker follows navigation frame and settings`??? footer/??/?? ignoreParentScale?????????????? 100 px?12 px ??? |
| `WOW-020` | ????????????`C_SuperTrack`?`C_QuestLog`?`C_Navigation`??? atlas? | ???????????????? WaypointUI ? 31 ??????? BLP????????????????????/????????? BLP ????????????????? | ??????? atlas ???????? `C_QuestLog.IsOnQuest`/`ReadyForTurnIn` ?? `Navigation-Tracked-Icon`?`Quest-In-Progress-Icon-yellow`?`UI-QuestPoi-QuestBangTurnIn`????? `worldquest-icon`??????/?? `Waypoint-MapPin-Tracked`??? `Navigation-Tombstone-Icon`???? `Crosshair_Taxi_128`???? `ArchBlob`??? `VignetteKill`??? POI ? `poiInfo.atlasName`??? `recolor=false` ?????????????? | `tests/v2/run.lua`: `waypoint world marker follows navigation frame and settings`????? `Waypoint-MapPin-Tracked`?`Quest-In-Progress-Icon-yellow`?`Navigation-Tombstone-Icon` ????? |
| `WOW-021` | ??????? / ????????????`C_SuperTrack`?`C_Navigation`? | ???????????????????? `C_Map.GetUserWaypoint` ?????????????????????????????????? `trackedId`/?? user waypoint???????????? | ?????????????? `UserWaypoint` ??? waypoint ????????????????? `C_SuperTrack.IsSuperTrackingAnything()` ????? `C_Navigation.GetFrame()`???????????????????? `GetSuperTrackedItemName`?`C_QuestLog.GetTitleForQuestID`?`C_AreaPoiInfo.GetAreaPOIInfo().name`???????? `WOW-020` ??????????? `trackedId` ? user waypoint | `tests/v2/run.lua`: `waypoint world marker follows navigation frame and settings`??? `trackedId` ????????????????????? `World Quest Target`???????? |

## 4. 新增条目模板

```md
| `WOW-0xx` | 机制 / API 名称 | 看到的现象/日志 + 根因 | 下次必须怎么做（含战斗/secret/CVar/Hook 约束） | `tests/v2/run.lua`: 测试名 |
```

并在同一改动中同步：

- 必要的防护代码（`pcall`、secret 检查、战斗延后、CVar 保存/恢复、清理）；
- `tests/v2/stub.lua` 与 `tests/v2/run.lua` 回归覆盖；
- `CHANGELOG.md` 的本次记录与最终 `/reload` 日志检查提醒。
| `WOW-022` | ???????????????`WHITE8X8`?`Texture:SetGradient`?`Texture:SetRotation`?`C_Texture.GetAtlasInfo`? | ?????????????/????????????????? 17px ??????????????????????????????? 4.2MB BLP | ???????? `WHITE8X8` ??????????? 500px????????? 0 ?????????????????????????????? 21 ?+?? 13 ?+`beamFX` 9 ??????????? 45? ???? + 1px ?????????? + 3 ????????????????????????? `SetAtlas(path, true)` + `C_Texture.GetAtlasInfo` ????????? 32?32?????????????? `showWorldMarker` ??? | `tests/v2/run.lua`: `waypoint world marker follows navigation frame and settings`???????????????? WHITE8X8+gradient??? 32px atlas ????????????????????????????/??? |
