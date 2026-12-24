# WarbandMate v2 质量审计（2026-12-22）

> 范围：`addons/` 全部 11 个插件文件夹（38 个注册模块、26 个默认开启 feature）、宿主 UI/设置/搜索/命令系统、配套文档与测试。
> 方法：用测试桩加载全部模块并导出 manifest/feature/control 清单；静态审查事件注册、设置依赖、默认值、搜索索引、帮助文案；对照 `docs/v2/`、`README`、`TOC` 与 `CHANGELOG`；执行回归与日志检查。
> 基线：`python scripts\check_v2.py` 通过（96 个 Lua 文件）；`lua tests\v2\run.lua` 通过；修改前运行日志 `2026-12-22 17:54:02` 仅 `perf:memory` 诊断，无当前版本 blocked/forbidden/error。本报告区分“本轮已修复的客观缺陷”和“待确认的体验/产品决策”。

## 一、本轮已修复（客观缺陷）

| 编号 | 问题 | 证据（修复前） | 处理与回归 |
|---|---|---|---|
| QA-01 | 隐藏的 `weekly` 模块从未被启用，导致角色名册快照扫描器完全不运行；同时其自动命令 `/wm weekly` 仍出现在帮助里 | `Core/Runtime.lua` `Lifecycle:EnableAll` 遍历 `Registry:GetModules()`，而 `GetModules` 过滤 `hidden`；`Modules/CharacterData.lua` 中唯一的 `RegisterScannerEvents` 调用在隐藏模块 `weekly.OnEnable`；实测 `weekly._enabled == nil` | 生命周期改为启用 `Registry.order` 全部模块（隐藏模块保留后台能力）；自动命令继承模块 `hidden`/`pageOpener` 标记；新增“hidden legacy modules still enable background scanners…”回归 |
| QA-02 | 全局搜索不索引子视图标题/关键词，用户搜“常用宏/猎人技能书/特殊收藏”无结果或找不到子页；同时把 `hidden = true` 的控件也建入索引，点进去是无效深链；页面结果还会直接跳设置而不是页面默认视图 | `Core/Runtime.lua` `RebuildSearchIndex` 只取 module.keywords、不过滤 control.hidden、`openSettings = module.configOnly or module.hasSettings`；实测搜 `row spacing` 命中隐藏项 `statspanel.show.rowSpacing` | 索引单视图/多视图标题与关键词，多视图生成 `kind="view"` + `viewId` 深链；跳过静态隐藏控件；页面结果不再强跳设置；`UI/Window.lua` 支持 `viewId` 深链；补充搜索/点击回归 |
| QA-03 | `/wm help` 一次刷 51 行（全部纯页面 opener），可读性差；中文帮助自动拼接出“打开 关于”中间多余空格 | `Core/Runtime.lua` `PrintHelp` 输出所有可见命令；`DefineModule` 用 `ns.T("Open ", "打开 ")`；全量加载实测 51 个可见命令、51 行帮助 | 纯页面 opener 折叠为“页面快捷命令”指引（帮助从 51 行降到 17 行，带参数/子命令的富命令仍逐条显示）；修正中英文自动帮助拼接；补充回归 |
| QA-04 | 地牢设置里的依赖控件在父功能关闭时仍可编辑：追踪过期/额外拾取不依赖 `dungeon.track`，地图过滤控件不依赖 `dungeon.worldMap` / 地下堡过滤 | `WarbandMate_Dungeon/Manifest.lua` 自定义 controls 未写 `parent`，渲染器显示为可用状态 | 为 `dungeon.tracker.*`、`dungeon.mapPins.*` 补 `parent`（含 `bountifulOnly` → `dungeon.mapPins.delves`）；新增“dungeon settings declare feature dependencies”回归 |
| QA-15a | 文档/TOC 与实际实现漂移 | `ARCHITECTURE.md` 仍写 collection 属 `character` 分类且只有 2 个视图；`CONTRACT.md` 分类示例漏了 `items`；`WarbandMate.toc` Notes 仍宣传已隐藏的 weekly progress；特殊收藏英文关键词缺少 `collections`、中文缺少连写的“猎人技能书” | 同步更新 `ARCHITECTURE.md`、`CONTRACT.md`、`WarbandMate.toc` Notes 与 `collection.special` 关键词；补充 `LESSONS.md` 标准规则和 `UI_STANDARD.md` 规则 |

