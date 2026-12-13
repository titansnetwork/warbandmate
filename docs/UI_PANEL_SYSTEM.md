# WarbandMate 面板体系规划

> 目标：用一套统一分类、命名、位置/尺寸持久化和交互规范，管理 WarbandMate 所有可见 UI。
> 参考：暴雪 Settings API（Canvas / Vertical Layout）、`StaticPopup`、`GameTooltip`、`UISpecialFrames`、`ScrollFrame` 等官方机制。
> 本文是规划稿。阶段 1 至阶段 4 的核心内容已在 1.4.0 落地；后续只保留可选的按角色布局、更多 HUD 面板接入。

## 1. 术语说明

暴雪官方没有为“浮窗/HUD 面板”提供统一插件术语，只有控件与系统概念（`Frame`、`ScrollFrame`、`Settings Category`、`StaticPopup`、`GameTooltip` 等）。为避免继续混用，WarbandMate 内部统一采用以下分类。

| 类型 | 英文名 | 说明 | 是否独立存在 |
|---|---|---|---|
| 设置页 | Settings Page | 注册到 `ESC → 设置 → 插件` 的分类/子页 | 否，属于暴雪设置系统 |
| 主窗口 | Main Window | 插件唯一的主界面，内部用标签页切换 | 是 |
| 标签页 | Tab Page | 主窗口内部内容页 | 否 |
| 工具窗口 | Tool Window / Dialog | 完成一次性任务的独立窗口（编辑器、复制窗口等） | 是 |
| HUD 信息面板 | HUD Info Panel | 常驻游戏画面的信息面板（钓鱼统计、角色属性） | 是 |
| HUD 微件 | HUD Widget | 依附于某个 UI 元素的小型信息（小地图坐标/时钟） | 否 |
| HUD 效果 | HUD Effect | 纯视觉高亮/发光（任务追踪战斗发光） | 否 |
| 浮动提示 | Toast | 短暂出现、自动消失、不可交互的通知 | 否 |
| 警报层 | Alert Overlay | 强提醒（钓鱼上钩），居中/全屏层级，不可交互 | 否 |
| 确认弹窗 | Confirmation Popup | 破坏性操作确认，使用 `StaticPopup` | 否 |
| 提示框 | Tooltip | `GameTooltip` 内容扩展 | 否 |
| 入口控件 | Entry Point | 小地图按钮、Addon Compartment、命令、快捷键 | 否 |

**结论：钓鱼统计面板和角色属性面板属于同一类——HUD 信息面板。** 它们应该共用一套锁定/编辑、拖动、缩放、位置保存和鼠标穿透规则。

## 2. 现有 UI 清单

| 当前对象 | 代码位置 | 现状 | 目标分类 | 主要问题 / 动作 |
|---|---|---|---|---|
| `WarbandMateFrame` | `WarbandMate/UI.lua` | 主窗口，可拖动，位置保存 | 主窗口 | 保持唯一主窗口；标签页内容后续支持页面级滚动 |
| 各标签页 | `WarbandMate/UI_*.lua`、各插件 `Host.lua` | 主窗口内嵌内容 | 标签页 | 不是独立窗口；不要单独注册设置分类 |
| `WarbandMateMacroEditorFrame` | `WarbandMate_Macros/Editor.lua` | 可拖动工具窗口，位置保存 | 工具窗口 | 与复制窗口统一边框、关闭、位置规范 |
| `WarbandMateCopyDialog` | `WarbandMate/CopyDialog.lua` | 可拖动工具窗口 | 工具窗口 | 增加位置保存；与宏编辑器共用窗口基类 |
| `WarbandMateFishingPanel` | `WarbandMate_Fishing/UI.lua` | HUD 面板，支持透明/穿透/编辑模式 | HUD 信息面板 | 并入统一 HUD 编辑模式；与属性面板共用尺寸/位置结构 |
| `WarbandMateStatPanel` | `WarbandMate/StatPanel.lua` | HUD 面板，可拖动 | HUD 信息面板 | 增加缩放、锁定/穿透、统一编辑模式 |
| `WarbandMateFishingLureDialog` | `WarbandMate_Fishing/Options.lua` | 自定义输入弹窗 | 确认弹窗/输入弹窗 | 建议改用 `StaticPopup` 的 EditBox，减少自绘窗口 |
| `FishingMateBiteAlert` | `WarbandMate_Fishing/Alert.lua` | 居中大提示，自动消失 | 警报层 | 保持不可交互；与 Toast 明确分层 |
| `WarbandMateFishingToast` | `WarbandMate_Fishing/UI.lua` | 顶部提示 | 浮动提示 | 与拾取提示统一堆叠，避免重叠 |
| `WarbandMateLootToast` | `WarbandMate_Loot/Loot.lua` | 顶部提示，位置与钓鱼提示相同 | 浮动提示 | 并入统一 Toast 队列/堆叠 |
| `WarbandMateMinimapInfo` | `WarbandMate_UI/Module.lua` | 小地图下方坐标/时钟 | HUD 微件 | 不做拖动；跟随小地图位置 |
| `WarbandMateMinimapButton` | `WarbandMate/Minimap.lua` | 小地图入口 | 入口控件 | 保持；不做成“面板” |
| `WarbandMateQuestCombatGlow` | `WarbandMate_Quest/Module.lua` | 任务追踪战斗发光 | HUD 效果 | 无需持久化；不参与面板编辑 |
| `StaticPopupDialogs[...]` | 各文件 | 删除角色、加载配置、卖垃圾、覆盖宏等确认 | 确认弹窗 | 仅破坏性操作使用；不要自绘模态框 |
| Settings 根/子页 | `WarbandMate/Options.lua`、各插件 | 官方 Settings 分类/子页 | 设置页 | 保持官方控件与原生滚动；不出现独立设置窗口 |
| Tooltip 扩展 | `WarbandMate_Tooltip`、各模块 | `GameTooltip` 行 | 提示框 | 不使用自定义 tooltip 框 |

