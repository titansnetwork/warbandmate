# WarbandMate UI 标准

本文是套件统一的视觉与布局规范：在魔兽官方 `GameFont*` 字体与原生模板基础上，
约定标题、描述、按钮、备注等文字的大小、颜色、对齐与行距。
新增界面必须遵循本标准；存量界面改版时同步迁移。代码侧令牌在
`WarbandMate/UI.lua` 的 `UI.Style`（颜色/字体表）与 `UI:MakeLabel`、
`UI:AddSectionTitle`、`UI:HighlightTabButton` 辅助函数中。

## 1. 原则

1. **原生优先、无回退**：窗口、按钮、滚动条、关闭按钮、对话框纹理一律使用暴雪模板与贴图
   （`PortraitFrameTemplate`、`PanelTabButtonTemplate`、`UIPanelButtonTemplate`、
   `UIPanelScrollFrameTemplate`、`UI-DialogBox-*`、`StaticPopup`、`GameTooltip`）。
   自绘控件仅限官方无公开模板的部分（列表行、复选框、多行编辑框），
   且必须用官方贴图与字体拼装。原生 API 直接使用，不保留回退实现；
   出问题就修原生路径本身，不要再加兜底分支。
2. **语义优先于装饰**：颜色只表达语义（小节、数值、状态、阵营），不做装饰性发挥。
3. **栅格对齐**：左右布局按 12 栅格（948px = 12×68 + 11×12 间距槽）；默认 1:1
   （6+6 列），菜单类列表+详情 1:3（3+9 列）；双列页中间沟槽 24px。
   标签左对齐、数值右对齐到固定列边、徽章（✓/✗、矩阵计数）居中。

## 2. 文字体系（字体对象 × 颜色）

字号不在代码里写像素，全部使用官方字体对象（`GameFont*`），按语义取用：

| 语义 | 字体对象 | 颜色 | 用途 |
|---|---|---|---|
| 页面标题 `pageTitle` | GameFontNormalLarge | 默认白 | 页面左上角主标题，如「总览」「角色列表」 |
| 子页标题 `subTitle` | GameFontNormal | 默认白 | 页内一级块标题（配置子页标题、同步的导入/导出块、网格标题、历史记录标题等）；禁止用于行内文字 |
| 小节标题 `sectionTitle` | GameFontNormalSmall | 金 `(0.85, 0.70, 0.35)` | 模块内小节标题（概要/专业/备注…），下方常配 1px 分隔线 |
| 表头 `columnHeader` | GameFontNormalSmall |  muted 金 `(0.75, 0.68, 0.50)` | 表格列标题（角色名/装等/金币…） |
| 正文 `body` | GameFontHighlightSmall | 默认白 | 列表次级信息、详情正文 |
| 正文强调 `bodyStrong` | GameFontHighlight | 默认白 | 行主标题（角色名、宏名） |
| 标签 `label` | GameFontNormalSmall | 浅灰 `(0.82, 0.82, 0.82)` | 统计/属性的标签列 |
| 数值 `value` | GameFontHighlightSmall | 暖白 `(1, 0.94, 0.78)` | 与标签成对的数值（装等、属性值、统计 HUD） |
| 次要 `secondary` | GameFontDisableSmall | 默认灰 | 副标题、提示、备注说明、时间/区域等弱化信息 |
| 空状态 `emptyState` | GameFontDisable | 默认灰 | 详情区无选中内容时的居中提示（唯一允许使用非 Small 的 Disable 字号的场景） |
| 编辑 `edit` | ChatFontNormal | 默认白 | 多行编辑框与只读多行文本（官方聊天字体） |

规则：

- 页面标题在 `(0, 0)`；副标题用 `secondary`，距标题 26px（`-26`）；
- 顶级页面用 `pageTitle`；Hub 子页面不重复大标题，其首个标题统一用
  `sectionTitle`（金色小字）；页内块标题用 `subTitle`（白色 Normal）；
- 小节标题金色小字 + 同宽 1px 分隔线（白 alpha 0.14），小节间距 18px（含标题行）；
- 同一列表内主标题用 `bodyStrong`、次行用 `body`/`secondary`，禁止同行混字号；
- 状态色统一：好/完成 `(0.4, 1, 0.6)`、警告 `(1, 0.82, 0.2)`、错误/失败 `(1, 0.35, 0.35)`、
  阵营蓝 `(0.35, 0.65, 1)`、阵营红 `(1, 0.35, 0.35)`（即错误色）、职业色用数据色。
  禁止再引入新的同义颜色取值；
- 大字号（`GameFontNormalLarge` 以上）只用于页面标题与浮动面板标题；
  `GameFontNormalHuge` 仅限全屏演出类提示（如钓鱼弹窗标题），常规界面禁用。

## 3. 间距与行距

| 场景 | 尺寸 |
|---|---|
| 页面标题 → 副标题 | 26px（`subtitleOffset`） |
| 小节标题 → 内容首行 | 16–20px（`sectionGap` 为小节间距基准 18px） |
| 两行列表行 | 行高 32px，行距 34px（次行在 -18px）（`listRowHeightDouble/listRowPitchDouble`） |
| 单行表格行 | 行高 24px，行距 26px（`tableRowHeight/tableRowPitch`） |
| 标签/数值行 | 行距 22px（页面统计 `statRowPitch`）、职业分布行 18px（`classRowPitch`）、HUD 16px |
| 矩阵行 | 行距 14px（`matrixRowPitch`），仅种族/职业矩阵使用 |
| 多行文本块 | `SetSpacing(2)` |
| 详情面板内边距 | 左 14px（`detailPad`），内容宽 = 面板宽 − 28px |
| 分隔线 | 1px 高、白 alpha 0.14、与内容同宽；双列页两侧留白各 ≥12px（沟槽 24px，`midGutter`） |
| 按钮组间隙 | 6–8px；主操作靠左（最重要的按钮放最左） |
| 按钮高度 | 22px（选项卡用原生模板高度） |
| 全局信息 | 角色总数/数据表版本/错误数只在主窗口底部状态栏显示一次，模块页内禁止重复 |