本轮验证：`check_v2.py` 通过，`lua tests\v2\run.lua` **104 passed, 0 failed**（新增 2 个测试、扩展搜索测试）。部署备份见 `CHANGELOG.md`。

## 二、待确认的体验 / 产品问题（按优先级）

| 编号 | 严重度 | 维度 | 问题与证据 | 建议 |
|---|---|---|---|---|
| QA-06 | 高 | 定位 / 心智 / 默认值 | **默认开启过多侵入式改动**：26 个 feature 默认 `default=true`，其中动作条全部 8 项默认开启（隐藏边框、隐藏按键与宏文字、裁剪图标、改字体等，测试也锁定为 true）；`leveling.hud`、`dungeon.delveHelper`、`statspanel.performance` 三个 HUD 默认开启；`mapnotes.worldMap` + 5 类兴趣点、`dungeon.worldMap` + 地下堡 pin 默认开启；`waypoint.nativePin`、`quest.combatGlow` 也默认开。新用户只是来用战团/背包/收藏，却会立刻看到被改过的动作条、顶栏/右下角 HUD 和两层地图标记，且容易与 ElvUI/Bartender 等冲突。 | 侵入式界面默认 opt-in；仅被动数据采集（扫描/记账/历史）默认开启。提供首次运行“轻量 / 推荐 / 全功能”预设，或一次性迁移提示；修改默认值要给老用户保留显式选择。 |
| QA-07 | 高 | 冲突 / 冗余 | **世界地图标记双轨**：`dungeon.worldMap` 注册 `dungeon.entrances` + `delves.entrances`，`mapnotes` 也注册一个 pin 源且 `mapnotes.worldMap` 与各分类均默认开。`MapNotes/Pins.lua` 的 `IsCoveredByDungeon` 只去重 `dungeon/raid/multi`，明确保留 delve/passage/exit；而 `MapNotes/Data.lua` 确有 `instances/delve` 节点，因此地下堡等标记可能同坐标重叠。右上角过滤菜单只管 `dungeon.mapPins.*`，MapNotes 分类在另一套设置里；MapNotes 的 6 个分类是平级 feature，不是 `worldMap` 的依赖子项，关掉世界地图后它们仍显示为启用。 | 建立单一“地图 pin 协调层”：跨源去重（含 delve）、共享右上角过滤菜单/设置入口；MapNotes 分类改成依赖 `mapnotes.worldMap` 的受控选项并在主开关关闭时置灰；补双源重叠测试。 |
| QA-08 | 高 | 冲突 | **自动化与社交拦截互相打架**：`Chat` 的 `chat.socialShield.blockPartyInvites` / `blockSharedQuests` 与 `AutoInteraction` 的 `auto.invite`、`Quest` 的 `quest.autoAccept` 都监听 `PARTY_INVITE_REQUEST` / `QUEST_DETAIL`，分别执行“接受并隐藏弹窗”和“拒绝并隐藏弹窗”，没有任何优先级/互斥判断。同时开启时结果取决于事件处理顺序，其中一个功能必然失效。 | 统一邀请/任务弹窗决策入口，明确优先级（建议显式“自动接受”优先），或在设置页显示冲突提示并互斥禁用；补“两者同时开启”回归。 |
| QA-09 | 中高 | 定位 / 发现性 | **性能栏放错位置**：`statspanel.performance` 默认开，却挂在“提示信息/单位与姓名板 › 属性面板”模块下；该模块的核心 `statspanel.show` 默认关、标题/描述首句都在讲角色属性面板。用户找 FPS/Ping 不会想到去“属性面板”，设置页里还混着两个无关功能。 | 拆成独立“信息栏 / HUD 信息”模块（放界面 › 画面与窗口或单独 HUD 分组），或至少把属性面板与性能信息栏拆为两个模块/页签；同时考虑默认关闭。 |
| QA-10 | 中 | 信息架构 / 心智 | **专业入口分裂**：`专业总览` 的图标工作区只包含 11 个制造专业（`Professions.lua` 的 `CRAFT_DEFS` 明确排除 fishing/cooking/archaeology），但分类下又有“钓鱼 / 烹饪 / 考古学”三个平级页签；三个专业命令也直接跳自己的页。用户看到“专业总览”却找不到烹饪，认知断裂。 | 方案 A：把钓鱼/烹饪/考古学卡片也放进专业总览左栏，点击切换到对应独立页面；方案 B：总览更名为“制造专业”。优先 A，保持全专业一个入口。 |
| QA-11 | 中 | 冗余 / 设置归属 | **相似/共享设置分散**：① `gearlv.itemOverlay` 与 `collection.itemOverlay` 各自维护几乎相同的 6 个显示范围开关（背包/银行/商人/拍卖/邮件/弹窗）和独立角标位置，只在描述里提醒“避免同角”，没有自动避让或冲突检测；② `dungeon.lootPreview`（悬停试穿预览）属于 Dungeon 模块设置，但实际暴露在 `collection.drops` 页面（Dungeon 的 loot 视图已隐藏），用户在收藏页找不到开关；③ Tooltip 同时有 `tooltip.ledger`“市场行情”和 `tooltip.market`“拍卖行参考价”两套价格信息，数据源不同但名称相近，容易同时开启产生重复价格行；物品/法术 ID 在一个 feature 下带 9 个子项，而货币/任务/成就 ID 又是 3 个平级 feature。 | ① 共享一个物品图标角标管理器/全局角标槽位，合并公共范围开关；② 把试穿预览开关放到收藏页设置或共享分组设置；③ 统一价格段标题并标注数据来源（账本/参考价），ID 类设置收进同一分组；短期至少补互斥/冲突说明。 |
| QA-12 | 中 | 设置顺手 / 一致性 | **HUD 配置重复且缺重置**：升级 HUD、钓鱼 HUD、属性面板各自重复实现 `allowMove`/`moveModifier`/`panelWidth`/`opacity`/`backgroundOpacity`/`rowSpacing`/padding 等选项，行为与隐藏项各不相同（更详细间距/内边距只在属性面板/钓鱼里隐藏存在），并且都没有“重置面板位置”按钮；用户拖乱后只能手动拖回。 | 抽出共享 HUD 布局组件/选项生成器，统一可见选项；为每个可移动 HUD 和全局 HUD 增加“重置位置/重置样式”按钮，并做位置 clamp。 |
| QA-13 | 中 | 交互 / 心智 | **鼠标位置提示的“战斗”选项重叠**：`tooltip.cursor` 同时有 `noCombat`（默认开，战斗中保持默认位置）、`hideInCombat`（默认关，战斗中隐藏）、`modifierShowInCombat`（默认 none）、`returnOnUnitFrame`；`modifierShowInCombat` 仅在 `hideInCombat` 开启时有意义但始终可编辑；两个“战斗中…”布尔项字面上互相矛盾/难理解。 | 合并为一个“战斗中提示行为”下拉（保持默认位置 / 继续跟随鼠标 / 隐藏，按住修饰键临时显示）+ 单位框架例外选项；用依赖置灰减少认知负担。 |
| QA-14 | 中 | 命令 / 心智 | **命令入口风格不统一**：自动注册的模块打开命令、`/wm waypoint` 与富命令 `/wm way`、`/wm chat` 与 `/wm chatcopy` 并存；只有 `blacksmithing` 有短别名 `bs`（其他制造专业没有），`inventory` 有 `/wm inv`/`/wm bags`；隐藏的 `/wm weekly` 之前还在帮助中。折叠帮助已缓解输出长度，但命名规则仍不一致。 | 制定命令规范：页面打开命令统一 `/wm <id>`；操作型命令用动词或短别名并在帮助分组；为高频入口补统一别名或在文档/关于页解释；不再让隐藏模块暴露命令。 |
| QA-05 | 中 | 设置依赖（架构缺口） | 子选项无法依赖兄弟选项：`Registry:BuildControls` 强制把每个 option 的 `parent` 覆盖成 `feature.id`，因此 `dungeon.delveHelper.delveFastTier` 在 `delveFastEnter` 关闭时仍可编辑，`tooltip.cursor.modifierShowInCombat`、`chat.copy.timestamps`/`count` 等也无法按条件置灰。 | 支持 `option.parent = "<featureId>.<optionKey>"`（或简写 `<optionKey>`）并在 `Renderer` 已支持 parent 的基础上保留它；为依赖选项补 manifest 与回归。 |
| QA-15b | 低 | 文案 / 遗留 | 仍有少量硬编码英文报错兜底（`Modules/Chat.lua` 的 `chat module failed`、`Modules/Collection.lua` 的 `WarbandMate:` 定义失败输出）；若干旧本地化 key（如 `WM_MAC_VIEW_WORKSPACE`/`WM_MAC_EMPTY`）与向后兼容别名（`Views.CreateWorkspace`）已无引用；`hidden` 旧 `weekly` 页面仍存在，只是靠命令/内部启用。 | 报错兜底也走 `ns.T`；清理无引用 key/别名前先确认无外部调用；后续把 weekly 扫描器迁到独立后台服务并从 registry 移除隐藏页面，或重新做可见的“每周进度”入口。 |

