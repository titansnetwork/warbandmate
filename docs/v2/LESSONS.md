# WarbandMate v2 优化经验沉淀

面向后续迭代复用的经验清单，来源于原生预览、升级 HUD 与角色装备预览面板的细节优化。

## 1. UI 视觉与排版

- **同类信息统一字体样式**：同一行/同一层级的文字显式指定同一 `kind`（如底部 HUD 全部使用 `levelingText = GameFontNormal + OUTLINE`），不要依赖默认值或颜色差异来“看起来一致”。
- **中英文间距分开处理**：
  - 中文标签后不留空格：`预计升级33分钟`、`预计升级--`、`已完成4%`、`双倍98.1%`；
  - 英文保留正常词间距；
  - 间距由本地化格式串和布局参数共同控制（如 `ns.isZh` 时 `labelGap = 0`，英文默认 5 px）。
- **标签居中要同时约束容器和字体**：部位标签需设置 `SetWidth(labelWidth)`、`SetHeight(badgeHeight)`、`SetJustifyH("CENTER")` 和 `SetJustifyV("MIDDLE")`；宽度按实际字体（`label`）测量，并让文字宽度与背景徽章一致。
- **间距使用命名常量**：如 `ROW_LEVEL_GAP = 8`，同时更新文本布局、图标起始位置、空行宽度和面板宽度计算，避免只改一处。
- **避免截断**：固定宽度的长标题文字（如带“平均物品等级:”前缀的数值）容易被裁切；头部只显示装等数值，不添加前缀，面板宽度仍按实际文本测量。
- **头像/图标圆化**：
  - 使用 `TempPortraitAlphaMask` + host 创建的 MaskTexture；
  - 采用“外圈纯色遮罩 + 内圈深色遮罩 + 中间裁剪图片”的层叠结构，实现圆形边框；
  - 遮罩创建失败时保留 `pcall` 降级，不报错。
- 标点与文案细节：用户明确要求去掉的符号（如等级后的 `·`）要在数据拼接源头统一处理（`table.concat(parts, " ")`），不要在单处临时替换。
- **状态用视觉样式表达**：可用/不可用等二态信息优先通过图标饱和度、边框、文字语义色（good/muted）区分，不在副标题重复堆叠“可用/不可用”文字；避免用残缺占位符拼接（如 `kind .. " ? " .. status`）。
- **筛选默认值贴合主场景**：传送图鉴默认勾选“仅可用”，用户需要全量时再取消，减少无关项干扰。
- **长文本必须做碰撞保护**：底部左右分组布局先测量右侧固定组宽度，为左侧文本计算可用宽度并设置 `SetWidth`/不换行；同时提供短文本回退（如长 ETA 则省略括号内经验/时），避免缩短文案后仍因实际字体宽度发生遮挡。
- **安全按钮会保护祖先帧**：主窗口/标签面板一旦包含 `SecureActionButtonTemplate`（如 Teleport 卡片），战斗中直接 `Hide`/`Show`/`SetVerticalScroll` 会触发 `ADDON_ACTION_BLOCKED`。窗口显隐、切页、子页切换和刷新应在战斗中入队，监听 `PLAYER_REGEN_ENABLED` 后执行；滚动偏移写入统一走战斗安全包装。
- **头像与头部信息分工**：等级只在头像下方徽章显示，专精/职业副标题不再重复等级；头部右上角只显示平均装等数值，不加“平均物品等级:”前缀；计算面板宽度时同时纳入姓名、副标题和装等文本宽度，标题宽度扣除其占位，避免历史截断问题再次出现。
- **物品等级角标统一顶部三个位置**：角标位置只提供左上、上中、右上，避开下方的物品堆叠数量；数字使用 11 px 描边字体并内缩 3 px（小图标按尺寸降为 9/8 px、1–2 px 内缩），避免压住图标边框。颜色统一走 `UI.ItemLevel.GetColor`（升级档位色优先，回退品质色）。
- **原生与自建物品按钮共用一套角标逻辑**：`UI.ItemLevel` 解析装备限制/物品等级/颜色并同时驱动角色栏位、原生暴雪物品按钮（背包/银行/商人/拍卖行/邮件/宝库/装备选择弹窗）和 `CreateItemButton`；原生按钮状态放弱表、不写 Blizzard 帧字段，战斗中跳过刷新并在 `PLAYER_REGEN_ENABLED` 后补刷。

## 2. 交互与原生系统一致性

- 物品、玩具、坐骑、小宠物、技能、幻化、配方预览优先使用系统原生 `GameTooltip` 行为，而不是自定义名称/结构化面板。
- 原生预览按类型分发并保持回退链：
  - 物品/幻化：`SetItemByID` → `SetHyperlink`；
  - 玩具：`SetToyByItemID` → 物品回退；
  - 技能：`SetSpellByID` → 法术链接回退；
  - 坐骑：解析 `spellID` → `SetMountBySpellID` → 法术/物品回退；
  - 宠物：`SetCompanionPet(petGUID)`（无 GUID 时解析已拥有宠物）→ 物品/文字回退；
  - 配方：`SetRecipeResultItem` → 法术/物品回退。
- 原生 tooltip 的 owner 跟随与隐藏必须检查 `IsOwned`，避免相邻控件切换时旧 `OnLeave` 隐藏新悬停提示。
- 明确的自定义 `opts.tooltip` 仍可覆盖原生预览；设置说明/状态说明继续使用结构化 tooltip，二者边界不要混淆。

## 3. 组件化与架构边界