## 4. 对齐

- 文字标签一律左对齐；数值列右对齐到同一条列边；
- 状态徽章（✓/✗）、矩阵数字、空状态提示居中；
- 表头与列内容同对齐方式（文本列左、数值列右、状态列中）；
- 标题文本不加左右边距偏移特例，页面标题统一锚 `(0, 0)`。

## 5. 组件清单（原生 vs 自绘）

| 组件 | 结论 |
|---|---|
| 主窗口外框 | 原生 `PortraitFrameTemplate`（唯一实现，无回退） |
| 选项卡 | 原生 `PanelTabButtonTemplate`（唯一实现）；选中态用模板选中样式 + 金色标签 |
| 子选项卡 | 同上原生模板，经 `UI:CreateSubTabButton` 创建，与主选项卡样式一致 |
| 按钮 | 原生 `UIPanelButtonTemplate` |
| 下拉框 | 原生 `UIDropDownMenuTemplate`（唯一实现） |
| 滚动条 | 原生 `UIPanelScrollFrameTemplate`（全局唯一外层滚动 + 页内详情滚动） |
| 区域边框/背景 | 原生 `UI-DialogBox-Background/Border` 纹理；禁止扁平纯色大面积背景 |
| 复选框 | 自绘装配官方 CheckBox 贴图（无公开模板） |
| 列表行/表格 | 自绘帧 + 官方字体（无公开表格控件）；行底纹为半透明纯色属官方表格惯例 |
| 多行编辑框 | 自绘框体 + 对话框边框 + `ChatFontNormal`（官方单行输入模板不适用多行） |
| 弹窗/提示 | 原生 `StaticPopup` / `GameTooltip` |
| ESC 设置 | 原生垂直布局 API（`RegisterSettingsOptions` 描述符），页内小节用原生分节标题 |

## 6. 命名与文案

- 术语用魔兽官方说法：界面、角色、任务、专业、通用、启用、阵营、职业、职责；
- 页面/模块标题用短名（「钓鱼」而非「钓鱼设置」），按钮标签动词开头；
- 状态文案以动词或事实陈述为准（「已保存」「导入失败：…」），不用感叹式文案；
- 数字：装等保留 1 位小数（`316.6`），整数计数无小数，百分比保留 1 位；
  金币用 `FormatMoney` 的官方图标格式，不自拼数字。

## 7. 新页面检查清单

1. 标题/副标题/小节走 `UI:MakeLabel` 或标准字体+颜色组合；
2. 左右布局落在 12 栅格上（1:1 或 1:3，中间沟槽 24px）；
3. 列表一律用原生滚动条（懒创建行、页面级滚动），不做分页控件；
4. 子页面滚动各自独立（Hub 子页用 `SaveSubTabScroll/RestoreSubTabScroll`）；
5. 颜色只取 §2 语义色；新增颜色先加进 `UI.Style` 再使用；
6. 新控件先查 §5 原生清单，有原生模板/贴图的禁止自绘替代。

## 9. 面板职责（与模块体系的接口）

- ESC 设置面板是**持久设置面板**：只放设置项（开关/数值/枚举），
  用原生垂直布局与官方术语（通用/启用/界面/控制…），按
  `docs/MODULE_ARCHITECTURE.md` 的三层分类排序；
- 主窗口是**任务操作面板**：列表、表格、预览、动作与实时状态；
  持久开关不进主窗口，主窗口的「设置」按钮深链到对应 ESC 页；
- 判定口诀与逐模块落位矩阵见 `docs/SETTINGS_UX.md`「面板职责矩阵」，
  项目规则正文见 `AGENTS.md`「Panel responsibilities」。

## 8. 复审记录（1.5.21）

对全套件字体/颜色用法的复审结论与收紧项：

- `GameFontNormal`（无后缀）仅允许三种用途：`subTitle` 级块标题、符号字形
  （★/☆）、不可见测量字体；其余行内文字一律用 `body`/`bodyStrong`。
  Toast 标题与烹饪详情名已由 Normal 改为 `bodyStrong`；旧自绘设置面板的
  复选框标签已改为 `body`；`UI:CreateLabel` 默认字体改为 `body` 令牌。
- `GameFontDisable`（无后缀）全部出现在详情空状态提示，已正式命名为
  `emptyState` 令牌（见 §2），除此之外禁用。
- 重复出现的颜色字面量已全部改为 `UI.Style.colors` 令牌引用：小节金、
  表头哑金、标签灰、数值暖白（角色详情、总览之外的金币/商人表头、
  属性面板、钓鱼浮动面板均已接入；独立运行时保留同值回退）。
- 状态色再次统一：错误红 `(1, 0.35, 0.35)`、成功绿 `(0.4, 1, 0.6)`，
  不再引入新同义取值；新增颜色必须先在 §2 登记并加进 `UI.Style`。