## 3. 统一规范

### 3.1 设置页（Settings Page）

- 只能通过 `Settings.RegisterVerticalLayoutCategory` / `RegisterVerticalLayoutSubcategory` 注册。
- 优先使用官方控件：`Settings.CreateCheckbox`、`CreateSlider`、`CreateDropdown`、`CreateSettingsButtonInitializer`。
- 不提供自绘标题、关闭按钮、拖动、缩放；滚动由暴雪设置面板负责。
- 不再注册独立顶层分类；所有模块统一挂在 `WarbandMate` 下。
- Canvas 布局只用于确实无法用官方控件表达的页面，并且必须内置 `ScrollFrame`。

### 3.2 主窗口（Main Window）

- 全局唯一，负责标签页容器、状态栏、关闭按钮。
- 固定尺寸（当前 1000×650），可拖动，位置保存。
- `UISpecialFrames` 注册，`ESC` 关闭。
- 标签页是内容页，不单独保存位置、不单独注册设置。
- 后续如内容超长，增加“页面级滚动容器”，而不是让子控件溢出。

### 3.3 工具窗口（Tool Window / Dialog）

适用于：宏编辑器、复制窗口、未来的配置导入/导出窗口。

统一要求：

- `FrameStrata = "DIALOG"`，`SetClampedToScreen(true)`。
- 标题、关闭按钮、`ESC` 关闭、`UISpecialFrames`。
- 可拖动，位置保存到统一 `windows` 表。
- 默认不自适应内容高度；内容超出时内部滚动。
- 共用同一套背景、金边、标题字体、按钮间距。
- 非模态：不阻塞主窗口和游戏操作。

### 3.4 HUD 信息面板（HUD Info Panel）

适用于：钓鱼统计面板、角色属性面板、未来的金币/拾取实时面板。

统一要求：

- `FrameStrata = "MEDIUM"`，不抢占 `DIALOG`。
- **锁定态**：只显示数据，不显示标题栏/关闭按钮/边框；可开启鼠标穿透。
- **编辑态**：显示轮廓、标题、拖动区域、右下角缩放手柄；关闭鼠标穿透。
- 编辑态由全局 `/wm edit` 或面板设置进入，`ESC` 退出并保存。
- 统一保存：`point/x/y/width/height/scale/locked/clickThrough`。
- 支持最小/最大尺寸；分辨率变化后做屏幕内校正。
- 提供 `/wm reset layout` 恢复默认位置。
- 钓鱼面板的透明模式属于 HUD 锁定态的一种显示选项，不再单独维护一套拖动逻辑。

### 3.5 HUD 微件（HUD Widget）

适用于：小地图坐标/时钟、任务追踪发光等。

- 依附于目标 UI 元素（小地图、任务追踪框），不独立拖动。
- 通过设置页开关；不保存位置。
- 不参与 `/wm edit`。

### 3.6 浮动提示（Toast）

适用于：钓鱼上钩提示、拾取提示、未来的金币/成就提示。

统一要求：

- 锚定屏幕顶部中央，统一由 Toast 管理器堆叠。
- 最多同时 3 条，自动上下错开，避免钓鱼/拾取提示重叠。
- 3 秒淡出，不接收鼠标，不进入 `UISpecialFrames`。
- 不保存位置，不允许拖动。

### 3.7 警报层（Alert Overlay）

适用于：钓鱼上钩这类强提醒。

- 居中、`FULLSCREEN_DIALOG`、不可交互、自动消失。
- 同一时间只显示一个；与 Toast 分开管理。
- 不保存位置。