## 三、整体评价与建议顺序

- **做得好的部分**：分组导航（角色/物品/探索/界面/专业/设置）已成型；宿主组件化、弱表状态、secret/combat 守卫和双语要求在主要代码中贯彻；近期新增的收藏、地下堡、宏导入、世界地图 pin 与回归测试覆盖度明显提升；“隐藏控件不得进入搜索”这类基础体验已修复。
- **建议优先处理顺序**：
  1. **QA-06 默认值与首次体验**（决定新用户第一印象，也影响与其他 UI 插件共存）；
  2. **QA-07 地图 pin 双轨与去重**、**QA-08 自动化/拦截冲突**（真实可见的功能冲突）；
  3. **QA-09 性能栏归属**、**QA-10 专业入口统一**、**QA-11 共享设置/试穿开关归属**；
  4. QA-12/13/14/05（设置工程化：HUD 组件、条件依赖、命令规范）；
  5. QA-15 文案与遗留清理。
- 本报告中的“已修复”项均已通过 `python scripts\check_v2.py` 与 `lua tests\v2\run.lua`，部署与备份记录见 `CHANGELOG.md`；待确认项在获得产品取舍后再逐项落地，避免未经确认改变用户已保存的设置习惯。

## 四、后续整改结果（按用户确认的 8 项完成）

