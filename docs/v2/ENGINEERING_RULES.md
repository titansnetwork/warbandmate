# WarbandMate v2 工程一致性规则

本文件把已发现的结构性问题固化成交付规则。新增或修改功能时按此检查，`python scripts/check_v2.py` 会拦截其中可静态验证的条目。

## 1. 唯一真源（Single source of truth）

- 物品元数据统一经 `UI.Data.ItemProfile(itemOrLink, opts)`（或薄封装 `Data.Item`）读取；业务模块不得自行拼装 `C_Item.GetItemInfo` / `GetItemInfoInstant` 字段索引、占位名或图标回退。新增字段先扩展 `ItemProfile`。
- 资料片名称统一经 `UI.Data.ExpansionName` / `ExpansionDisplay`；不要在各模块直接读取 `EXPANSION_NAME*`。
- 金钱统一经 `UI:FormatMoney(copper, opts)`；`GetMoneyString` 只允许出现在 `UI/Data.lua`。模块可以保留薄封装，但不得再写第二套 `G/S/C` 格式化逻辑。
- 物品是否重复/是否需要/为何暗色的判定统一经 `UI.ItemUtility.Evaluate` + `UI.ItemUtility.ShouldDim`，渲染层只消费结果，不在视图里重复判断“已学/已拥有”。
- 声望作用域、物品收藏状态、追踪快照等派生显示必须来自服务/存档里的规范数据；视图只渲染快照，不保存第二份“显示状态真源”。

## 2. 数据管理优先，渲染只消费数据

- 持久化状态只写入存档/服务：`ns.db`、模块 `settings`、各 companion 的 SavedVariables。不要把本可从服务读取的数据复制进视图局部状态。
- 服务读接口必须返回只读快照或深拷贝（`ns.CopyTable` / companion 本地等价实现）。禁止直接返回内部 `db` 表、缓存表、记录引用或活动表。
- 服务写操作只能通过明确的 writer 方法；写入后递增 revision（如 `db.revision`）并让缓存失效。读接口保持无副作用。
- 列表/矩阵/卡片按“服务快照 + 列/筛选/排序描述”渲染；颜色、暗色、禁用态由数据状态决定，不在多个组件中复制同一判断。

## 3. 生命周期与状态机

- 同一类视觉行为只保留一个控制器/调度器。例如全部 item overlay 共用 `Modules/ItemOverlay.lua` 的单一防抖队列和 `BindOverlayFeature`，不得为每个 feature 再复制 `pendingToken/pendingCategories/...`。
- 功能选项变更只走一条同步路径：模块级 `OnSettingsChanged` 统一刷新；feature 的 `applyOption` 不再重复调用同一 `Sync*`。
- 事件、定时器、Hook 只能通过 `ctx:RegisterEvent / ctx:AddCleanup` 或带 generation/token 的调度器安装；停用后不得再回写 UI。
- 无法卸载的 WoW 全局 Hook/`TooltipDataProcessor` 只注册一次，并在回调入口用当前 `ctx`/active 判断守卫；不得为每个 feature 重复注册同一类型处理器。
- 面板/模型/事件帧需要明确的创建、复用、隐藏与清理路径；预览类组件离开页面时至少取消加载并隐藏面板。

## 4. 读写边界与缓存

- 读取结果的调用方不得修改返回表；如调用方需要临时加工，必须自行拷贝。
- 缓存必须与数据源 revision 或明确的 `Invalidate()` 事件绑定；同一份缓存的失效事件集中登记，不在多个功能中各自维护一套失效逻辑。
- 数据迁移只通过 `ns.Migrations:Run(db, key, callback, opts)` 注册并记录在 `db.migrations[key]`；不得再新增 `settings.migrations.*` 写入或分散的临时迁移布尔字段（读取旧字段仅用于兼容迁移）。

## 5. 表达、文案与术语

- 面向用户的描述写“结果 + 条件”，不写内部实现（例如不要写“使用统一物品实用评估”，改写“已拥有的幻化外观或收藏品显示为暗色”）。
- 一个概念只能有一个中文术语：
  - 出售给商人的价格：`出售价格`（不用“商人售价/卖价/Vendor price”混用）。
  - 账号级：`账号`（不用“账户”）。
  - 黑市拍卖行：`黑市拍卖行`（首次/设置标题不用缩略“黑市”）。
  - Collection 页面/条目：`藏品`；动作/状态：`收集` / `已收集`，不把“特殊收藏分类”与“藏品”混写。
  - 共享/账号范围英文统一用 `Account-wide`，中文统一 `账号共享`；不要英文混用 `Shared`。
- 复选框/选项名必须能独立表达含义；描述不得重复选项名或超过两句。禁止出现方向歧义（如把商人收购价写成“售价”）。
- 禁用词和术语由 `scripts/check_v2.py` 拦截；新增术语先更新 `docs/v2/TERMINOLOGY.md`。

## 6. 统一组件与视觉状态

- 标准控件使用宿主 `UI:Create*` / `UI:CreateDataTable` / `UI:CreateListView` 等组件；宿主外禁止 `CreateFrame` / `CreateFontString`（静态检查强制）。
- 非组件区域（原生图标、地图标记、Boss 头像）的置灰/恢复统一经 `UI.VisualState`（`Capture` / `Restore` / `SetDimmed` / `SetDesaturated`）；禁止在业务模块直接调用 `.SetDesaturated`（静态检查强制）。
- 专用纹理（地图图形、Boss 头像、背包皮肤）统一经 `UI:CreateTextureRegion(parent, name, layer, template, sublevel)` 创建；宿主 `UI/` 外禁止直接调用 `:CreateTexture(`（静态检查强制）。
- 暗色显示必须保存原纹理状态并在换物品、隐藏、切开关或停用时恢复；未知数据不得误判为暗色。
- 只有地图图形、模型头像、背包皮肤等确属专用绘制的场景可以手建 `Texture`，并应集中封装、写注释说明为什么不能用标准组件。
- 图标/贴图统一走 `UI.Style.icons` 注册表（`UI:GetStyleIcon` / `UI:GetStyleTexture`）：官方 Atlas 优先，自绘 TGA 仅保留在 `addons/WarbandMate/media` 并登记到 `UI/Style.lua`；禁止在 `UI/Style.lua` 外硬编码自绘媒体路径或打包客户端提取素材，详见 `docs/v2/ICON_STYLE.md`。

## 7. 防止过度设计

- 新增公共 API 必须有至少一个生产调用方和回归测试；没有消费者的多层状态/工具方法不要提前抽象。
- 同一功能的多个选项共享逻辑时先抽一个 helper/controller，禁止复制三份再分别维护。
- 超过 ~2500 行或承担多个职责的文件，下次触碰时必须按职责拆分或先把新逻辑放进新模块；不要继续把控制器、扫描器、渲染和数据解析堆在同一个文件里。
- 测试夹具优先用共享 helper；新测试至少覆盖新增的一致性规则（快照隔离、迁移键、文案/术语、暗色恢复等）。
- DataTable/矩阵文本单元格不得为每格创建独立容器 Frame：直接使用行级 FontString（可用 `UI:CreateLabel(..., { bare = true })` 延后首次布局），并按列坐标锚定图标；缓存可见性/文本/几何/样式/颜色/图标状态，避免每次绑定或复用行时重复 Show/Hide/SetPoint/SetText/样式调用，保证 `SetData` 性能预算（20ms）；高列数矩阵通过 `overscan = 0` 限制首次绑定行数。