### 3.8 确认弹窗（Confirmation Popup）

- 只用于删除、覆盖、回滚、出售等不可逆操作。
- 使用 `StaticPopupDialogs`，不创建自定义模态框。
- 文案必须说明后果；危险按钮使用暴雪标准样式。
- 普通设置切换不使用弹窗。

### 3.9 提示框（Tooltip）

- 只扩展 `GameTooltip`，不创建自定义 tooltip 窗口。
- 新增行遵循暴雪颜色规范，避免过长。

### 3.10 入口控件（Entry Point）

- 小地图按钮、Addon Compartment、斜杠命令、快捷键。
- 入口只负责打开/关闭对应窗口或 HUD，不承载业务设置。
- 小地图按钮的位置属于入口配置，不属于面板几何。

## 4. 统一命名与数据结构

### 4.1 逻辑名称

```text
WarbandMate.MainWindow
WarbandMate.ToolWindow.Copy
WarbandMate.ToolWindow.MacroEditor
WarbandMate.HUD.FishingStats
WarbandMate.HUD.CharacterStats
WarbandMate.HUD.MinimapInfo
WarbandMate.Toast.Fishing
WarbandMate.Toast.Loot
WarbandMate.Alert.FishingBite
WarbandMate.Settings.Root
WarbandMate.Settings.<Module>
WarbandMate.Popup.<Action>
```

### 4.2 几何数据

建议新增 `WarbandMateDB.ui`，旧字段做一次性迁移：

```lua
WarbandMateDB.ui = {
    windows = {
        main = { point = "CENTER", x = 0, y = 0 },
        copy = { point = "CENTER", x = 0, y = 0 },
        macroEditor = { point = "CENTER", x = 0, y = 0 },
    },
    hud = {
        fishingStats = {
            point = "LEFT", x = 20, y = 0,
            width = 300, height = 350,
            scale = 1,
            locked = true,
            clickThrough = true,
        },
        characterStats = {
            point = "BOTTOMLEFT", x = 20, y = 220,
            width = 210, height = 249,
            scale = 1,
            locked = true,
            clickThrough = false,
        },
    },
    toasts = { anchor = "TOP", x = 0, y = -170, spacing = 6, duration = 3 },
}
```

### 4.3 共享 API（规划）

```lua
ns.Panels:RegisterWindow(id, frame, options)
ns.Panels:RegisterHUD(id, frame, options)
ns.Panels:Toggle(id)
ns.Panels:SetEditMode(enabled)
ns.Panels:ResetLayout()
ns.Toasts:Show(id, payload)
```

职责：

- 统一显示/隐藏、位置和尺寸保存、缩放、锁定、鼠标穿透。
- 统一编辑模式的手柄与提示。
- 统一 Toast 堆叠与过期。
- 旧面板逐个迁移，不一次性重写。

## 5. 迁移路线

### 阶段 1：HUD 统一（优先）

1. 新增 `ns.Panels` 注册表与 HUD 基类。
2. 钓鱼统计面板、角色属性面板接入同一套几何/锁定/编辑模式。
3. `/wm edit` 同时编辑两个 HUD 面板；退出时统一保存。
4. 钓鱼原有“透明 HUD”改为 HUD 的锁定/穿透选项。
5. 拾取提示与钓鱼提示接入统一 Toast 堆叠。

### 阶段 2：工具窗口统一

1. 复制窗口与宏编辑器共用窗口背景、标题、关闭、位置保存。
2. 复制窗口增加位置持久化。
3. 鱼饵优先级输入改用 `StaticPopup` EditBox，删除自绘小弹窗。

### 阶段 3：设置与主窗口收尾

1. 所有设置页保持官方垂直布局与原生滚动。
2. 主窗口标签页增加页面级滚动容器（仅内容超长时启用）。
3. 清理遗留 canvas 设置页与重复入口。

### 阶段 4：可见性与布局管理

1. `/wm panel <id>` 统一开关。
2. `/wm reset layout` 重置所有窗口/HUD。
3. 可选全局 UI 缩放与按角色保存布局。

## 6. 验收标准

- 钓鱼统计面板与角色属性面板行为一致：同一编辑模式、同一保存结构、同一锁定/穿透逻辑。
- 所有 Toast 不重叠；钓鱼/拾取提示可同时出现。
- 所有工具窗口支持 `ESC` 关闭并记住位置。
- 设置页 100% 走官方 Settings，不出现独立设置窗口。
- HUD 面板在锁定态不阻挡鼠标；编辑态可拖动、缩放、保存。
- 分辨率变化后没有面板完全移出屏幕。
- 确认弹窗只用于破坏性操作，普通开关即时生效。