- 通用能力放在 host UI：tooltip 分发、业务按钮、集合行、配方行、装备预览面板；模块和 companion 只传数据/回调。
- companion 不复制原生 tooltip 逻辑：例如 Teleport 卡片只传入 `{ kind = ..., id = ..., name = ... }` 原生描述。
- 数据解析集中在 `UI/Data.lua`：新增字段（如宠物 journal `sourceText`/`description`）在数据层补齐，避免各视图重复读取 WoW API。
- 保持已有 getter/字段兼容（`GetItem`/`GetSpell`、`levelText`、`portraitTexture` 等），只增加新字段（`_nativeTooltip`、`levelBadge`/`itemLevelText`、`portrait.ring/bg`），减少破坏性改动。
- 不在 Blizzard 原生帧上写自定义字段；使用 host 组件或弱表保存状态。

## 4. 数据、本地化与术语

- 所有用户可见文案走 `ns.T(en, zh)` / companion `ns.L`；格式模板中的空格和标点属于本地化内容，应放在对应语言模板中。
- 中文部位名称使用完整、统一术语：`脚部`、`腕部`、`手部`、`手指`、`手指`、`饰品`、`饰品`；需要去重编号时按用户要求统一为无编号标签。
- 处理中文源码时使用 UTF-8 工具（`edit`/`write` 或 Python UTF-8 脚本），避免 PowerShell heredoc 损坏中文字符；改完检查文件字节可被 UTF-8 严格解码。
- 数值格式（百分比、装等、货币）沿用现有 formatter；原始装等数值直接显示时用 `%.1f` 并确保空值/关闭选项时输出空串。

## 5. WoW API 与运行时安全

> **新功能动手前先查阅**：权威来源、预检清单与“发现一个记录一个”的踩坑登记表见
> [`WOW_API_NOTES.md`](WOW_API_NOTES.md)。每次确认新的 WoW 机制/API 坑，都要新增
> `WOW-xxx` 条目和回归测试，不要只留一个局部 workaround。

- 可选 API 全部先检查类型并用 `pcall` 包裹；不可用或失败时走下一级回退。
- 处理可能为 secret 的值前先判断 `issecretvalue`，避免战斗中比较/算术报错。
- 不在战斗中修改受保护安全属性；不在原生 Blizzard 帧上覆写脚本，使用 `HookScript`/只读回调。
- **战斗中不给新加载的 Blizzard 帧附加覆盖层**：`ADDON_LOADED` 可能在副本战斗中因 `LoadAddOn` 触发；即便帧的 `IsProtected()` 返回 false，`CreateMoveHandle` 给其创建/锚定子帧仍可能报 `UNKNOWN() blocked`。统一在 `CreateMoveHandle` 战斗中返回 `nil`，并让 `WindowMove` 在 `InCombatLockdown()` 时延迟所有挂载/拖拽/缩放/恢复/重置操作，待 `PLAYER_REGEN_ENABLED` 再同步。
- **路标原生导航光标依赖 `showInGameNavigation` CVar**：只调用 `C_Map.SetUserWaypoint` + `C_SuperTrack.SetSuperTrackedUserWaypoint(true)` 时，若账号配置 `showInGameNavigation "0"`，世界内方向箭头/3D 路径点不会显示（只剩地图/小地图图钉，甚至看起来无任何效果）。启用路标导航功能时应临时把该 CVar 设为 `1`，并在停用/清理时恢复原值；WaypointUI 等插件也是同样做法。
- 每次改动前先读取最新运行时日志，区分“已安装版本的历史遗留日志”和“本次新增错误”；部署后要求 `/reload` 并再次检查日志。

## 6. 测试与验证

- 新增 API/布局行为时同步扩展 `tests/v2/stub.lua`：
  - 原生 tooltip 方法、调用记录、owner/isOwned、隐藏清理；
  - 布局断言需要的 `GetJustifyH/V`、MaskTexture/AddMaskTexture 等。
- 回归测试覆盖三类：
  1. **功能分发**：各业务按钮/集合行/Teleport 卡片的 native method 与参数、回退链、陈旧行清除、自定义覆盖；
  2. **视觉/布局属性**：字体对象/字号/描边一致、标签居中、间距常量、徽章显隐；
  3. **生命周期与状态**：相邻控件 owner 切换、选项关闭/恢复、空数据与禁用状态。
- 每次提交前执行：
  - `python scripts\check_v2.py`
  - `lua tests\v2\run.lua`
- 测试文案使用 UTF-8 正确编码；若终端显示乱码，用字节解码核对，不要误判文件损坏。

## 7. 交付与变更管理

- 保留工作区已有改动，不重置或覆盖无关文件；只对相关文件做最小补丁。
- 部署使用 `tools\deploy.ps1`，记录生成的备份文件名（如 `backups\AddOns-YYYYMMDD-HHMMSS.zip`）。
- 每次改动更新 `CHANGELOG.md`：记录日志检查结果、改动维度、测试结果、部署备份名与 `/reload` 提示。
- 文档同步更新 `docs/v2/COMPONENTS.md` / `CONTRACT.md` / `UI_STANDARD.md`，让后续迭代能直接复用约定。

## 8. 提交前快速检查清单

- [ ] 是否使用 host 组件，未在模块/companion 中创建原始 UI 或重复业务逻辑？
- [ ] 原生预览是否走 `UI:AttachTooltip` 的 native 分发，并有安全回退？
- [ ] tooltip/弹窗/徽章在 `OnLeave`、`OnHide`、空数据、选项关闭时是否正确隐藏和清理？
- [ ] 同类文字字体、字号、描边、对齐是否一致？
- [ ] 中文/英文的空格、标点、标签格式是否分别正确？
- [ ] 布局间距是否抽成常量并同步更新宽度/图标/命中区域计算？
- [ ] 是否覆盖了正常、回退、选项开关、相邻 owner 切换测试？
- [ ] `check_v2.py` 与 `run.lua` 是否全部通过？
- [ ] 已记录运行时日志、部署备份与 CHANGELOG？