- **QA-06 默认值/侵入式改动**：决定按模块分离并改为 opt-in。Action Bars 全部 8 项、`leveling.hud`、`dungeon.delveHelper`、`dungeon.worldMap`、`quest.combatGlow`、独立 InfoBar 均默认关闭；被动追踪/扫描保留默认开启；移除了强制重新开启升级 HUD 的迁移，旧用户已保存的选择不受影响。
- **QA-07 世界地图双轨**：移除 `MapNotes` 世界地图 pin 源与 `mapnotes.worldMap` 功能，世界地图仅保留 `WarbandMate_Dungeon` 原生入口/地下堡 pin（含右上角过滤菜单与丰裕状态）；`MapNotes` 保留搜索与可选小地图同步。
- **QA-08 自动化/社交拦截冲突**：删除 `chat.socialShield`（拦截多余邀请）功能及处理代码；移除自定义“自动化”分组，`quest` 归入探索分类，`autointeraction` 为界面下的独立页面。
- **QA-09 性能栏归属**：拆出独立 `Modules/InfoBar.lua`（`infobar`，`infobar.performance`），旧 `statspanel.performance` 设置一次性迁移；`StatsPanel` 只保留属性面板。
- **QA-10 专业总览**：新增 `professions.overview` 卡片总览（14 个专业，4 列卡片预览），点击制造专业切换到 `professions.workspace`，点击钓鱼/烹饪/考古学打开对应 companion 页面；专业命令与 MapNotes 专业跳转也指向 workspace。
- **QA-11 设置重复/归属分散**：新增 `itemoverlay` 模块统一两个物品角标功能与共享显示范围控件（迁移旧 `gearlv.itemOverlay`/`collection.itemOverlay` 设置）；`collection.lootPreview` 接管控件（迁移旧 `dungeon.lootPreview`）；Tooltip 的 ID 功能相邻编排，价格功能改名为“账本成交价 / 拍卖行参考价”。
- **QA-05/依赖约束**：`Registry:BuildControls` 支持选项级 `parent`；`Renderer` 递归检查父链并真实按父值置灰；已为 `delveFastTier`、`tooltip.cursor.modifierShowInCombat`、移动修饰键、Waypoint 近距阈值、窗口缩放步进等补依赖并加回归。
- **QA-14/QA-15 命令/文案**：规范 `/wm waypoint [..]`（`way` 作为别名）、`/wm chat [copy]`（`chatcopy` 保留为隐藏兼容命令）；专业命令补统一短别名；修正副本/地图笔记/路径点帮助重复 usage；错误兜底文案本地化；文档与本文件同步。
