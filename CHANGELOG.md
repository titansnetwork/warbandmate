# Changelog

## 2.1.0 - 2026-12-23

### 修复 `/wm` 指令被客户端世界标记命令占用

- **Reported request**: `/wm` 与 `/wm show` 不显示主界面。
- **Root cause**: WoW 12.1.x 客户端已内置 `/wm` 作为世界标记（World Marker）命令（宏/原生动作 `/wm [@cursor] <marker>`）。插件注册 `SLASH_WARBANDMATE2 = "/wm"` 后输入被客户端命令截获，`SlashCmdList.WARBANDMATE` 不会执行，也不会留下插件错误日志；这与服务器插件目录缺失无关（已重新部署恢复 11 个插件目录）。
- **Fix (`Core/Init.lua`)**: 主命令改为 `/wbm`（长别名 `/warbandmate`），移除 `/wm` 别名；`Core/Runtime.lua`、About、Diagnostics、Prices、Chat、Vendor、Professions 及伙伴插件 LocManifest 中所有 usage/帮助文本统一改为 `/wbm`；README/开发文档同步并注明 `/wm` 与暴雪世界标记命令冲突。
- **Runtime log check (pre-edit)**: 最新快照 `2026-12-24 20:10:00`（`Logged: v2.1.0`）无 blocked/forbidden；`perf:memory` 仍活跃（host addonKB 42–94MB），另记录 `WOW-156` 与 `QUALITY_AUDIT_2026-12-24.md`。
- **Tests**: `slash commands: /wbm help, /wbm version, /wbm search work` 新增 `SLASH_WARBANDMATE2 == "/wbm"`、无 `SLASH_WARBANDMATE3` 断言；同步全部测试期望文案。`python scripts\check_v2.py` 通过（110 Lua 文件 / 11 插件目录）；`lua tests\v2\run.lua` 通过。
- **Deployment**: `tools\deploy.ps1` 已部署（backup `backups\AddOns-20261224-201243.zip`；11 个插件均为 2.1.0）。请 `/reload` 后使用 `/wbm show` 或 `/wbm` 打开主界面；`/warbandmate show` 同样可用。

### 战团角色列表行改为角色 / 等级数值+级+专精+职业 / 金币

- **Request**: 战团角色的表格按“角色、等级数值+级+空格+专精+空格+职业、金币”显示。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` 快照 `2026-12-24 19:04:21`（`Logged: v2.1.0`, Interface 120107）无 `blocked`/`forbidden`/脚本错误；仅 `perf:memory` 与一条 `perf:frame` 诊断（见上一条记录）。
- **角色列表 (`Modules/CharacterData.lua`)**: `characters` 列表行第二列改为 `CharacterRowMetaText(entry)`：`等级数值+级`（英文 `%d`，中文 `%d级`）+ 空格 + 专精名（`UI.Data.SpecName(specID)`，未知/无快照时省略）+ 空格 + 职业名（`UI.Data.ClassInfo` 本地化名称，回退 `entry.class`）。移除列表行上的 `Lv/等级`、`iLvl/物品等级` 文案；金币仍由右侧金币列显示。同步调整列表列宽（角色 108 / 等级职业 174 / 金币 118）。
- **Docs/tests**: 更新 `ARCHITECTURE.md` 与 `TERMINOLOGY.md`；`character detail edits alt groups and bank markers` 测试夹具加入 `specID=64` 并断言列表行显示 `90级 冰霜 法师`（语言自适应）、不含物品等级文案且显示金币。`python scripts\check_v2.py` 通过（110 Lua 文件 / 11 插件目录）；`lua tests\v2\run.lua` **148 passed, 0 failed**。
- **Deployment**: `tools\deploy.ps1` 已部署（backup `backups\AddOns-20261224-192405.zip`；11 个插件均为 2.1.0，`CharacterData.lua` 与安装目录一致）。请 `/reload` 后查看战团角色列表行；旧角色若无专精快照，登录一次该角色即可记录专精。

### 战团汇总分组表格补齐服务器小计/折叠按钮并修复装备矩阵对齐

- **Request**: 战团汇总下的三级页面中多个表格缺少服务器小计或展开/关闭按钮，参考账号汇总修正；以角色为列的表格不做服务器小计；修复装备矩阵中角色装备图标与列未对齐。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` 最新快照 `2026-12-24 19:04:21`（`Logged: v2.1.0`, Interface 120107）无 `blocked`/`forbidden`/脚本错误；`perf:memory` 较旧快照改善（Lua 约 181–216MB，host addonKB 42–69MB、峰值约 94MB），另见一次 `perf:frame` 595ms（`PET_JOURNAL_LIST_UPDATE:tooltip:tooltip.collections`，`workMs=0.0`）仍待后续排查。
- **装备矩阵对齐 (`UI/DataTable.lua`)**: icon-only 单元格原先以 `CENTER` 相对 `row CENTER` 加列中心 X 偏移锚定，导致图标整体右偏约半个表宽；改为相对 `row LEFT` 定位（`SetPoint("CENTER", row, "LEFT", gridX + colWidth * 0.5, 0)`），所有无文本图标列（装备槽位等）与表头列对齐，并补回归断言。
- **服务器分组/小计/折叠**:
  - `WarbandMate/Modules/Summary.lua` 的 `summary.activity` 按服务器分组，输出可折叠 `-`/`+` 服务器组头（`groupHeader.toggle`），行内沿用表尾聚合逻辑显示邮件/拍卖/金币小计，折叠时隐藏该服角色；活动搜索/筛选/右键清理均只作用于真实角色行。
  - `WarbandMate/Modules/Grids.lua` 为 `grids.equipment`、`grids.currencies`、`grids.professions`、`grids.mythicplus`、`grids.quests` 统一增加 `collapsedRealms` 状态与 `RealmGroupHeader` 辅助：组头显示 `-`/`+` 切换按钮和与表尾一致的服务器小计（装备槽位计数、货币求和/账号共享最大值、专业覆盖计数、钥石/每周最佳最大值与宝库计数、任务各分类求和）；折叠后隐藏该服角色，展开恢复。`grids.reputations` 与 `achievements.matrix` 以角色为列，保持无服务器分组/小计。
- **Docs/tests**: 同步 `ARCHITECTURE.md`、`UI_STANDARD.md`、`TERMINOLOGY.md`；更新 Summary Activity、Equipment、Currency、Professions、Mythic+、Quest 回归测试覆盖折叠/展开与服务器小计，新增装备图标列对齐断言。`python scripts\check_v2.py` 通过（110 Lua 文件 / 11 插件目录）；`lua tests\v2\run.lua` **148 passed, 0 failed**。
- **Deployment**: `tools\deploy.ps1` 已部署（backup `backups\AddOns-20261224-192125.zip`；11 个插件均为 2.1.0，`DataTable.lua`/`Summary.lua`/`Grids.lua` 与安装目录一致）。请 `/reload` 后检查战团汇总各矩阵的服务器分组/小计/折叠与装备矩阵对齐，并复查 `tools\Get-WarbandMateLog.ps1`。

### 规划收口、快照隔离与全方位实现审计（2026-12-24）

- **Request**: 收口 `ALTOHOLIC_GAP_AND_REFACTOR.md` 与 `INTEGRATION_DESIGN.md` 的全部剩余可落地规划，参考 `QUALITY_AUDIT_2026-12-22.md` 对当前实现做全方位梳理/审计。
- **Runtime log check (pre-edit/post-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` 最新快照 `2026-12-24 17:22:04`（`Logged: v2.1.0`, Interface 120107）无 `blocked`/`forbidden`/脚本错误；仅有 `perf:memory` 诊断（host addonKB 42–107MB、`suppressed=11`），实机 perf 基线待 `/reload` 后复核。
- **Tooltip 收尾 (`Modules/Tooltip.lua`, `Modules/Tooltip.lua` inventory)**: `tooltip.inventory` 新增 `listLimit`（4/8/12，默认 4）并用于角色/公会/仓库角色/炉石明细；拆出 `AddStorageItemLines` 使配方/仓库角色/炉石行不依赖 `items` 服务；图标 ID 改走 `UI.Data.ItemProfile`，资料片回退只用 `UI.Data.ExpansionName`；`tooltip.itemInfo` 文案统一为“物品等级与出售价格”；保留 `showGuildTabs` 公会按页签拆分。
- **Inventory (`WarbandMate_Inventory/Service.lua`, `Views.lua`, `Localization.lua`, `Manifest.lua`)**: 新增公会银行页签下拉筛选（全部页签/页签，可与品质筛选组合）；`GetAggregated`/`GetAggregatedList`/`Find`/`Query`/`Search`/`GetGuilds`/`GetGuildItems`/`GetGuildTabs` 返回深拷贝快照；公会 tab 元数据不再写英文 `Tab N` 回退，改由渲染时本地化；链接/名称/导出清洗走 `ItemProfile`；移除无效的 `Runtime:SetAutoScan`/`SetBagSkin`。
- **快照隔离**: `WarbandMate_Dungeon/Tracker.lua` 的 `GetCharacters()` 改为拷贝后计算 `isCurrent`，不写持久化快照；`Achievements` 新增 `PeekDB()`，getter 返回深拷贝且不创建 DB，扫描期间构建新分类表并在 `FinishScan` 替换/清理；`Professions` 的 bucket/技能/记录 getter 全部 `CopyTable`；`Ledger` 新增 `GetEntries(filter)` 深拷贝与本地化来源子标签；`Summary` 每次刷新清空 roster 缓存；`Agenda` 跳过无有效锁定的伪锁定提醒。
- **交互与状态**: `Chat` 的 `AddHistoryLine` 增加 `IsInChatLockdown()` 守卫与测试，清理无引用 `GROUP_FILTERS` 和未实现描述；`UI/Window.lua` 切换子页前关闭活动 popup/清焦点；`UI/DataTable.lua` 拖拽 `OnUpdate` 仅在 `OnDragStart` 安装、`OnDragStop` 清空；`Vendor.vendor.alerts` 默认改为 `false`；`GetMaxStack`、`Core/Collection.lua` 资料片、Ledger 物品解析统一走 `ItemProfile`/`ExpansionName`。
- **术语与文档**: 批量替换 `账号通用`/`战团共享`/`Warband Shared` 等旧表述并纳入 `scripts/check_v2.py` 禁止词；重写 9 个损坏的伙伴 TOC 头部为 UTF-8（`Leveling` 不加载废弃 `Shout.lua`）；同步 `ALTOHOLIC_GAP_AND_REFACTOR.md`、`INTEGRATION_DESIGN.md`、`ARCHITECTURE.md`（Scope boundaries/non-goals、Ledger、Tooltip）、`CONTRACT.md`、`TERMINOLOGY.md`、`UI_STANDARD.md`、`COMPONENTS.md`、`README*.md`、`MAP_NOTES_PLAN.md`、`RETRORUNS_BREAKDOWN.md`、`AGENTS.md`；新增 `docs/v2/WOW_API_NOTES.md` `WOW-155`（`GetGuildBankItemInfo` 5 返回值与 `pcall` 偏移、公会页签回退），修正 `WOW-082`/`WOW-139` 描述；新增 `docs/v2/QUALITY_AUDIT_2026-12-24.md` 全方位实现梳理/审计报告。
- **Tests**: 新增 `service getters return isolated snapshots`（Tracker/Achievements/Inventory/Professions 深拷贝与不污染存档），更新 Inventory/Tooltip/Ledger/Chat/Agenda 等关联断言。`python scripts\check_v2.py` 通过（110 Lua 文件 / 11 插件目录）；`lua tests\v2\run.lua` **148 passed, 0 failed**。
- **Deployment**: `tools\deploy.ps1` 已部署（backup `backups\AddOns-20261224-174459.zip`；11 个插件均为 2.1.0，安装目录已同步；WoW 运行中，请 `/reload` 后复查 `tools\Get-WarbandMateLog.ps1`，重点确认 `perf:memory` 与页面打开后的 `perf:list` / `perf:frame`）。

### Phase 3 continued (G-00): DataTable/list rebind and matrix first-bind cost reduction

- **Request**: continue the Altoholic gap plan with the recurring G-00 performance targets (`perf:list` matrix SetData 23–36ms, threshold 20ms).
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` snapshot 2026-12-24 16:47:12 (`Logged: v2.1.0`, file 16 min old pending `/reload`) has no blocked/forbidden/error entries; `perf:memory`, matrix `perf:list`, `dungeonInstanceList` and `perf:frame` diagnostics remain the active G-00 signal.
- **DataTable row cell cache (`UI/DataTable.lua`)**: added `UI:CreateLabel(..., { bare = true })` so pooled row labels skip redundant point/width/justify/spacing/text/style setup on creation; `RenderCell` now computes the cell spec first and caches label visibility, anchor x, width, alignment, text, style, color, and icon visibility/anchor, so unchanged cells perform no Show/Hide/SetPoint/SetWidth/SetText calls and icon+text uses the same cache path. `HideCell` and group-row binding reset the visibility/icon caches so pooled rows reused across data/group/icon/text transitions repaint correctly. Replaced per-cell string point keys with numeric anchor caches.
- **Virtual list cache (`UI/Components.lua`)**: row background updates skip `SetColorTexture` when the selected/hovered/parity state is unchanged; virtual rows re-anchor only when the bound entry index changes instead of ClearAllPoints/SetPoint on every `SetData`/scroll rebind.
- **Matrix first-bind cap (`Modules/Grids.lua`, `Modules/Achievements.lua`)**: `currencyMatrixGrid`, `reputationMatrixGrid` and `achievementMatrixGrid` opt into `overscan = 0` to reduce pooled row/label creation on first open (same pattern as `dungeonInstanceList`).
- **Tests/docs**: added `data table reuses row cells across icon text and group transitions` (covered cached text, group-row reuse/cache reset, icon cell geometry, failed-icon text fallback and geometry reset); updated `ENGINEERING_RULES.md`, `ARCHITECTURE.md`, `UI_STANDARD.md` and `CHANGELOG.md`. `python scripts\check_v2.py` passed (110 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 147/147.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261224-170957.zip`; all 11 addons at 2.1.0). Open currency/reputation/achievement matrices and confirm `perf:list` SetData timing after `/reload`, then re-check `tools\Get-WarbandMateLog.ps1`.

### Phase 3 continued (G-14): Guild bank tab breakdown in item tooltips

- **Request**: continue the Altoholic gap plan with the remaining G-14 tooltip depth, specifically the guild bank per-tab split.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` snapshot 2026-12-24 16:47:12 (`Logged: v2.1.0`, file 12 min old pending `/reload`) has no blocked/forbidden/error entries; recurring `perf:memory`, matrix `perf:list` and dungeon catalog diagnostics remain follow-up G-00 targets.
- **Inventory aggregate (`WarbandMate_Inventory/Service.lua`)**: `GetAggregated()` guild entries now carry `tabs` (`index`, `count`, optional tab `name` resolved from `guild.tabs` metadata), sorted by tab index and omitted when no tab data exists; existing `guild`/`guilds` fields stay unchanged.
- **Tooltip (`Modules/Tooltip.lua`)**: added default-off `showGuildTabs` option under `tooltip.inventory` (depends on `showGuilds`). When enabled, each guild bank line appends up to three per-tab quantities with stored tab names or localized `Tab N / 页签 N` fallback, plus a localized `+N tabs / 另有 N 个页签` overflow marker.
- **Tests/docs**: extended the inventory fixture to scan a four-tab guild bank and asserted aggregated `tabs` metadata in tab order plus tooltip hidden-by-default/option-on guild tab output including the three-tab cap and overflow marker; synced `ARCHITECTURE.md`, `UI_STANDARD.md` and `CHANGELOG.md`. `python scripts\check_v2.py` passed (110 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 146/146.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261224-170303.zip`; all 11 addons at 2.1.0). Enable Inventory Count → Show guild bank counts → Show guild bank tabs, hover an item stored in a guild bank and verify per-tab quantities; then `/reload` and re-check `tools\Get-WarbandMateLog.ps1`.

### Phase 3 continued (G-16): Agenda monthly calendar view

- **Request**: continue the Altoholic gap plan with the optional Agenda monthly calendar after the reminders view.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` snapshot 2026-12-24 16:47:12 (`Logged: v2.1.0`, file 10 min old pending `/reload`) has no blocked/forbidden/error entries; recurring `perf:memory`, matrix `perf:list` and dungeon catalog diagnostics remain follow-up G-00 targets.
- **Agenda calendar (`Modules/Agenda.lua`)**: added second view `agenda.calendar` (`Calendar / 日历`) reusing `CollectReminders(now)`. Buckets dated reminders by local `YYYY-MM-DD` via `date("*t", ts)` and counts undated reminders separately. Renders a Monday-first 42-cell month grid with reminder counts colored bad > warn > good > accent, structured day tooltips (up to 6 lines), selected-day virtual list (`agendaCalendarList`, `overscan = 0`, empty state) whose row click opens the related module, month navigation (`<`/`>` select day 1) and `今天 / Today` reset. The 260 px section bar shows the month's reminder count.
- **Tests/docs**: extended agenda view test to cover two views, current-month selection, dated/undated buckets, month count stat, selected-day list binding, empty-day state, day click, previous month and Today; synced `ARCHITECTURE.md`, `UI_STANDARD.md`, `TERMINOLOGY.md`, `ALTOHOLIC_GAP_AND_REFACTOR.md` and `CHANGELOG.md`. `python scripts\check_v2.py` passed (110 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 146/146.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261224-165831.zip`; all 11 addons at 2.1.0). Open 日程提醒 → 日历 to verify month navigation and the selected-day list, then `/reload` and re-check `tools\Get-WarbandMateLog.ps1`.

### 登录/重载时不再自动弹出 WarbandMate 主窗口

- **Request**: `/reload` 或登录时不要默认打开 WarbandMate 插件窗口，启动很卡。
- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` 最新快照 2026-12-24 16:47:12（`Logged: v2.1.0`）无 blocked/forbidden/error；仅既有 `perf:memory` 诊断。
- **Root cause**: 代码默认值虽然已是 `showOnLogin = false`，但旧存档里仍保存 `settings.showOnLogin = true`，因此 `Core/Init.lua` 在 `PLAYER_ENTERING_WORLD` 后仍会自动调用 `UI:Show()` 并在主线程构建窗口页面，造成登录卡顿。
- **Fix (`Core/Storage.lua`)**: 在 `Storage:Init` 增加一次性持久化迁移 `settings.disableLoginWindow`（走 `ns.Migrations:Run`，token 3），将旧存档的 `settings.showOnLogin` 重置为 `false`；选项仍保留在 Suite Settings 中，用户以后可手动重新启用，之后不会再被迁移覆盖。
- **Tests/docs**: 新增 `legacy showOnLogin saves are disabled once by migration`（模拟旧存档 `showOnLogin = true`，调用 `Storage:Init` 后断言变为 `false` 且迁移键记录为 3）；`python scripts\check_v2.py` 通过（110 Lua 文件 / 11 插件）；`lua tests\v2\run.lua` 146/146 通过。
- **Deployment**: `tools\deploy.ps1` 已部署（backup `backups\AddOns-20261224-165126.zip`，11 个插件 2.1.0）；安装目录 `Core/Storage.lua` 哈希与源码一致。请 `/reload` 后确认不再自动弹出主窗口（第一次重载会由迁移关闭旧的 `showOnLogin` 设置），再用 `tools\Get-WarbandMateLog.ps1` 复查日志。

### Phase 3 continued (G-14): Recipe learned-status tooltip line

- **Request**: continue the Altoholic gap plan (G-14) with recipe-item tooltip knowledge after the G-20 recipe coloring work.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` snapshot 2026-12-24 16:47:12 (`Logged: v2.1.0`) has no blocked/forbidden/error entries; recurring `perf:memory`, matrix `perf:list` and dungeon catalog diagnostics remain follow-up G-00 targets.
- **Tooltip inventory (`Modules/Tooltip.lua`)**: added default-off `showRecipeStatus` option under `tooltip.inventory`. For recipe-class items (`Enum.ItemClass.Recipe`, fallback 9), resolves `C_Item.GetItemSpell(itemID)` and queries `professions:GetRecipeKnowledge(spellID)`: known recipes show a green `Recipe status: learned (names)` / `配方状态：已学（角色）` line with up to three learners; scanned-unlearned recipes show amber `Recipe status: not learned yet` / `配方状态：尚未学习`; unscanned or non-recipe items omit the line. Works even when the item has no inventory total.
- **Tests/docs**: added `tooltip inventory shows recipe learned status from profession scans` (known/unlearned/unscanned/non-recipe states, option off behavior); synced `ARCHITECTURE.md`, `UI_STANDARD.md` and `CHANGELOG.md`. `python scripts\check_v2.py` passed (110 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 146/146.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261224-165118.zip`; all 11 addons at 2.1.0). Run `/reload` in game, enable Inventory Count and Show recipe learned status, hover recipe items sold by merchants/AH and verify known/learned/unlearned/unknown lines, then re-check `tools\Get-WarbandMateLog.ps1`.

### Phase 3 continued (G-00): Share one circular mask per boss avatar

- **Request**: continue the Altoholic gap plan (G-00) after the latest post-reload log showed `dungeonInstanceList` down to 148.56ms but still above the 20ms target, with recurring `perf:memory` spikes.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` snapshot 2026-12-24 16:47:12 (`Logged: v2.1.0`, no blocked/forbidden/error) shows `dungeonInstanceList entries=13 virtual=true rows=7 setDataMs=148.56`; also recurring `perf:memory` addonKB above 65536 and matrix `perf:list` entries.
- **Shared avatar mask (`UI/Components.lua`, `WarbandMate_Dungeon/BossAvatar.lua`)**: `UI:ApplyTextureMask` accepts `{ sharedMask = mask }` and reuses an existing `MaskTexture` via `AddMaskTexture` + `RememberTextureMask` (fallback creates a new mask if sharing fails). `BossAvatar.Create` now creates one circular mask at the 24px rim size and shares it across the concentric ring, plate and portrait layers instead of creating three masks per avatar, cutting mask/texture object creation for catalog rows, map pins and detail panels. Added `WOW-154`.
- **Tests/docs**: updated `dungeon browser, detail difficulty, lockout, loot and boss navigation` to assert `ringMask`, `backgroundMask` and `iconMask` are the same shared mask while keeping all circular crop/state assertions; synced `UI_STANDARD.md`, `WOW_API_NOTES.md` and `CHANGELOG.md`. `python scripts\check_v2.py` passed (110 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 144/144.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261224-164911.zip`; all 11 addons at 2.1.0). Run `/reload` in game, open Dungeon catalog and compare `dungeonInstanceList` `perf:list` / `perf:memory`, then re-check `tools\Get-WarbandMateLog.ps1`.

### 修复聊天消息前多出的 `all` 前缀与世界地图设置齿轮图标偏位

- **Reported requests**: (1) 聊天每条消息前多出 `all`（截图为单个 NPC 喊话/喊叫前出现 `all匹普喊道：`）；(2) 世界地图右上角我们的设置按钮齿轮图标在圆形框内位置偏了。
- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 30 -Full` 最新快照 2026-12-24 16:29:19（`Logged: v2.1.0`）无 blocked/forbidden/error；仅既有 `perf:frame`/`perf:memory` 与其他模块诊断。
- **聊天时间戳根因与修复 (`WarbandMate/Modules/Chat.lua`)**: `showTimestamps` 是格式字符串或 `none`（Blizzard `TIMESTAMP_FORMAT_*`），不是 `all`/`current` 枚举；旧实现把 scope 值 `all`/`current` 直接 `SetCVar`，聊天渲染把 `all` 当日期格式并给每条消息加字面 `all` 前缀。已移除 `chat.timestamps.mode`（显示范围）无效选项；`format` 默认改为 `%H:%M`，并新增 `NormalizeTimestampFormat` 将旧存档 `default`/`all`/`current`/空值统一映射为 `%H:%M`；停用时用 `NormalizePreviousTimestamp` 将遗留的 `all`/`current`/`default` CVar 恢复为 `none`（合法格式与 `none` 保持原值）；已在游戏内启用该特性的用户下次 `/reload` 会自动用 `%H:%M` 覆盖遗留的 `all` CVar。记录 `WOW-153`；更新 `docs/v2/INTEGRATION_DESIGN.md`。
- **世界地图设置按钮图标居中 (`WarbandMate_Dungeon/Views.lua`)**: `WarbandMateWorldMapConfigButton` 的 `_Layout` 不再用 32px 按键槽的 `TOPLEFT +(6,-6)`（背景圆盘位于 `TOPLEFT +(2,-4)`，中心在 `(14.5,-16.5)`，齿轮中心在 `(16,-16)` 导致偏右 1.5px/上 0.5px），改为 `CENTER` 对齐 `button.bg` 圆形背景中心（按压时保留 `-2` 偏移）。
- **Tests**: 更新 `chat timestamps, copy, command history, quick mode and filters` 覆盖默认 `%H:%M`、自定义 `%H:%M:%S`、旧 `default` 归一化、遗留 `all` CVar 启用修复与停用恢复 `none`，并断言无无效 mode 选项；`settings option sync, control polish and window content bounds` 改为断言 `chat.timestamps.format` 下拉与提示；`dungeon route real map art and world map filter controls with delve pins` 增加图标 `CENTER` 对齐 `controls.button.bg` 的中心断言。`python scripts\check_v2.py` 通过（110 Lua 文件 / 11 插件）；`lua tests\v2\run.lua` 144/144 通过。
- **Deployment**: `tools\deploy.ps1` 已部署（backup `backups\AddOns-20261224-164452.zip`，11 个插件 2.1.0）；安装目录 `Modules/Chat.lua` 与 `WarbandMate_Dungeon/Views.lua` 哈希与源码一致。请 `/reload` 后确认聊天不再出现 `all` 前缀（时间戳应显示为 `HH:MM`），并检查世界地图设置齿轮在圆框内居中；再复查 `tools\Get-WarbandMateLog.ps1`。

### Phase 3 continued (G-20): Vendor and auction house recipe item coloring

- **Request**: continue the Altoholic gap plan (G-20) with vendor/auction recipe coloring.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` snapshot 2026-12-24 16:29:19 (`Logged: v2.1.0`) has no blocked/forbidden/error entries; post-reload log still shows `dungeonInstanceList` improved to 582.41ms and recurring `perf:memory` diagnostics (cache bounds deployment still pending `/reload` verification).
- **Recipe knowledge API (`Modules/Professions.lua`)**: added `Professions:GetRecipeKnowledge(recipeID)` backed by a cache invalidated with recipe scans; returns `{ recipeID, name, profession, known, chars }` when the recipe appears in any scanned profession bucket (`known=true` if any character learned it, `false` if scanned only as unlearned), or `nil` when unscanned.
- **Recipe overlay (`UI/RecipeOverlay.lua`, `UI/ItemLevel.lua`, `Modules/ItemOverlay.lua`)**: new default-off feature `itemoverlay.recipe` with `showMerchant`/`showAuction` options. For item buttons classified `Enum.ItemClass.Recipe` (fallback 9), resolves `C_Item.GetItemSpell(itemID)`, queries recipe knowledge, and draws a border on a controller-owned plain annotation frame: green `good` for warband-known, amber `warn` for scanned-unlearned, no mark for unknown/non-recipe items. It never writes fields on Blizzard buttons (`ApplySurfaceBorderOverlay` runs on the annotation frame), refreshes through the shared overlay debounce scheduler for merchant/AH/Black Market/profession scan events, and restores/hides marks on option disable/feature cleanup. `ItemLevel` exposes `ConfigureRecipeOverlay`/`IsRecipeOverlayEnabled`/`GetRecipeOverlayColor`/`GetRecipeOverlayFrame`/`GetRecipeOverlayBorder`.
- **Tests/docs**: added `shop and auction recipe item borders follow warband recipe scans` (knowledge API known/unlearned/unknown, green/amber/no-mark merchant markings, Black Market mark, merchant/auction scope toggles and disable cleanup); added `WOW-152`; synced `ARCHITECTURE.md`, `UI_STANDARD.md` and `CHANGELOG.md`. `python scripts\check_v2.py` passed (110 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 144/144.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261224-163929.zip`; all 11 addons at 2.1.0). Run `/reload` in game, open a merchant or auction house with recipe items from scanned professions, verify known recipes get a green border and unscanned/local-unlearned recipes follow the documented states, then re-check `tools\Get-WarbandMateLog.ps1`.

### Phase 3 continued (G-00): Bound shared resolver caches for addon memory

- **Request**: continue the Altoholic gap plan (G-00) after post-reload logs confirmed the dungeon catalog optimization reduced `dungeonInstanceList` SetData from 1790.22ms to 582.41ms, while `perf:memory` still repeatedly exceeded the 65536 addon threshold (e.g. host `WarbandMate` 101–137MB in 16:23–16:27 samples).
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` snapshot 2026-12-24 16:29:19 (`Logged: v2.1.0`) shows no blocked/forbidden/error entries; improved `perf:list` dungeonInstanceList 582.41ms and recurring `perf:memory` diagnostics; pre-edit previous snapshot 16:11:24.
- **Bounded shared caches (`UI/Data.lua`)**: added `Data.CACHE_LIMITS` (`item 4096`, `spell 1024`, `toy 2048`, `mount 2048`, `pet 4096`, `transmog 2048`) and weak-key cache size tracking via `CacheStore`; when a cache exceeds its limit it clears and retains the triggering entry, preventing unbounded growth from item metadata, spell/toy/mount/pet/transmog lookups in long sessions. `ResetItemCache(itemID)` keeps its size counter accurate.
- **Tests/docs**: added `shared data resolver caches stay bounded` (fills item cache to limit, verifies cache hits before overflow, overflow evicts oldest and keeps triggering entry); synced `ARCHITECTURE.md` and `CHANGELOG.md`. `python scripts\check_v2.py` passed (109 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 143/143.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261224-163223.zip`; all 11 addons at 2.1.0). Run `/reload` in game, play/scan as usual, and re-check `tools\Get-WarbandMateLog.ps1` for `perf:memory` addonKB after cache cap.

### 修复路线箭头方向、首领序号圆形边框，并在区域地图（Shift+M）与小地图显示路线动画

- **Reported requests**: 附截图反馈：(1) 路线箭头方向反了/朝向不对；(2) 首领序号圆边框不正确（原生世界地图 badge 的 9-slice 圆角在 18px 下不是正圆，路线图 pin 的序号更是裸文字）；(3) 不只是世界地图，区域地图（Shift+M）与小地图也要显示路径和动画。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 30 -Full` 最新快照为 2026-12-24 16:29:19（SavedVariables，`Logged: v2.1.0`），无 blocked/forbidden/error；仅有其他模块的既有 `perf:frame`/`perf:memory` 诊断（如 `PET_JOURNAL_LIST_UPDATE:tooltip.collections`、`ITEM_DATA_LOAD_RESULT:itemoverlay`、`dungeonInstanceList`），与路线 overlay 无关。
- **箭头方向 (`WarbandMate_Dungeon/Views.lua`)**: 实测 `Texture:SetRotation` 正弧度为屏幕逆时针，而地图坐标 y 向下、TOPLEFT 偏移 y 向上；修正三处朝向公式：路线详情移动箭头 `UpdateRouteAnimation`、世界地图覆盖层静态方向箭头/移动标记、以及纹理回退线 `DrawTextureRouteLine`（地图 y-down 用 `Atan2(-dy, dx)`，TOPLEFT 偏移用 `Atan2(dy, dx)`）。所有新地图覆盖层沿用同一套公式。记录 `WOW-149` 并更正 `WOW-140` 中旋转正方向的记录。
- **首领序号圆边框 (`UI/Components.lua`, `UI/MapPins.lua`, `WarbandMate_Dungeon/Views.lua`)**: 新增 `UI:CreateCircleBadge`，用 `official.white` + `TempPortraitAlphaMask` 圆形蒙版分别绘制外圈与内圆底，文字居中带阴影，支持 `SetBadgeColors`/`SetText`；`MapPins.CreatePinBadge`（世界地图原生首领 dig 数字 badge）和路线图 `GetPin`（新增 `pin.indexBadge`，`indexLabel` 保持标签别名）统一使用；路线图 badge 固定在 pin TOPLEFT +(7,-7)，击杀状态描边改为 `bad` 红色。记录 `WOW-151`。
- **区域地图（Shift+M）路线覆盖层 (`Views.lua`)**: 抽出通用画布 overlay（`EnsureCanvasMapOverlay`/`UpdateCanvasMapOverlay`/`HideCanvasMapOverlay`）同时服务 `WorldMapFrame` 与 `BattlefieldMapFrame`/`AreaMapFrame`；区域地图通过 `GetCanvas()`/`GetMapID()`/`IsShown()` 挂载透明无鼠标子帧（无全局帧名），复用 `ResolveWorldMapRoute` 路线优先级（导航规划 > 路线详情显式路线 > 副本自动路线），绘制路线线、方向箭头、流动尾迹与移动箭头；`OnShow` 在 `InCombatLockdown()` 时跳过创建并在 `PLAYER_REGEN_ENABLED`/区域切换事件重试；`OnHide`/地图变化/设置切换实时清理或重算。
- **小地图路线覆盖层 (`Views.lua`)**: 新增 `minimapOverlay`，用 `C_Minimap.GetUiMapID()`（回退 `C_Map.GetBestMapForUnit`）读取当前地图、`C_Map.GetPlayerMapPosition`/`GetWorldPosFromMapPos` 将路线世界坐标相对玩家投影、`C_Minimap.GetViewRadius()` 缩放并按 `rotateMinimap`/`GetPlayerFacing` 旋转；使用圆形裁剪（`ClipSegmentToCircle`）避免线条溢出小地图，绘制同色描边路线、静态方向箭头与沿路径循环的移动箭头/尾迹；仅在路线存在时显示并运行 `OnUpdate`，路线/动画显示开关分别控制路线层与移动箭头。事件与路线刷新联动覆盖 `ADDON_LOADED`/登录/进入世界/区域变化/地图刷新。记录 `WOW-150`。
- **Localization**: `WarbandMate_Dungeon/Localization.lua` 更新 `WM_DG_NAV_OPT_SHOW_WORLD_ROUTE(_DESC)` 文案，说明世界地图、区域地图（Shift+M）与小地图都会显示路线与动态箭头。
- **Tests/docs**: 新增 `dungeon route overlay arrows rotate correctly and render on world zone and minimap maps`（向下箭头/动画标记 `-π/2`、向右箭头 `0`；世界地图/区域地图/小地图路线线、静态箭头、移动箭头动画前进与回绕、隐藏区域地图清理、小地图圆形裁剪/旋转、动画与路线开关分别生效），并在 `dungeon browser, detail difficulty, lockout, loot and boss navigation` 增加 `indexBadge` 圆形蒙版断言。`python scripts\check_v2.py` 通过（109 Lua 文件 / 11 插件）；`lua tests\v2\run.lua` 142/142 通过；`docs/v2/WOW_API_NOTES.md` 追加 `WOW-149`..`WOW-151`。
- **Deployment**: `tools\deploy.ps1` 已部署（backup `backups\AddOns-20261224-163026.zip`，11 个插件 2.1.0）；安装目录 `UI/Components.lua`、`UI/MapPins.lua`、`WarbandMate_Dungeon/Views.lua`、`BossAvatar.lua`、`Localization.lua` 哈希与源码一致。请 `/reload` 后检查：路线箭头沿路线方向前进、首领序号为圆形描边徽章/按钮、Shift+M 区域地图与小地图均出现路线和移动箭头，然后复查 `tools\Get-WarbandMateLog.ps1`。

### Phase 3 continued (G-00): Reduce dungeon catalog first-bind frame cost

- **Request**: continue the Altoholic gap plan (G-00 P0) after the latest runtime log still showed excessive `dungeonInstanceList` first-open time.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` snapshot 2026-12-24 16:11:24 (`Logged: v2.1.0`) has no blocked/forbidden/error entries; perf:list still records `dungeonInstanceList entries=13 virtual=true rows=11 setDataMs=1790.22` at 15:59:53 and `perf:memory` addonKB remains above 65536 (e.g. 84713 with scheduler suppressed counters).
- **UI frame cost (`UI/Components.lua`, `WarbandMate_Dungeon/BossAvatar.lua`, `WarbandMate_Dungeon/Views.lua`)**: `UI:CreatePanel` gained `opts.plain` (creates a plain `Frame` without `BackdropTemplate` and skips `ApplySurface`); `BossAvatar.Create`, `UI:CreateCircleBadge`, dungeon catalog `row.bossBar` and `EnsureBossSlot` now use plain frames, avoiding backdrop mixin/surface setup on dozens of catalog boss avatars/slots per list page. `dungeonInstanceList` uses virtual `overscan = 0` so first-open binding creates only required visible card rows. Existing circular masks, boss states, lockout badges and map-pin badge layout remain unchanged.
- **Tests/docs**: `dungeon browser, detail difficulty, lockout, loot and boss navigation` now asserts catalog boss avatar/slot/boss-bar frames have no BackdropTemplate and keeps the full avatar/lockout/pin-badge assertions; added `WOW-148`; synced `UI_STANDARD.md` and `CHANGELOG.md`. `python scripts\check_v2.py` passed (109 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 141/141.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261224-162040.zip`; all 11 addons at 2.1.0). Run `/reload` in game, open the Dungeon catalog and compare `dungeonInstanceList` `perf:list` plus `perf:memory`, then re-check `tools\Get-WarbandMateLog.ps1`.

### Phase 3 continued (G-14): Hearthstone binding tooltip from roster snapshot

- **Request**: continue the Altoholic gap plan (G-14 Tooltip depth) by exposing recorded Hearthstone bindings from roster snapshots.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 12 -Full` still shows the SavedVariables snapshot 2026-12-24 15:31:46 (`Logged: v2.1.0`) with only perf diagnostics (`perf:list` improved; `perf:memory` addonKB still above threshold, no blocked/forbidden/error); game is running and needs `/reload` to flush newer entries.
- **Tooltip inventory (`Modules/Tooltip.lua`)**: added default-off option `showHearthstones` under `tooltip.inventory`. When hovering Hearthstone item 6948, it reads `roster:GetEntries()` snapshots, counts characters with a non-empty `hearthstone` field, and appends one line with the recorded count plus up to four `Name-Realm: Binding` locations (skip characters with no binding, cap detail entries at four while keeping the count).
- **Tests/docs**: added `tooltip inventory lists hearthstone bindings from roster snapshots` (option default/off behavior, count and four-location cap, no-binding skip, disabled option omits line); synced `ARCHITECTURE.md`, `UI_STANDARD.md` and `CHANGELOG.md`. `python scripts\check_v2.py` passed (109 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 141/141.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261224-155648.zip`; all 11 addons at 2.1.0). Run `/reload` in game, enable Inventory Count and Show hearthstone bindings, hover the Hearthstone, then re-check `tools\Get-WarbandMateLog.ps1`.

### 修复仍然卡顿：后台扫描改为事件/增量驱动并修复物品缓存

- **Request**: 首次登录修复后仍反馈很卡，怀疑扫描机制有问题，要求参考其他插件。
- **Runtime log / saved-variable audit (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 30 -Full`（SavedVariables 2026-12-24 15:31:46，Logged v2.1.0，无 blocked/forbidden/error）显示仍有持续卡顿根因：① 15:29:21 `perf:frame frameMs=1994.0 lastEvent=ITEM_DATA_LOAD_RESULT workMs=0.0`（未缓存物品数据批量加载引发 2 秒帧阻塞）；② 15:29:35 `perf:collection.build totalMs=17983.0 frames=43 maxSliceMs=3.9 entries=pet:2935`（登录后历史事件在目录为空时触发全量宠物扫描，旧实现遍历 1..5000 物种 ID，约 8000 次 API 调用）；③ 15:30:20/15:30:53/15:31:11 点击子页签仍有 `achievementMatrixGrid` 24.90ms、`reputationMatrixGrid` 22.55ms、`currencyMatrixGrid` 34.78ms（已降到切换时一次性构建，不阻塞登录）。SavedVariables 里 `showOnLogin=true`、`collection.history.includeTransmog=false`、42 角色、1.1MB 主库 + 1.24MB Inventory 库。
- **扫描机制对比（参考 Syndicator/Baganator/Rarity）**: Syndicator 背包用 `BAG_UPDATE` 脏容器增量 + `C_Item.IsItemDataCachedByID` 异步补数据，货币用 `CURRENCY_DISPLAY_UPDATE` 的 currencyID 只调 `GetCurrencyInfo(currencyID)` 更新单条并在 OnUpdate 合并；Rarity 用 `C_PetJournal.GetNumPets()` + `GetPetInfoByIndex` 遍历日志而非全 ID 探测；我们此前是事件触发全量重扫、同步加载物品数据。
- **物品档案缓存 (`UI/Data.lua`)**: 修复 `_resolved` 从未写入导致缓存永远不命中的 bug（统一 `ItemProfile` 后每次渲染/扫描都重新 `GetItemInfo`/`GetItemInfoInstant`）；新增 `cachedOnly` 选项，未缓存物品不调用 `GetItemInfo` 触发加载，只用 `GetItemInfoInstant` 与容器 hyperlink 解析名称/链接，未完全解析的档案保持可重试；`EnrichRow` 在 UI 打开时用 `allowLoad=true` 懒补全。
- **收藏宠物扫描 (`Core/Collection.lua`, `Modules/Collection.lua`)**: `BuildPets` 优先用 `C_PetJournal.GetNumPets` + `GetPetInfoByIndex`（打开全部 journal 过滤、按 speciesID 去重、直接读取 owned/名称/图标/来源），保留物种区间回退；切片预算 3.5→2.5ms；`ScheduleRefresh` 在目录 `idle` 时直接返回，登录 `PET_JOURNAL_LIST_UPDATE` 不再抢占后台扫描；首次历史扫描 30→45s，事件刷新延迟 2s。记录 `WOW-145`。
- **背包/货币增量扫描 (`WarbandMate_Inventory/Service.lua`)**: 运行时 `Scan({ skipBank = not bankOpen })` 跳过未打开银行/战团银行标签；复用上次扫描元数据，`AddItem`/`FillEntry` 只在缺字段时用 `ItemProfile(cachedOnly=true, link=hyperlink)`；移除 `ITEM_DATA_LOAD_RESULT` 与 `PLAYER_REGEN_ENABLED` 触发的重扫，登录/进世界扫描 3s、`BAG_UPDATE_DELAYED` 0.8s；`CURRENCY_DISPLAY_UPDATE(currencyID)` 通过新增 `Inventory:UpdateCurrency` 只更新当前角色单条货币，未知货币才回退全量 `ScanCurrencies`；移除每次背包扫描后的全量货币扫描。记录 `WOW-146`。
- **专业/成就事件扫描 (`Modules/Professions.lua`, `Modules/Achievements.lua`)**: 专业 `ScanCurrentCharacter({ skipRecipes = true })` 串到 `ScanOpenProfession`，非交易技能事件 0.8s 合并后仅做轻量技能/专精/专注/工具扫描，只有 `TRADE_SKILL_*` 或直接无参数调用才扫描最多 600 条配方；移除重复 `PLAYER_LOGIN` 监听。成就只监听 `ACHIEVEMENT_EARNED`（2s 合并后强制刷新），`OnEnable` 延迟 1.2s，移除 `PLAYER_LOGIN`/`PLAYER_ENTERING_WORLD` 全量重扫；每帧 40→25 条、节流 5→60s。记录 `WOW-147`。
- **Tests/docs**: 新增 `collection pet scan uses journal index API and idle refresh guard`、`item profile cache avoids repeated client queries and cachedOnly defers loads`、`professions event scan skips heavy recipe queries`；扩展 `inventory restores containers, offline scans, currency, guild and shopping views` 覆盖 `skipBank` 保留银行/战团计数与 `UpdateCurrency` 单条增量；`tests/v2/stub.lua` 按 wiki 签名补齐 `C_PetJournal.GetNumPets`/`GetPetInfoByIndex`。功能测试刷新物品缓存前后清理，避免替换 `C_Item.GetItemInfo` fixture 串缓存。`python scripts\check_v2.py` 通过（109 Lua 文件 / 11 插件）；`lua tests\v2\run.lua` 140/140 通过。同步 `docs/v2/WOW_API_NOTES.md` (`WOW-145`..`WOW-147`)。
- **Deployment**: `tools\deploy.ps1` 已部署（backup `backups\AddOns-20261224-155547.zip`，11 个插件 2.1.0）；安装目录 `Data.lua`、`Collection.lua`（Core/Modules）、Inventory `Service.lua`、`Professions.lua`、`Achievements.lua` 哈希与源码一致。部署后日志仍为 15:31:46 旧快照（仅既有 perf 诊断，无 blocked/forbidden/error）；请 `/reload` 后首次登录/切换页签验证，再执行 `tools\Get-WarbandMateLog.ps1` 确认 `ITEM_DATA_LOAD_RESULT` 2 秒冻结与 18 秒宠物扫描消失。

### Phase 3 continued (G-20): Mail recipient suggestions from warband roster

- **Request**: continue the Altoholic gap plan (G-20 entry details) with mail recipient auto-completion; `/wm search` was completed in an earlier round.
- **Runtime log check (pre-edit & post-deploy)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` now shows SavedVariables snapshot 2026-12-24 15:31:46 (`Logged: v2.1.0`). Post-`/reload` perf:list improved (currencyMatrixGrid 54.85→34.78 ms, achievementMatrixGrid 43.87→24.90 ms, reputationMatrixGrid 42.83→22.55 ms; equipment no longer logged) with no blocked/forbidden/error entries; `perf:memory` still reports addonKB above 65536 (e.g. 93046 with `WarbandMate` 67407) and remains a follow-up optimization target. Post-deploy snapshot is unchanged (game running; run `/reload` to flush newer entries).
- **Mail suggestions (`Modules/AutoInteraction.lua`)**: added feature `auto.mailRecipients` (default off, group Mail). On activation/`ADDON_LOADED("Blizzard_MailFrame")`/`MAIL_SHOW` it hooks `SendMailNameEditBox` through `ctx:HookScript` (`OnTextChanged`, `OnKeyDown`, `OnEditFocusLost`, `OnHide`), suggests up to 8 deduplicated roster names from the current realm using `roster:GetEntries()` snapshots (normalized realm comparison, prefix matches first then alphabetical), hides on exact match/no match, and renders a host `UI:CreatePanel`/`UI:CreateButton` popup. Click or Up/Down + Tab/Enter completes using `SetText` + `HighlightText(0,0)` + `SetCursorPosition`; focus loss hides after a 0.12 s `HasFocus` check; `MAIL_CLOSED`, `MAIL_SEND_SUCCESS`, `OnHide` and feature cleanup hide the popup. All state lives in module-level `mailAssistState`; no Blizzard frame fields are written and no native scripts are replaced. Recorded `WOW-144`.
- **Tests/docs**: added `mail recipient suggestions complete warband character names safely` (default off, same-realm prefix/second match completion via Tab/Down+Enter, other-realm exclusion, exact match stays unchanged, disabled feature no longer completes); synced `ARCHITECTURE.md`, `UI_STANDARD.md`, `WOW_API_NOTES.md` (`WOW-144`) and `CHANGELOG.md`. `python scripts\check_v2.py` passed (109 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 137/137.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261224-153819.zip`; all 11 addons at 2.1.0). Enable “Mail Recipient Suggestions” in Auto Interaction settings, run `/reload` (or `/reload` first then enable), open the mailbox, type part of an alt name on the same realm and pick a suggestion, then re-check `tools\Get-WarbandMateLog.ps1`.

### Reduce first-login freeze: lazy subtabs, deferred login work and deduped snapshots

- **Request**: first login is very laggy; investigate and fix the startup/login path.
- **Runtime log / saved-variable audit**: `tools\Get-WarbandMateLog.ps1` snapshot (23:54:25, `Logged: v2.1.0`) shows no errors/blocked/forbidden, but same-second `perf:list` entries from `Init.lua:322 ns.UI:Show()` (currencyMatrixGrid 54.85ms, equipmentMatrixGrid 23.39ms, achievementMatrixGrid 43.87ms, reputationMatrixGrid 42.83ms) prove the active grouped page was eagerly creating every subview at login. Saved variables also show `showOnLogin = true` (window opens inside `PLAYER_LOGIN`), `debug = true`, 42-character roster and 1.2MB Inventory DB (per-char item scans), while the earlier `perf:collection.build` took 22s/41 frames.
- **Lazy subtab build (`UI/Window.lua`)**: `BuildGroupPanel`/`BuildModulePanel` now create lightweight placeholder frames for every subtab (keeping `_subtabKeys`/`_subtabFrames` intact) and defer `view.create` / `Settings:RenderModules`/`RenderModule` until the subtab is first shown via `ShowModuleSubtab`/`RefreshModuleSubtab` (`BuildSubtabEntry` guard); opening the window now builds only the active subtab instead of every matrix grid and settings page.
- **Login deferral/coalescing**: `Core/Init.lua` no longer calls `UI:Show()` inside `PLAYER_LOGIN`; it waits for `PLAYER_ENTERING_WORLD` then defers 1s (with 4s fallback) so the loading screen/first world frame stay responsive. `Modules/CharacterData.lua` defers the login snapshot 1s, removes the redundant `PLAYER_LOGIN` scanner listener (which `Runtime:DispatchEvent` fired immediately after `OnEnable`), coalesces same-character `PLAYER_ENTERING_WORLD`/zone events within 3s, and removes the duplicate Gold `OnEnable` snapshot (`RecordCharacterSnapshot` already writes gold/ledger). Background Collection history scan delayed 15s→30s and slice budget 4ms→3ms; Inventory auto scan delayed 0.2/0.5s→2s (including login currency scan); Achievements chunk 80→40 per frame. Recorded `WOW-143`.
- **Tests/docs**: `window opens first module and switches to settings` now asserts exactly one subtab is eagerly built after opening the first module while all module views/settings still build and refresh on demand; synced `docs/v2/WOW_API_NOTES.md` (`WOW-143`). `python scripts\check_v2.py` passed (109 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 136/136.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups/AddOns-20261224-151133.zip`; all 11 addons at 2.1.0; installed hashes for `Init.lua`, `Window.lua`, `CharacterData.lua`, `Collection.lua` host/core, `Achievements.lua`, Inventory `Manifest.lua`/`Service.lua` match source). Post-deploy log check still shows the old 23:54:25 snapshot (only perf diagnostics, no errors); run `/reload` or restart and verify first login is smooth, then re-check `tools\Get-WarbandMateLog.ps1`.

### Phase 3 continued: Inventory search expansion filter, color modes and expansion detail

- **Request**: continue the Altoholic gap plan (G-05) by upgrading `inventory.search` with expansion filtering, character/realm result coloring and expansion source details.
- **Runtime log check (pre-edit & post-deploy)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` / `-Last 4 -Full` still reports the SavedVariables snapshot 2026-12-23 23:54:25 (`Logged: v2.1.0`, `perf:list`/`perf:memory` diagnostics only, no `blocked`/`forbidden`/error records; client is running and `/reload` is needed to flush newer entries).
- **Inventory metadata (`WarbandMate_Inventory/Service.lua`)**: item metadata now carries `expansionID` from `UI.Data.ItemProfile` into per-character entries and aggregated rows (`FillEntry`, `CopyEntryMetadata`, `EnsureRow`, `EnrichRow`); `Inventory:Query` accepts `expansionID` (ignoring negative/`nil`). Scan identity now fills `classFile`/`classID` from `UnitClass("player")` when the host character snapshot is missing them, so class-colored results work for newly scanned characters.
- **Search view (`WarbandMate_Inventory/Views.lua`, `Localization.lua`)**: added a third filter row with an Expansion dropdown (`Any` / -1 plus expansions 0–12 labelled through `UI.Data.ExpansionName`, fallback `Expansion #%d`), default-off Character colors and Realm colors checkboxes, and reset support for all three. Item result name colors use holder class color for single-character results, a stable realm palette color for single-realm results, and fall back to quality color otherwise; detail panel adds the localized `Expansion: %s` line. Added EN/ZH strings for controls, tooltips and fallback labels.
- **Tests/docs**: extended `inventory restores containers, offline scans, currency, guild and shopping views` with item expansion metadata, `Query({ expansionID = ... })` assertions, view expansion filter counts, single/multi-character and single-realm color assertions, expansion detail text and reset behavior; synced `ARCHITECTURE.md`, `UI_STANDARD.md`, `CHANGELOG.md`. `python scripts\check_v2.py` passed (109 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 136/136.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261224-150829.zip`; all 11 addons at 2.1.0). Run `/reload` in game, open Inventory Search to verify Expansion filtering, Character/Realm color toggles and the Expansion detail line, then re-check `tools\Get-WarbandMateLog.ps1`.

### Phase 3 continued: Summary skills/currencies/misc profiles and maintenance actions

- **Request**: continue the Altoholic gap plan (G-03/G-23) with remaining Summary profiles/filters and a unified maintenance entry for roster refresh and activity cache cleanup.
- **Runtime log check (pre-edit & post-deploy)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` / `-Last 8 -Full` still shows the SavedVariables snapshot 2026-12-23 23:54:25 (`Logged: v2.1.0`, `perf:list`/`perf:memory`/`perf:collection` diagnostics only, no `blocked`/`forbidden`/error records; client is running and needs `/reload` to flush newer entries). Earlier DataTable optimization remains pending in-game verification after `/reload`.
- **Summary profiles (`Modules/Summary.lua`)**:
  - Added **Skills / 专业技能**: dynamic columns for ProfessionDefinitions via `professions:GetSkillEntries(profId, currentExpansionKey())`, formatting `skill/maxSkill` (`·` when missing), maxed skills good-colored, sorting by current skill; data is collected only when the Skills profile or profession filter is active.
  - Added **Currencies / 货币**: dynamic per-currency columns from `items:GetCurrencies()` and `items:GetCharacterCurrencies(key)` snapshots, account-wide currencies accent-colored with footer max aggregation, per-character currencies use sum aggregation, missing entries show `·` and zero values muted.
  - Added **Misc & Notes / 杂项与备注**: notes, alt groups, bank markers and favorite columns using roster snapshot fields.
  - Added Summary filters for **Profession / 专业** (any selected learned profession) and **Notes / 备注** (characters with notes); search now also matches notes and alt/bank tags. Profile column resolution supports dynamic `getColumns(state)` definitions and colorizer callbacks.
- **Unified maintenance (`Modules/SuiteSettings.lua`)**: added a Maintenance header/info and two actions: **Refresh Character Snapshot** (`roster:Refresh({ source = "settings", forceGold = true })`) and **Clear Activity Cache** (danger confirmation dialog, calls `items:ClearActivity()`), both triggering `RequestRefresh`.
- **Tests/docs**: extended `summary equipment profile and tag filters consume roster snapshots` to cover Skills formatter/colorizer/profession filters, Currencies columns/footer sum+max and Misc columns/notes filter; added `suite settings maintenance actions refresh roster and clear activity cache`; synced `docs/v2/ARCHITECTURE.md` and `CHANGELOG.md`. `python scripts\check_v2.py` passed (109 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 136/136.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261224-145545.zip`; all 11 addons at 2.1.0). Run `/reload` in game, check Summary Skills/Currencies/Misc profiles and profession/notes filters, try Settings maintenance actions, and re-check `tools\Get-WarbandMateLog.ps1`.

### Place world map settings button third after Blizzard buttons with left/right-click actions

- **Request**: on the world map top-right corner, Blizzard has two default buttons (filter/tracking options and map pin); place our button in order as the third button and support left-click expand/collapse, right-click enable/disable, referencing HandyNotes_MapNotes.
- **Runtime log check (pre-edit & post-deploy)**: `tools\Get-WarbandMateLog.ps1` shows the SavedVariables snapshot 2026-12-23 23:54:25 (`Logged: v2.1.0`), only existing `perf:list`/`perf:memory` diagnostics and no `blocked`/`forbidden`/error records (snapshot predates today's changes; `/reload` needed to flush newer entries).
- **Native layout (`WarbandMate_Dungeon/Views.lua`)**: replaced the hard-coded 26 px ghost button at `(-50,-12)` with a 32 px native-style map button using `UI:CreateButton` + `UI:CreateTextureRegion` and registered official `minimapBackground`/`minimapBorder`/`minimapHighlight`/`optionsButton` icons. `worldMapControls.UpdatePosition` scans visible Button rects from `WorldMapFrame`, canvas (`GetCanvasContainer` with `GetCanvas` fallback), `BorderFrame` and `overlayFrames` (HandyNotes_MapNotes approach) using `GetRect`/`GetEffectiveScale`, and places the button in the next free 32 px vertical slot from `TOPRIGHT` (x `-4`; official two buttons occupy `-2` and `-34`, ours lands at `-66` third). Dynamic refresh via `OnShow`, canvas `OnSizeChanged`, `hooksecurefunc(WorldMapFrame,"OnMapChanged")` and a 0.5 s button `OnUpdate`; anchor cache stays in module tables/weak-key tables rather than Blizzard frames.
- **Interaction/tooltip/localization**: button registers `LeftButtonUp` and `RightButtonUp`. Left-click toggles menu expansion/collapse; right-click toggles the `dungeon.worldMap` master enable state (collapsing the menu) while keeping the button visible/clickable, dimming/restoring icon, background and border. Added EN/ZH tooltip hint and current state lines for the button actions. Recorded `WOW-142`.
- **Tests/docs**: updated `dungeon route real map art and world map filter controls with delve pins` with two official button rect fixtures asserting third-slot `TOPRIGHT (-4,-66)`, 32 px native textures, both click registrations, left-click expand/collapse, right-click disable/enable and icon dimming/restoration, plus a third-party button occupying slot three pushing ours to slot four and returning it when hidden; synced `docs/v2/WOW_API_NOTES.md` (`WOW-142`). `python scripts\check_v2.py` passed (109 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 135/135.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups/AddOns-20261224-132801.zip`; all 11 addons at 2.1.0; installed `Views.lua` and `Localization.lua` hashes match source). Run `/reload` in game, open the world map to verify the third button below Blizzard's two defaults, left-click menu toggle and right-click enable/disable, then re-check `tools\Get-WarbandMateLog.ps1`.

### Phase 3 continued: Summary bag usage/level filters and storage-character tooltip

- **Request**: continue the Altoholic plan with remaining Summary profiles/filters (G-03) and Tooltip depth (G-14): Bag Usage profile, level band filter and storage-character lines using the new bank marker tags.
- **Runtime log check (pre-edit)**: latest snapshot remains 2026-12-23 23:54:25 (`perf:list`/`perf:memory` diagnostics, no blocked/forbidden/error); earlier DataTable optimization is pending in-game verification.
- **Inventory usage API (`WarbandMate_Inventory/Service.lua`)**: added `GetCharacterUsage(key)` returning a compact snapshot (`itemTypes/total/bags/bank/warband/reagent/equipped/mail/auctions/guild/void/currencies`), cached per character stamp (`updatedAt/itemCount/revision/lastScan`) and deep-copied; avoids copying full item maps for Summary.
- **Summary (`Modules/Summary.lua`)**: added `Bag Usage` profile with count columns sourced from `GetCharacterUsage`; added `Level Range` filter bands (`Max level`, near-max, mid, below) computed from current cap; `BuildViewRows` attaches cached usage only for matched entries.
- **Tooltip (`Modules/Tooltip.lua`)**: `tooltip.inventory` adds default-off `showBankAlts` option; when enabled lists up to four roster characters with non-empty `bankTypes` tags and their markers under the inventory line (`仓库角色：Name [bank, guild]`), read from `roster:GetEntries()` snapshot.
- **Tests/docs**: added `tooltip inventory lists tagged storage characters`; extended `summary equipment profile and tag filters consume roster snapshots` for Bag Usage profile and max/near level bands; synced `ARCHITECTURE.md`, `CHANGELOG.md`. `python scripts\check_v2.py` passed (109 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 135/135.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261224-131822.zip`; all 11 addons at 2.1.0). Run `/reload` in game to verify Summary Bag Usage/level filters, Character tag tooltips and matrix performance, then re-check `tools\Get-WarbandMateLog.ps1`.

### Phase 3 continued: Summary equipment profile, tag filters and character tag editor

- **Request**: continue the Altoholic gap plan (G-03/G-04/Summary profile): expose Alt group/bank marker tags in UI and extend Summary profiles/filters.
- **Runtime log check (pre-edit)**: latest snapshot remains 2026-12-23 23:54:25 (`perf:list`/`perf:memory` diagnostics, no blocked/forbidden/error); DataTable optimization was deployed earlier in this iteration and will be validated after `/reload`.
- **Characters detail (`Modules/CharacterData.lua`)**: added comma-separated Alt groups and Bank markers inputs plus Save Tags button; `SaveTags` splits `,`/`，`, trims tokens and writes through `roster:SetAltGroups` / `SetBankTypes`; selecting a character fills sorted tags and disabling/hiding clears editors.
- **Summary (`Modules/Summary.lua`)**: added `Equipment` profile with Head/Chest/Legs/Main Hand columns resolved through `UI.Data.ItemProfile`; account filters now include Realm, Alt Group and Bank Marker multi-select groups using roster tag snapshots (`EntryMatches` intersects tags; options aggregate current entries/selected values; Bank Marker exposes localized character/guild/warband/mail/auction/void presets plus custom tags).
- **Tests/docs**: added `summary equipment profile and tag filters consume roster snapshots` and `character detail edits alt groups and bank markers`; synced `ARCHITECTURE.md` and `CHANGELOG.md`. `python scripts\check_v2.py` passed (109 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 134/134.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261224-131104.zip`; all 11 addons at 2.1.0). Run `/reload` in game to test Character Details tag editing, Summary Equipment view and Realm/Alt/Bank filters, then re-check `tools\Get-WarbandMateLog.ps1`.

### Phase 3 continued (G-00): optimize DataTable matrix cell rendering

- **Request**: continue the Altoholic plan with the G-00 P0 performance items recorded in the fresh runtime log: `currencyMatrixGrid` 54.85ms, `achievementMatrixGrid` 43.87ms, `reputationMatrixGrid` 42.83ms, `equipmentMatrixGrid` 23.39ms (`perf:list` threshold 20ms).
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 12 -Full` (SavedVariables snapshot 2026-12-23 23:54:25, `Logged: v2.1.0`) showed those perf:list entries plus `perf:memory` addonKB 67488/65536 and no `blocked`/`forbidden`/error records.
- **DataTable optimization (`UI/DataTable.lua`)**: removed the per-text-cell wrapper panel/frame; every text cell is now one `FontString` created directly on the pooled row, and icons anchor directly to the row at `column._gridX` offsets. Cell label geometry, width, alignment, text, style kind and color key are cached and only reapplied when changed; group aggregate cells use the same direct labels; cell hiding hides label+icons only. This cuts hundreds of live frames/widgets from matrix pages and removes repeated layout/style calls during virtual row rebinding.
- **Tests/docs**: extended `business data table supports min max width alignment footer and horizontal scroll` to assert direct row labels (no wrapper holder); synced `COMPONENTS.md`, `ENGINEERING_RULES.md`, and `CHANGELOG.md`. `python scripts\check_v2.py` passed (109 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 132/132.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261224-125752.zip`; all 11 addons at 2.1.0). Post-deploy log snapshot remains 2026-12-23 23:54:25 (pre-optimization entries); run `/reload` in game, reopen the currency/equipment/achievement/reputation grids, and re-check `tools\Get-WarbandMateLog.ps1` to verify `perf:list`/memory improvements and no new blocked/forbidden/error entries.

### Unify icon registry and enforce official-atlas-first texture style

- **Request**: full-repo icon/texture audit; establish a unified icon registry and style checklist; encode the "official Atlas first + minimal custom TGA" rule in `UI/Style.lua`, related docs and static checks.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 10 -Full` (SavedVariables snapshot 2026-12-23 21:59:04, `Logged: v2.1.0`) showed only pre-existing perf diagnostics and no `blocked`/`forbidden`/error records. **Post-deploy** 23:54:25 snapshot (`Logged: v2.1.0`) shows only `perf:list`/`perf:memory` diagnostics and no errors.
- **Icon registry (`WarbandMate/UI/Style.lua`)**: added `UI.Style.icons` with categories `brand` (3), `glyph` (7), `status` (6), `marker` (7), `official` (24 shared default/fallback entries) and `UI.Style.iconPolicy` (`strategy = "official-atlas-first-plus-minimal-custom-tga"`, `officialAtlasFirst = true`, `bundleExtractedBlizzardAssets = false`, `previewDir = "assets"`, category roles); added `UI:GetStyleIcon(name)` (nested lookup, `C_Texture.GetAtlasInfo` validation + declared fallback, returns an isolated normalized spec copy) and `UI:GetStyleTexture(name)`.
- **Full-repo audit and centralization**: centralized every custom media lookup from `UI/Components.lua`, `UI/CollectionStatus.lua`, `UI/Window.lua`, `UI/DataTable.lua`, `Modules/Summary.lua`, `Modules/SuiteSetup.lua`, `Settings/Renderer.lua`, `WarbandMate_Dungeon/{Views,BossAvatar,Navigation,Delves}.lua` and `WarbandMate_Waypoint/Views.lua` into `Style.icons` / `Style.surfaceAssets` / `Style.artwork`; removed unreferenced legacy `addons/WarbandMate/media/ui_corner_fade.tga`; audited 43 remaining host TGA files (all registered in `UI/Style.lua`, no companion media folders), 0 custom media path literals outside `UI/Style.lua`, and no bundled extracted Blizzard art. Added `docs/v2/ICON_STYLE.md` (audit table, registry API, naming/format/color/size/preview checklist, official reference sources) and linked it from `UI_STANDARD.md`, `COMPONENTS.md` and `ENGINEERING_RULES.md`.
- **Static checks/tests**: `scripts/check_v2.py` gained `check_icon_style()` enforcing policy markers, every media TGA registration in `UI/Style.lua`, no art binaries outside host `media/`, and no custom media paths outside `UI/Style.lua`; added test `icon registry exposes official atlas fallback and custom texture policy` covering policy flags/categories, registered custom files, isolated lookups and Atlas available/fallback resolution. `python scripts\check_v2.py` passed (109 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 132/132.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups/AddOns-20261223-235417.zip`; all 11 addons at 2.1.0; installed `UI/Style.lua` and `WarbandMate_Dungeon/Views.lua` hashes match source; legacy `ui_corner_fade.tga` removed from installed media). Run `/reload` in game to load the new registry and re-check `tools\Get-WarbandMateLog.ps1`.

### Phase 3 continued: roster character tag data (Alt groups and bank markers)

- **Request**: continue the Altoholic gap plan (G-04/Phase 0): add compact Alt group and bank-marker data/API on the roster snapshot before building UI filters/menus.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` now shows a fresh SavedVariables snapshot `2026-12-23 23:53:08` (`Logged: v2.1.0`) with only `perf:memory` diagnostics and no `blocked`/`forbidden`/error records.
- **Data/API (`Modules/CharacterData.lua`)**: `BuildCharacterEntries` now copies `char.altGroups` and `char.bankTypes` into roster entries. `roster` service adds `GetAltGroups(key)`, `SetAltGroups(key, list)`, `GetBankTypes(key)` and `SetBankTypes(key, list)`: inputs are trimmed, de-duplicated, sorted, capped at 12 tags of max 32 chars, stored on `db.characters[key]` with `tagsUpdatedAt`, bump `db.revision`, and getters/entries return copies (caller mutation cannot modify stored tags). Empty lists clear the field.
- **Tests/docs**: added `roster stores character alt groups and bank markers as snapshots` (normalization/sorting, snapshot isolation, revision bump, entry exposure, clear behavior); synced `ARCHITECTURE.md` and `CHANGELOG.md`. `python scripts\check_v2.py` passed (109 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 132/132.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-235442.zip`; all 11 addons at 2.1.0). Post-deploy log check shows fresh SavedVariables snapshot `2026-12-23 23:54:25` (`Logged: v2.1.0`) with no `blocked`/`forbidden`/error records; it records `perf:memory` (addonKB 67488 / threshold 65536) and `perf:list` warnings (`currencyMatrixGrid` 54.85ms, `achievementMatrixGrid` 43.87ms, `reputationMatrixGrid` 42.83ms, `equipmentMatrixGrid` 23.39ms) to address next under G-00. Run `/reload` in game to apply the latest build and re-check `tools\Get-WarbandMateLog.ps1`.

### Phase 3 continued: remove hidden weekly module and own roster scanning in characters

- **Request**: continue the Altoholic gap plan (G-21 tech debt): move roster snapshot scanning into the normal characters data module and remove the hidden legacy `weekly` page/module.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 21:59:04, `Logged: v2.1.0`) showed only pre-existing perf diagnostics and no `blocked`/`forbidden`/error records.
- **Roster scanner ownership (`Modules/CharacterData.lua`)**: moved `RegisterScannerEvents` / `RecordCharacterSnapshot` login/bootstrap and `UnregisterScannerEvents` lifecycle from the hidden `weekly` module to the visible `characters` module (`OnEnable`/`OnDisable`); removed the hidden `weekly` module definition, its legacy `BuildWeeklyView`, and unused weekly merge helpers. Existing `db.weekly` snapshot compatibility data remains populated but no hidden module/command exists.
- **Tests**: updated module manifest expectations and replaced `hidden legacy modules still enable background scanners...` with `roster scanner runs through characters module without hidden weekly page` asserting `weekly` module/command are gone and `characters` owns scanner lifecycle; removed hidden weekly from roster view render loop.
- **Docs/checks/deploy**: `python scripts\check_v2.py` passed (109 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 130/130; updated `ARCHITECTURE.md` and `CHANGELOG.md`; deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-235130.zip`; all 11 addons at 2.1.0); post-deploy log check still shows the 21:59:04 SavedVariables snapshot with only pre-existing perf diagnostics and no `blocked`/`forbidden`/error.

### Phase 3 continued: split utility overlay controller and unify raw texture factory

- **Request**: continue the previous architecture roadmap after rule enforcement: break remaining responsibility/component inconsistencies without changing feature IDs or behavior.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 21:59:04, `Logged: v2.1.0`) showed only pre-existing perf diagnostics and no `blocked`/`forbidden`/error records.
- **Utility overlay split (`UI/ItemUtilityOverlay.lua`, `UI/ItemLevel.lua`)**: moved utility active/options state, icon texture discovery, duplicate evaluation, `VisualState` capture/restore and `Configure/Apply/Restore/RestoreAll/IsEnabled/IsDimmed` into a focused controller loaded before `Components`; `ItemLevel` keeps scanner lifecycle and delegates `ConfigureUtilityOverlay`/`UpdateTrackedItemButton` to the controller. `ItemLevel.IsUtilityOverlayEnabled`/`IsUtilityDimmed` remain compatible wrappers.
- **Unified raw texture factory (`UI/VisualState.lua`, companion modules)**: added `UI:CreateTextureRegion(parent, name, layer, template, sublevel)` and migrated all specialized companion textures (`WarbandMate_Dungeon/BossAvatar.lua`, `LootView.lua`, `Views.lua`, `WarbandMate_Inventory/BagSkin.lua`) to it. Extended `scripts/check_v2.py` to forbid direct `:CreateTexture(` outside host `UI/` alongside the existing `SetDesaturated`/`GetMoneyString`/migration checks.
- **Docs**: updated `docs/v2/ENGINEERING_RULES.md`, `AGENTS.md`, `ARCHITECTURE.md` and `COMPONENTS.md` (`UI.ItemUtilityOverlay`, texture factory exception path).
- **Checks/deployment**: `python scripts\check_v2.py` passed (109 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 130/130; deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-234720.zip`; all 11 addons at 2.1.0); post-deploy log check still shows the 21:59:04 SavedVariables snapshot with only pre-existing perf diagnostics and no `blocked`/`forbidden`/error.

### Phase 3: Single-source data, lifecycle, read/write boundaries and rule enforcement

- **Request**: codify the audit findings into rules so they cannot regress, then implement all suggested fixes: single-source data, data-driven rendering, lifecycle cleanup, read-only service boundaries/revisions, terminology/copy cleanup, unified money/item/visual helpers and migration bookkeeping.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 21:59:04, `Logged: v2.1.0`) showed only pre-existing perf diagnostics and no `blocked`/`forbidden`/error records.
- **Rules/static enforcement (`docs/v2/ENGINEERING_RULES.md`, `AGENTS.md`, `docs/v2/CONTRACT.md`, `ARCHITECTURE.md`, `COMPONENTS.md`, `UI_STANDARD.md`, `TERMINOLOGY.md`, `WOW_API_NOTES.md` `WOW-141`)**: documented single-source, data-driven rendering, snapshot getters/revision, overlay single-controller lifecycle, migration registry, outcome copy/terminology, component/visual helpers and simplicity limits. Extended `scripts/check_v2.py` with `check_consistency_rules`: `GetMoneyString` only in `UI/Data.lua`, direct `.SetDesaturated` only in host `UI/` (through `UI.VisualState`), `settings.migrations.*` writes forbidden, and forbidden copy `账户汇总`/`商人售价`.
- **Single-source item money/expansion**: added `UI/Data.ItemProfile` + `ResetItemCache` + `Data.ExpansionName`; `Data.Item` now consumes the profile. Routed `UI/CollectionStatus.lua`, `Modules/Tooltip.lua`, `Modules/Vendor.lua`, `Modules/Professions.lua`, `Modules/Grids.lua`, `Modules/InterfaceConfig.lua` and `WarbandMate_Inventory/Service.lua` through the shared profile; removed duplicate money implementations from `Core/Prices.lua`, `Modules/Vendor.lua`, `Summary.lua`, `Tooltip.lua`, `CharacterData.lua`, `Loot.lua`, `WarbandMate_Dungeon/Tracker.lua`, `WarbandMate_Inventory/Views.lua` (all delegate to `UI:FormatMoney`).
- **Data-driven/read-write boundaries**: added `ns.CopyTable` in `Core/Init.lua`; `RosterService` (`CharacterData.lua`), `VendorService.GetRestockList`, `LedgerService` getters, `Professions:GetRecipeEntries` and Inventory getters (`GetCharacter/GetCharacterCurrencies/GetCharacterActivity/GetActivities/GetCharacters/GetCurrencies/GetCurrencySummary/GetDB`) now return snapshots; added `db.revision` / `Inventory:GetRevision()` and `RosterService:GetRevision()`. Added `Inventory:AdjustShoppingTarget` / `SetShoppingTarget` with `AddShoppingItem` kept as a compatibility alias and updated callers.
- **Lifecycle/migrations/visual state**: `Modules/ItemOverlay.lua` now uses one shared debounce queue, one `BindOverlayFeature`/activeCtx table and one `OnSettingsChanged` sync path (feature `applyOption` no longer double-syncs), and `itemoverlay.utility` copy/group/labels were corrected to owned appearance/collectible duplicates + Black Market Auction House. Added `Core/Migrations.lua` (`ns.Migrations:Run/HasRun/List`) and moved diagnostics/ItemOverlay/Collection/InfoBar/reputation migrations to `db.migrations` keys (legacy fields remain readable); removed Preview legacy setting fallback. Added `UI/VisualState.lua` (`Capture/Restore/SetDimmed/SetDesaturated`) and routed `UI/ItemLevel.lua` utility dim + `WarbandMate_Dungeon/BossAvatar.lua`/`Views.lua` through it. Simplified `UI/ItemUtility.lua` to `Evaluate` + `ShouldDim` (removed unused helper layer/professions lookup).
- **Copy/terminology**: unified `出售价格` (Tooltip/Inventory detail), `账号汇总` (Summary), `账号共享/Account-wide` (reputation matrix), `黑市拍卖行`, `藏品/收集` guidance; item overlay module title/description now cover item level, collection reminders and duplicate dimming.
- **Tests/docs**: added `shared data profile tooltip copy and read-only snapshots prevent drift` (profile fields/Data.Item reuse, Vendor/roster snapshot isolation, migration registry list, compact tooltip `物品等级 325 · 出售价格` without `商人售价`); updated docs and changelog. `python scripts\check_v2.py` passed (108 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 130/130.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-233956.zip`; all 11 addons at 2.1.0). Post-deploy log check still shows SavedVariables snapshot 2026-12-23 21:59:04 (`Logged: v2.1.0`) with only pre-existing perf diagnostics and no `blocked`/`forbidden`/error; run `/reload` in game to load the latest build and re-check `tools\Get-WarbandMateLog.ps1`.

### Refine dungeon route lines and navigation arrow animation

- **Request**: widen dungeon map route lines appropriately (not thinner), make route colors more distinct, and replace the moving light dot with a navigation arrow icon like the map navigation marker.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 21:59:04, `Logged: v2.1.0`) showed only pre-existing `perf:memory`/`perf:frame`/`perf:list` diagnostics and no `blocked`/`forbidden`/error records.
- **Route line style (`WarbandMate_Dungeon/Views.lua`, `Navigation.lua`)**: set route widths to 2.4px base (3px active, 1.8px dimmed/killed) with a 1.6px dark outline (alpha 0.62) so colored routes stay clearly visible on detailed map art without dominating it; added a 12-color high-saturation per-boss/step palette (covers 10-boss routes with every boss distinct and no repeats within 12; bosses 13+ use a golden-angle hue/value fallback) used on both the detail map and world map overlay, keeping non-focus steps colored (alpha 0.72) instead of gray and showing killed steps in muted gray; active navigation route legs use the vivid cyan color at 2px.
- **Navigation arrow animation (`addons/WarbandMate/media/route_nav_arrow.tga`, `Views.lua`)**: added a generated 64x64 32-bit TGA GPS-style arrow with white fill and dark outline (transparent corners, pointing right). The detail-map and world-map animation markers now use this arrow with normal alpha blending (instead of the `waypoint_glow` additive dot), rotate to the current route tangent via `Atan2(dirY * height, dirX * width)`, and sit over a matched 2.4px/12px flow trail. World-map navigation direction arrows share the new texture at 13px and rotate along the path. Updated the animation setting description and manifest keyword from moving light to navigation arrow. Because WoW textures must stay TGA/BLP, added a non-deployed vector preview with identical polygon, outline and 64x64 viewBox at `assets/route_nav_arrow.svg` (not under `addons/`, so it is never packaged) for quick preview in a browser or editor. Recorded `WOW-140`.
- **Tests/docs**: extended route animation assertions for arrow texture/rotation/TGA dimensions and transparent corners and matching SVG preview geometry, world-map marker and static direction arrow texture/rotation, route line width range (appropriately wide, not thin), and 10-boss route color distinctness/adjacent contrast/13th-color fallback; synced `docs/v2/WOW_API_NOTES.md` (`WOW-140`) and `CHANGELOG.md`. `python scripts\check_v2.py` passed (106 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 129/129.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-232845.zip`; all 11 addons at 2.1.0; `route_nav_arrow.tga` installed with matching hash). Post-deploy log check still shows the 21:59:04 SavedVariables snapshot (`Logged: v2.1.0`) with only pre-existing perf diagnostics and no `blocked`/`forbidden`/error; run `/reload` in game to apply, verify the slimmer color-coded dungeon route lines and rotating arrow animation on dungeon and world maps, and re-check `tools\Get-WarbandMateLog.ps1`.

### Phase 2: Unified item utility, icon dimming and tooltip consolidation

- **Request**: continue the real-API optimization pass by unifying item usefulness/display evaluation, dimming duplicate merchant/auction house/Black Market items, and simplifying redundant item tooltip details.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 21:59:04, `Logged: v2.1.0`) showed only pre-existing perf diagnostics and no `blocked`/`forbidden`/error records.
- **Unified item utility (`UI/ItemUtility.lua`, loaded in `WarbandMate.toc` before `UI/Components.lua`)**: added `Evaluate(itemOrID, opts)` on top of `UI.CollectionStatus` plus optional `professions.GetRecipeUses`, returning normalized levels (`unknown`, `maybe`, `needed`, `unusable`, `duplicate`), reason codes/texts, `primaryReason`, `collection` and `knownRecipe`; `ShouldDim` is true only for `duplicate`, with `IsNeeded`, `GetReasonText` and `GetSummaryText`. Item links are parsed with `tonumber` before numeric comparison (fixes `attempt to compare number with string` when evaluating a full item link).
- **Duplicate icon dimming (`UI/ItemLevel.lua`, `Modules/ItemOverlay.lua`)**: added shared `ConfigureUtilityOverlay(opts)` / `IsUtilityOverlayEnabled()` / `IsUtilityDimmed(button)`; merchant, auction house and `BlackMarketFrame` buttons are classified and evaluated with `source = "merchant" | "auction"`, then duplicate icons get captured-state `SetDesaturated(true)` and dark vertex color; recycled/needed items, option changes, hiding and disabling restore the original texture state. Fixed `RefreshRootItemButtons` skipping roots after a nil frame by iterating with `pairs`, classified `BlackMarket*` buttons as auction, and added `BlackMarketFrame` to native hooks/root scans. Added default-off `itemoverlay.utility` feature (`showMerchant` / `showAuction`, 0.2 s debounced refresh on merchant/auction/Black Market/item/collection events, profile/overlay sync and cleanup).
- **Tooltip consolidation (`Modules/Tooltip.lua`)**: `tooltip.itemInfo` now renders item level and vendor sell price on one compact line (`物品等级 N · 商人售价 …`); expansion detail uses the localized `EXPANSION_NAME<expacID>` name without extra ordinal/artwork text; `tooltip.collections` resolves through `ItemUtility.Evaluate` so tooltip status and overlay dimming share one evaluation path. Recorded `WOW-139`.
- **Tests/docs**: added `item utility dims duplicate merchant and auction icons with reasons` covering duplicate/needed evaluation, merchant/Black Market dimming, merchant page recycling restore, `showAuction` toggle and disable cleanup; synced `CONTRACT.md`, `ARCHITECTURE.md`, `COMPONENTS.md`, `UI_STANDARD.md`, `WOW_API_NOTES.md` (`WOW-139`). `python scripts\check_v2.py` passed (106 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 129/129.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-231353.zip`; all 11 addons at 2.1.0). Post-deploy log check still shows SavedVariables snapshot 2026-12-23 21:59:04 (`Logged: v2.1.0`) with only pre-existing perf diagnostics and no `blocked`/`forbidden`/error; run `/reload` in game to load the latest build, enable 物品图标角标 → 暗色显示重复的商人/拍卖物品, verify merchant/auction/Black Market duplicate icons dim and restore, check item tooltip level/price lines, and re-check `tools\Get-WarbandMateLog.ps1`.

### Fix dungeon loot collection status and require Ctrl+click for try-on preview

- **Reported requests**: (1) 副本战利品是否收藏的判断反了；(2) 物品穿戴预览默认不显示，Ctrl+点击再显示。
- **Runtime log checks**: pre-edit `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables 2026-12-23 21:09:06, `Logged: v2.1.0`) and post-deploy snapshot 21:25:29 showed only `perf:memory`/`perf:frame`/`perf:list`/`perf:event` diagnostics and no `blocked`/`forbidden`/error entries.
- **Loot collection status (`WarbandMate_Dungeon/Catalog.lua`)**: `GetTransmogInfo` no longer trusts class-restricted `GetAppearanceSources` summary flags or ORs multiple booleans. It resolves collected state from exact source/appearance APIs via `GetAppearanceSourceInfo(sourceID).isCollected` / `GetSourceInfo` / `PlayerHasTransmogItemModifiedAppearance`, then verifies `GetAllAppearanceSources` and `GetAppearanceSources` entries with `pairs` (avoiding sparse-table `ipairs` gaps) and only falls back to an entry's own `isCollected` when it has no source ID; all booleans are secret-safe read. This state drives `LootView` status text, `Uncollected only` filters, route loot dimming and boss/difficulty/instance collection progress. Recorded `WOW-134`.
- **Ctrl+click try-on preview (`WarbandMate_Dungeon/Preview.lua`, `LootView.lua`, `Views.lua`, `Modules/Collection.lua`, `Localization.lua`)**: removed automatic hover show/cancel behavior; `BindTrigger` (with `BindHover` compatibility alias) now reacts only to left `OnMouseUp` while `IsControlKeyDown()` is true and toggles the clicked item immediately. The preview stays hidden by default, persists after leaving the clicked row/header, switches when Ctrl+clicking another item, closes on a second Ctrl+click on the same target, and clears when the page or bound owner hides. Updated the Collection control to `Ctrl+点击战利品试穿预览` / `Ctrl+click loot try-on preview` (default remains on so Ctrl+click works out of the box) and matching dungeon setting strings. Recorded `WOW-135`.
- **Tests/docs**: renamed/extended the dungeon preview test to verify authoritative collected/uncollected resolution despite a misleading appearance source flag, hover/plain click remain hidden, Ctrl+click shows immediately, leaving keeps it open, second Ctrl+click hides, setting off disables Ctrl+click, and the detail header uses Ctrl+click toggling. Synced `docs\v2\UI_STANDARD.md`, `docs\v2\COMPONENTS.md`, and `docs\v2\WOW_API_NOTES.md` (`WOW-134`, `WOW-135`). `python scripts\check_v2.py` passed (103 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 125/125.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-213233.zip`; all 11 addons at 2.1.0; `Catalog.lua`, `Preview.lua`, `LootView.lua`, `Views.lua`, `Localization.lua` and host `Modules/Collection.lua` installed hashes match source). Run `/reload` in game to apply, then verify dungeon loot collected filtering/dimming and Ctrl+click preview, and re-check `tools\Get-WarbandMateLog.ps1`.

### Phase 1: Real-API scope refactor for reputations and live Teleport availability

- **Request**: start optimization using real WoW APIs, allowing breaking data-layout refactors where the old model was wrong; first targets are reputation account/character scope correctness and Teleport availability refresh.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 21:59:04, `Logged: v2.1.0`) showed only pre-existing perf diagnostics and no `blocked`/`forbidden`/error records.
- **Reputation scope refactor (`Modules/CharacterData.lua`, `Modules/Grids.lua`)**: `CollectCurrentReputations` now uses real `isAccountWide` / `C_Reputation.IsAccountWideReputation` per faction and splits results into character-scope `char.reputations` and account-wide `db.accountReputations[factionID] = { standing, reaction, current, next, watched/atWar/bonus, updatedAt, sourceCharKey }`; `db.reputationFactions` stores `scope = "account"|"character"` (keeping `accountWide` compatibility). `EnsureDB` runs a one-time `reputationScopeVersion = 2` migration that moves legacy marked account-wide entries to the shared store using the newest `lastSeen` and cleans character copies. `roster` service adds `GetAccountReputations()`. Reputation matrix now has a 112 px `账号共享 / Shared` column: account-wide factions render only in Shared (character cells show `·`), character-scope factions only in character columns; footer counts shared factions separately from per-character tracked factions; tooltips show one `战团共享：... 由 X 更新` line for shared factions and keep per-character lines for character-scope factions; shared column sort added. Recorded `WOW-137`.
- **Teleport live availability (`WarbandMate_Teleport/Views.lua`, `Localization.lua`)**: separated static `CATALOG` from tri-state availability (`available` / `unavailable` / `unknown`), removed the unknown-as-available `HasItem` fallback, added guarded direct probes (`IsPlayerSpell`, `C_SpellBook`/`C_Spell`, `PlayerHasToy`/`C_ToyBox`, `C_Item.GetItemCount`/`GetItemCount`) combined with Inventory `GetLastScan()` + `GetTotal`/`Find`; `Available only` hides confirmed unavailable but keeps unknown rows visible as `检测中 / Checking…`. The view registers `PLAYER_LOGIN`, `PLAYER_ENTERING_WORLD`, `SPELLS_CHANGED`, `LEARNED_SPELL_IN_SKILL_LINE`, `SKILL_LINES_CHANGED`, `NEW_TOY_ADDED`, bag/bank/account-bank updates and `ITEM_DATA_LOAD_RESULT`, debounces refreshes for 0.2 s, and updates availability without manual Refresh. Recorded `WOW-138`.
- **Tests/docs**: updated Summary/Grids reputation tests for split storage, shared column, footer/sort/tooltip expectations; added `legacy reputation snapshots migrate to account and character scopes`; added Teleport `SPELLS_CHANGED` auto-refresh assertion. Synced `CONTRACT.md`, `ARCHITECTURE.md`, `TERMINOLOGY.md`, `UI_STANDARD.md`, `WOW_API_NOTES.md` (`WOW-137`, `WOW-138`) and `CHANGELOG.md`. `python scripts\check_v2.py` passed (105 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 128/128.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-225923.zip`; all 11 addons at 2.1.0). Post-deploy log check still shows SavedVariables snapshot 21:59:04 (`Logged: v2.1.0`) with only pre-existing perf diagnostics and no `blocked`/`forbidden`/error; run `/reload` in game to apply, verify 战团矩阵 → 声望矩阵 shared/character columns and Teleport auto-refresh after learning a spell/collecting a toy, and re-check `tools\Get-WarbandMateLog.ps1`.

### Phase 3: `/wm search` item and recipe routing

- **Request**: continue the 2.1 refactor per the Altoholic gap plan; complete the `/wm search <item>` entry detail by routing matching inventory items and learned recipes directly to `inventory.search`.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 21:59:04, `Logged: v2.1.0`) showed only pre-existing perf diagnostics and no `blocked`/`forbidden`/error records.
- **Slash command (`Core/Runtime.lua`)**: `OpenInventorySearch(query, includeRecipes)` hides any open page/settings search popup, opens the Inventory tab and `inventory.search` subtab, sets the query text and Include recipes checkbox state, then refreshes the view. `/wm search <text>` now checks matching items (`items:Query` / numeric `items:Find`) and learned recipes (`professions:SearchRecipes`) first; item hits open inventory search with recipes off, recipe-only hits open it with Include recipes enabled, and unmatched text still falls back to the existing page/settings search popup (`/wm search` help updated).
- **Tests/docs**: extended `inventory restores containers, offline scans, currency, guild and shopping views` to cover `/wm search Item100` opening `inventory.search` with results, `/wm search Plate` enabling recipe results, and `/wm search 提示` falling back to page/settings search; synced `UI_STANDARD.md`, `ARCHITECTURE.md` and `CHANGELOG.md`. `python scripts\check_v2.py` passed (105 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 127/127.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-224042.zip`; all 11 addons at 2.1.0). Post-deploy log check shows SavedVariables snapshot 21:59:04 (`Logged: v2.1.0`) with only pre-existing perf diagnostics and no `blocked`/`forbidden`/error; run `/reload` in game to load the latest build, test `/wm search <item or recipe>`, and re-check `tools\Get-WarbandMateLog.ps1`.

### Phase 3: Agenda reminders view

- **Request**: continue the 2.1 refactor per the Altoholic gap plan; add the first Agenda slice (reminders before calendar) as a new Explore page aggregating time-sensitive data from existing read-only snapshots.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 21:59:04, `Logged: v2.1.0`) showed only pre-existing perf diagnostics and no `blocked`/`forbidden`/error records.
- **Agenda module (`Modules/Agenda.lua`)**: added module `agenda` 日程提醒 / Agenda under `adventure` (order 60, after Quests) with view `agenda.reminders` 提醒列表 / Reminders. `CollectReminders` derives rows without new WoW API calls: Inventory mailbox/owned-auction earliest expiry and counts (`items:GetActivities`), active dungeon lockouts with reset timers (`dungeon:GetTrackerLockouts(false)`, expired rows skipped), active Great Vault rewards (`dungeon:GetTrackerCharacters` with valid weekly reset), ready-to-turn-in quest counts (`roster:GetEntries`), and profession concentration full timers (`professions:GetConcentrationEntries`, 1 point per 6 minutes, capped at 7 days ahead unless already full). Rows are capped at 200 and classified as expired/soon (≤48 h)/ready/upcoming.
- **Reminder table (`agendaReminderTable`)**: full-width `UI:CreateDataTable` with columns Type 104, Reminder 350 (required, footer `共 n 项` count), Character 150, Due 150 and Status 100; every column sorts, row colors/status labels distinguish expired (bad), soon (warn), ready (good) and upcoming (muted), row tooltips list type/character/status/due/remaining, row click opens the related module (`inventory`, `dungeon`, `quest`, `professions`). Compact toolbar search matches title/type/character; Filters popover toggles `仅显示需处理提醒` (hides upcoming rows); Refresh refreshes the roster snapshot then rebuilds rows; Columns config can hide optional columns while Reminder stays required; no pager or bottom hint.
- **Tests/docs**: added `agenda view aggregates mail auction lockout vault quest and concentration reminders` covering all reminder sources, expired lockout/vault exclusion, statuses/colors, tooltip, urgent filter, search, sorting and column config; updated adventure navigation group assertions to include `agenda`. Synced `CONTRACT.md`, `ARCHITECTURE.md`, `TERMINOLOGY.md`, `UI_STANDARD.md`, `WarbandMate.toc` and `CHANGELOG.md`. `python scripts\check_v2.py` passed (105 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 127/127.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-222434.zip`; all 11 addons at 2.1.0). Post-deploy log check shows SavedVariables snapshot 21:59:04 (`Logged: v2.1.0`) with only pre-existing perf diagnostics and no `blocked`/`forbidden`/error; run `/reload` in game to load the latest build, open 探索 → 日程提醒, and re-check `tools\Get-WarbandMateLog.ps1`.

### Phase 1/2: Inventory search warband recipe results

- **Request**: continue the 2.1 refactor per the Altoholic gap plan; connect the learned profession recipe catalog to `inventory.search` so cross-character item search can include recipe results and recipe detail.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 21:59:04, `Logged: v2.1.0`) showed only pre-existing perf diagnostics and no `blocked`/`forbidden`/error records.
- **Profession search API (`Modules/Professions.lua`)**: added cached `SearchRecipes(text, opts)` over learned recipes grouped by profession/expansion/recipe (`name`, `recipeID`, `profession` substring match; default limit 60, max 200). Returns recipe result rows with unique `key`, `kind = "recipe"`, profession, version, recipe ID, output item ID/icon, compact reagents and learned character list; cache invalidates with existing recipe write/cache invalidation.
- **Inventory search UI (`WarbandMate_Inventory/Views.lua`, `Localization.lua`)**: added default-off `包含配方 / Include recipes` checkbox to the item-level filter row (tooltip explains scope; reset clears it). When enabled and the search box is non-empty, `RefreshList` appends grouped recipe results after matching items; recipe rows render accent recipe name, profession in the location column, learned-character count in the count column and recipe/output icon. Recipe selection shows a dedicated detail panel (recipe ID, profession, output item name/ID, learned characters with realm suffix up to six, recorded reagents up to five plus `+n`) and disables the shopping-list button; item selection restores it. Selection persistence now distinguishes `kind = "recipe"` rows from item rows.
- **Tests/docs**: extended `inventory restores containers, offline scans, currency, guild and shopping views` with `SearchRecipes` grouping/character aggregation, recipe checkbox toggle, recipe row/detail content, shopping-list button disabled state, and item search coexistence; synced `CONTRACT.md`, `ARCHITECTURE.md`, `UI_STANDARD.md` and `CHANGELOG.md`. `python scripts\check_v2.py` passed (104 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 126/126.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-221020.zip`; all 11 addons at 2.1.0). Post-deploy log check shows SavedVariables snapshot 21:59:04 (`Logged: v2.1.0`) with only pre-existing perf diagnostics and no `blocked`/`forbidden`/error; run `/reload` in game to load the latest build, open 背包与物品 → 跨角色搜索, enable `包含配方`, search for a recipe/item name, and re-check `tools\Get-WarbandMateLog.ps1`.

### Phase 3: Achievements category snapshot and matrix

- **Request**: continue the 2.1 refactor per the Altoholic gap plan; add the scoped Achievements module with a category × character completion matrix backed by sharded, read-only snapshots.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 21:57:09, `Logged: v2.1.0`) showed only pre-existing perf diagnostics and no `blocked`/`forbidden`/error records.
- **API verification (`WOW-136`)**: verified legacy globals `GetCategoryList()`, `GetCategoryInfo(catID)`, `GetCategoryNumAchievements(catID, includeAll)`, `GetAchievementInfo(catID, index)` (multi-return fields including `wasEarnedByMe`, `isGuild`, `flags`, `isStatistic`) and `GetTotalAchievementPoints()`, plus `ACHIEVEMENT_EARNED`; reads use `pcall` + secret-safe number/text/boolean helpers, guild/statistic achievements are skipped, and category totals are computed from valid entries.
- **Achievements service (`Modules/Achievements.lua`)**: added host service `achievements` v1 and `db.achievements` storage with shared `categories[catID] = { id, name, parent, total, totalPoints }` and per-character `characters[key] = { name, updatedAt, points, accountPoints, categories[catID] = { completed, points } }`. `ScanCurrentCharacter` processes up to 80 achievements per timer slice (`immediate` option for synchronous tests), throttles duplicate event scans (5 s), force-rescans on `ACHIEVEMENT_EARNED`, and notifies UI refresh; `GetCategories`/`GetCharacters`/`GetCharacter` are read-only.
- **Achievement Matrix (`achievements.matrix`)**: added module/tab under character → `warband` (order 35, after Grids) with a full-width `UI:CreateDataTable` (`achievementMatrixGrid`) showing category rows (240 px required, name + `（n 项成就）`) against dynamic roster character columns (112 px, `completed/total` colored good/accent/muted, `·` for missing snapshots). Adds compact toolbar search (category name/ID), Filters popover `仅显示已有进度的分类`, Refresh (starts sharded scan), Columns config (character columns hideable, category required), sortable headers, row/header tooltips with points and snapshot time, and fixed footer category count + per-character completed sums.
- **Tests/docs**: added `achievements module scans category snapshots and renders matrix` covering category scan, guild/statistic skipping, points/completion totals, missing placeholders, tooltips, progress filter, search, sorting, column config and footer sums; updated warband navigation ordering assertions and module count. Synced `ARCHITECTURE.md`, `CONTRACT.md`, `TERMINOLOGY.md`, `UI_STANDARD.md`, `WOW_API_NOTES.md` (`WOW-136`), `Core/Runtime.lua` group description, `WarbandMate.toc` and `CHANGELOG.md`. `python scripts\check_v2.py` passed (104 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 126/126.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-220458.zip`; all 11 addons at 2.1.0). Post-deploy log check shows SavedVariables snapshot 21:59:04 (`Logged: v2.1.0`) with only pre-existing perf diagnostics and no `blocked`/`forbidden`/error; run `/reload` in game to load the latest build, open 角色 → 战团汇总 → 成就 matrix, and allow the sharded scan to populate category snapshots.

### Phase 2: Profession recipe detail filters and materials

- **Request**: continue the 2.1 refactor per the Altoholic gap plan; next Phase 2 slice adds recipe filtering and compact reagent display to the profession crafting detail page.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 21:09:06, `Logged: v2.1.0`) showed only `perf:memory`/`perf:frame` diagnostics and no `blocked`/`forbidden`/error records.
- **API verification (`WOW-133`)**: verified `GetRecipeSchematic(recipeID, false).reagentSlotSchematics` entries expose `reagents` (`itemID`/`currencyID`) and `quantityRequired`; item-name lookup uses `C_Item.GetItemNameByID`/`GetItemInfo` via `ReadItemInfo` with `#itemID` fallback; all parsed values go through safe number/text helpers and are capped.
- **Profession data (`Modules/Professions.lua`)**: `ScanRecipes` now stores learned recipe reagents as a compact `itemID:quantity,...` string (≤8 item slots, currency/empty slots skipped, missing quantity falls back to 1, throttled/capped as before) alongside the output item mapping. Added `GetRecipeReagents(recipe)` to parse compact strings or table entries into `{ itemID, quantity, name, icon }` lists with cached-name fallback.
- **Crafting detail UI (`Modules/Professions.lua`)**: added a 280 px recipe name/ID search input and `Known only / 仅已学` checkbox above the character recipe list; filters update the list live, keep/reselect the active recipe, and show filtered/learned counts in the section stat. Recipe rows show `Known/Unknown · n materials` status. Added a left-side `Recipe Materials / 配方材料` card showing the selected recipe's reagents (up to 5 lines, `+n more` when longer, full reagent tooltip, missing-data explanation); clicking a recipe row selects it and refreshes the card. Gathering pages keep their record layout without recipe filter/materials controls.
- **Tests/docs**: extended `professions expansion rail, character filter, concentration, config and tools` to cover compact reagent extraction, currency-slot skipping, `GetRecipeReagents` names/quantities, materials card lines, row material count, search/known-only filtering and clearing, and missing-reagent messaging; synced `ARCHITECTURE.md`, `CONTRACT.md`, `UI_STANDARD.md`, `WOW_API_NOTES.md` (`WOW-133`) and `CHANGELOG.md`. `python scripts\check_v2.py` passed (103 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 125/125.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-212504.zip`; all 11 addons at 2.1.0). Post-deploy log check still shows SavedVariables snapshot 21:09:06 (`Logged: v2.1.0`) with only pre-existing perf diagnostics and no `blocked`/`forbidden`/error; run `/reload` in game to load the latest build, open a crafting profession → a character detail page, and test recipe search/`仅已学` plus the materials card.

### Phase 2: Profession recipe scanning and tooltip recipe attribution

- **Request**: continue the 2.1 refactor per the Altoholic gap plan; next Phase 2 slice connects profession recipe scanning to the profession pages and `tooltip.inventory` recipe attribution.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 21:04:56, `Logged: v2.1.0`) showed only `perf:memory`/`perf:frame` diagnostics and no `blocked`/`forbidden`/error records.
- **API verification (`WOW-132`)**: verified `C_TradeSkillUI.GetAllRecipeIDs()` returns recipes for the open profession panel (including unlearned), `GetRecipeInfo(recipeID)` fields (`name/learned/canSkillUp/numSkillUps/icon/qualityItemIDs`), and `GetRecipeSchematic(recipeID, false).outputItemID` for output item mapping; all reads use `pcall` plus secret-safe `ReadNumber`/`ReadText`/`ReadBoolean`, learned-only schematic lookups, 600 recipes per scan, 2400 stored entries per profession/version and a 2 second throttle.
- **Profession service (`Modules/Professions.lua`)**: `ScanOpenProfession` resolves the active variant and runs `ScanRecipes`, storing compact `{ recipeID, name, learned, itemID, icon, skillUp, charKey, charName }` entries and replacing only that character's entries while preserving other characters; `RegisterRecipeScan` shares the same per-character merge path and invalidates the recipe-use cache. Added `GetRecipeUses(itemID)` which lazily indexes learned recipes by output item into profession/recipe/learned-character groups and returns defensive copies.
- **Tooltip (`Modules/Tooltip.lua`)**: `tooltip.inventory` adds `showRecipes` (default false) with localized name/description/keywords; when enabled, up to three `配方：专业 · 配方 (已学角色)` / `Recipe: Profession · Recipe (Character)` lines are appended (realm suffix for duplicate names, up to three characters per line), including for items without an inventory total.
- **Tests/docs**: extended `professions expansion rail, character filter, concentration, config and tools` to cover recipe scan replacement/preservation, compact fields, output item mapping, `GetRecipeUses` grouping/characters/unknown items, default-off option and tooltip recipe line; synced `ARCHITECTURE.md`, `CONTRACT.md`, `UI_STANDARD.md`, `WOW_API_NOTES.md` (`WOW-132`) and `CHANGELOG.md`. `python scripts\check_v2.py` passed (103 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 125/125.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-211340.zip`; all 11 addons at 2.1.0). Post-deploy log check shows SavedVariables snapshot 21:09:06 (`Logged: v2.1.0`) with only pre-existing perf diagnostics and no `blocked`/`forbidden`/error; run `/reload` in game to load the latest build, open a crafting profession window to scan recipes, then check Tooltip settings → Inventory Count → Show recipe sources.

### Phase 2: Guild bank tab metadata, quality filter and last visit

- **Request**: continue the 2.1 refactor per the Altoholic gap plan; next Phase 2 slice enhances `inventory.guild` with multi-guild snapshot metadata, last visit display and quality filtering within available APIs.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 20:48:13, `Logged: v2.1.0`) showed only `perf:memory` entries and no `blocked`/`forbidden`/error records.
- **Guild data (`WarbandMate_Inventory/Service.lua`)**: `CollectGuildBankItems` now records per-tab metadata (`index`, `name`, `icon`, `itemCount`) and per-item per-tab counts (`entry.tabs[tab]`) while aggregating guild items; `ScanGuildBank` stores `tabs`, `GetGuilds` exposes `tabs`/`tabCount`/`updatedAt`, `GetGuildItems(guildKey, { minQuality, tab })` supports quality/tab filters (legacy snapshots without per-item tabs fall back to total counts), and `GetGuildTabs(guildKey)` returns tab metadata.
- **Guild view (`WarbandMate_Inventory/Views.lua`, `Localization.lua`)**: guild detail header shows item types, gold, tab count and last visit time via `WM_INV_GUILD_DETAIL_VISIT`; added a quality filter dropdown (`Any` / `Quality ≥ ...`) wired to `GetGuildItems` with empty-state hint when no items match; item holder moved below the filter; detail refreshes on filter changes and guild selection; localization keys added.
- **Tests/docs**: extended inventory external scan test for tab metadata, `GetGuildTabs`, quality/tab service filters and guild view quality filtering/empty hint/detail text; synced `ARCHITECTURE.md`, `CONTRACT.md`, `UI_STANDARD.md` and `CHANGELOG.md`. `python scripts\check_v2.py` passed (103 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 125/125.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-205947.zip`; all 11 addons at 2.1.0). Post-deploy log check shows SavedVariables snapshot 20:48:13 (`Logged: v2.1.0`) with only pre-existing `perf:memory` entries and no `blocked`/`forbidden`/error; run `/reload` in game to load the latest build, open 背包与物品 → 公会银行, and re-check `tools\Get-WarbandMateLog.ps1`.

### Phase 2: Quest Grid (`grids.quests`) quest category matrix

- **Request**: continue the 2.1 refactor per the Altoholic gap plan; next Phase 2 slice adds `grids.quests`, a realm-grouped character × quest-category matrix powered by the quest log snapshot.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 20:48:13, `Logged: v2.1.0`) showed only `perf:memory` entries and no `blocked`/`forbidden`/error records.
- **Quest Grid (`Modules/Grids.lua`, view `grids.quests`)**: added the sixth Grids view using `UI:CreateDataTable` (`questMatrixGrid`). Roster characters are grouped by realm (`Realm（共 n 项）` headers with footer-style member sums), with columns: 160 px required `角色 / Character`, 46 px level, and seven 72–112 px right-aligned metric columns `任务总数 / Total`, `日常 / Daily`, `周常 / Weekly`, `大使 / Callings`, `战役 / Campaign`, `其他 / Other`, `可交付 / Ready`. Metrics derive from `entry.questLog.quests` with exclusive buckets (Calling classification 3 → Callings, Campaign 2 → Campaign, else frequency 2 → Weekly, frequency 1 → Daily, remaining → Other; Ready counts `ready=true`), so Total equals the bucket sum. Characters with a quest log snapshot show `0` for empty counts; characters without a snapshot show `·` and are excluded from sums. All columns sort; footer shows `共 n 项` character count and every metric sum with tooltips; compact toolbar search matches character name/realm/class, Filters popover toggles `仅显示已记录任务日志的角色`, Columns can hide optional columns; row tooltips show level/class, all counts and snapshot time; realm tooltip explains footer aggregation; row click opens `characters`. No pager or bottom hint.
- **Tests/docs**: added `grids module renders quest summary matrix with category counts` covering rows/groups/columns, bucket counts, realm sums, footer sums, missing placeholders, tooltips, filter, search, sorting and column config; updated Grids view-count assertions to 6. Synced `ARCHITECTURE.md`, `CONTRACT.md`, `TERMINOLOGY.md`, `UI_STANDARD.md`, `WOW_API_NOTES.md` (`WOW-131`) and `CHANGELOG.md`. `python scripts\check_v2.py` passed (103 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 125/125.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-205526.zip`; all 11 addons at 2.1.0). Post-deploy log check shows SavedVariables snapshot 20:48:13 (`Logged: v2.1.0`) with only pre-existing `perf:memory` entries and no `blocked`/`forbidden`/error; run `/reload` in game to load the quest matrix build, open 战团矩阵 → 任务矩阵, and re-check `tools\Get-WarbandMateLog.ps1`.

### Phase 2: quest log snapshot and Quest Log view

- **Request**: continue the 2.1 refactor per the Altoholic gap plan; next Phase 2 slice adds compact cross-character quest log snapshots and a `quest.log` view inside the Quests module while preserving its automation settings subtab.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 20:28:40, `Logged: v2.1.0`) showed only `perf:memory` entries and no `blocked`/`forbidden`/error records.
- **API verification (`WOW-131`)**: verified `C_QuestLog.GetNumQuestLogEntries()` (returns shown entries, quest count), `C_QuestLog.GetInfo(index)` (`title/questID/level/difficultyLevel/suggestedGroup/frequency/questClassification/campaignID/isHeader/isHidden/isBounty/isTask/isStory`), `GetTitleForQuestID(questID)` fallback and `ReadyForTurnIn(questID)`, plus `QUEST_LOG_UPDATE`; headers/hidden entries skipped, reads go through `pcall` + secret-safe `SafeNumber`/`SafeText`.
- **Roster snapshot (`Modules/CharacterData.lua`)**: `CollectCurrentQuestLog` stores compact `char.questLog = { updatedAt, quests[questID] = { level, difficulty, group, frequency, classification, campaignID/ready/bounty/task/story } }` (≤200 entries) and shared `db.questTitles[questID]`; `ApplyCharacterInfo`, snapshot/gold refreshes and `BuildCharacterEntries` carry `questLog`; `roster` service adds `GetQuestTitles()`; `QUEST_LOG_UPDATE` runs a lightweight current-character quest log refresh (not a full roster scan).
- **Quest Log view (`Modules/Quest.lua`, view `quest.log`)**: Quests module now exposes `quest.log` as first view with all existing automation features preserved on the auto-generated `设置/Settings` subtab. Uses `UI:CreateDataTable` grouped by character (`Character · Realm（共 n 项）`) with columns Quest (380 required), Level (64), Type (150), Ready (96), Updated (132); row sortable, ready-count group/footer aggregates, footer `共 n 项` quest count; compact toolbar search (quest/character/ID), filters `仅可交付任务` and `仅日常/周常/重复任务`, Refresh (re-runs roster snapshot) and Columns config; row/group tooltips show quest metadata and snapshot time.
- **Tests/docs**: extended summary snapshot test for quest log/shared titles capture and service getter; added `quest log view groups character quests with filters search and sorting` covering view creation, group labels/cells, cells, footer, sorting, filters, search, tooltips and column config. Synced `ARCHITECTURE.md`, `CONTRACT.md`, `TERMINOLOGY.md`, `UI_STANDARD.md`, `WOW_API_NOTES.md` (`WOW-131`) and `CHANGELOG.md`. `python scripts\check_v2.py` passed (103 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 124/124.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-203937.zip`; all 11 addons at 2.1.0). Post-deploy log check shows SavedVariables snapshot 20:28:40 (`Logged: v2.1.0`) with only pre-existing `perf:memory` entries and no `blocked`/`forbidden`/error; run `/reload` in game to load the quest log build, open 任务 → 任务日志, and re-check `tools\Get-WarbandMateLog.ps1`.

### Reorganize character tabs and remove equipment table description

- **Request**: remove the description text under the Equipment Grid table; move 职业分布 (`overview`) and 种族分布 (`matrix`) into the 战团汇总 group in front of its sub-tabs; promote 命名建议 (`names`) to a second-level tab before 升级 (`leveling`); remove the 战团名册 (`roster`) group tab.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 20:28:40, `Logged: v2.1.0`) showed only `perf:memory` entries and no `blocked`/`forbidden`/error records.
- **Equipment Grid (`Modules/Grids.lua`)**: removed the bottom `equipmentHint` label (`Equipment snapshots refresh...`) and restored the table to `bottomOffset = 10`; added a regression assertion that no hint label exists.
- **Character navigation (`Modules/CharacterData.lua`, `Core/Runtime.lua`)**: changed `overview` (order 10) and `matrix` (order 15) to group `warband`, so their views appear first in the 战团汇总 sub-tab bar before 账户汇总/活动总览 and the grids views; removed `group = "roster"` from `characters` (order 30) and `names` (order 50), making 战团角色 and 命名建议 top-level tabs between 战团汇总 and 升级; removed the `roster` / 战团名册 group spec from `CATEGORY_GROUPS.character` and broadened the 战团汇总 description. Module ids, view ids, commands and storage keys are unchanged.
- **Tests/docs**: updated registry grouping test to expect character groups `warband` (`overview`, `matrix`, `summary`, `grids`), `characters`, `names`, `leveling` and assert no `roster` group; added Equipment Grid hint removal assertion. Synced `UI_STANDARD.md`, `CONTRACT.md`, `TERMINOLOGY.md`, `ARCHITECTURE.md` and `CHANGELOG.md`. `python scripts\check_v2.py` passed (103 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 123/123.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-203439.zip`; all 11 addons at 2.1.0). Post-deploy log check shows SavedVariables snapshot 20:28:40 (`Logged: v2.1.0`) with only pre-existing `perf:memory` entries and no `blocked`/`forbidden`/error; run `/reload` in game to load the reorganized character tabs and re-check `tools\Get-WarbandMateLog.ps1`.

### Phase 2: sparse reputation snapshots and Reputation Grid

- **Request**: continue the 2.1 refactor per the Altoholic gap plan; next Phase 2 slice adds sparse per-character reputation snapshots and a `grids.reputations` faction × character matrix.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 20:21:49, `Logged: v2.1.0`) showed only `perf:memory` and `perf:list` (currencyMatrixGrid 21.82ms) diagnostics and no `blocked`/`forbidden`/error entries.
- **API verification (`WOW-130`)**: verified `C_Reputation.GetNumFactions`, `C_Reputation.GetFactionDataByIndex(index)` (`factionID/name/reaction/currentStanding/currentReactionThreshold/nextReactionThreshold/atWarWith/hasBonusRepGain/isWatched/isAccountWide/isHeader/isHeaderWithRep/isChild`) and `IsAccountWideReputation`; all access is `pcall` + secret-safe `SafeNumber`/`SafeText`, headers/children skipped, and only sparse relevant factions stored.
- **Roster snapshot (`Modules/CharacterData.lua`)**: `CollectCurrentReputations` collects engaged/watched/at-war/bonus/account-wide factions into `char.reputations[factionID] = { standing, reaction, current, next, watched/atWar/bonus/accountWide }`, while shared names/account-wide flags live once in `db.reputationFactions`; `ApplyCharacterInfo` stores `reputations`, both `RecordCharacterSnapshot` and `RecordGoldSnapshot` merge shared definitions, `BuildCharacterEntries` exposes `reputations`, and `roster` service adds `GetReputationFactions()`.
- **Reputation Grid (`Modules/Grids.lua`, view `grids.reputations`)**: fifth Grids view using `UI:CreateDataTable` (`reputationMatrixGrid`). Rows are faction rows (union of sparse roster snapshots); columns are a 220 px required `Faction` column + one 96–132 px character column per roster character showing localized reaction labels colored good/value/muted/warn (at war), `·` for unrecorded characters. All columns sort (faction name or character standing); footer shows `共 n 项` faction count and per-character tracked-faction counts with tooltips. Compact toolbar search matches faction name/ID, Filters popover toggles `仅账号共享阵营`/`仅已关注阵营`, Columns can hide character columns; row tooltips list account-wide/watched tags and per-character `Name: Reaction (standing / next) [at-war/bonus/watched]` lines. No groups/pager/bottom hint.
- **Tests/docs**: extended summary snapshot test for sparse reputation capture/shared definitions/service getter; added `grids module renders reputation matrix with faction and character filters` covering columns/rows/cells/colors/footer/tooltips/filters/search/sorting/column config; Grids view-count assertions updated to 5. Synced `ARCHITECTURE.md`, `CONTRACT.md`, `TERMINOLOGY.md`, `UI_STANDARD.md`, `WOW_API_NOTES.md` (`WOW-130`) and `CHANGELOG.md`. `python scripts\check_v2.py` passed (103 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 123/123.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-202743.zip`; all 11 addons at 2.1.0). Post-deploy log check shows SavedVariables snapshot 20:21:49 (`Logged: v2.1.0`) with only pre-existing `perf:memory`/`perf:list` entries and no `blocked`/`forbidden`/error; run `/reload` in game to load the latest build, open 战团矩阵 → 声望矩阵, and re-check `tools\Get-WarbandMateLog.ps1`.

### Phase 2: mail/auction activity snapshots and Summary Activity Overview

- **Request**: continue the 2.1 refactor per the Altoholic gap plan; next Phase 2 slice adds compact mail/auction metadata snapshots and a `summary.activity` overview page with cache clearing.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 20:00:05, `Logged: v2.1.0`) showed only `perf:memory` diagnostics and no `blocked`/`forbidden`/error entries.
- **API verification (`WOW-129`)**: verified mailbox/auction APIs (`GetInboxNumItems`, `GetInboxHeaderInfo` table-or-tuple return, `GetInboxItem` attachments/`ATTACHMENTS_MAX`, `C_AuctionHouse.GetNumOwnedAuctions`/`GetOwnedAuctionInfo` including `bidAmount`/`buyoutAmount`/`timeLeftSeconds`/`timeLeft` bands/`Enum.AuctionStatus.Active`) and existing events `MAIL_SHOW`/`MAIL_INBOX_UPDATE`/`OWNED_AUCTIONS_UPDATED`; all reads are `pcall` + secret-safe (`ReadNumberValue`/`ReadTextValue`) and bounded.
- **Inventory snapshots (`WarbandMate_Inventory/Service.lua`)**: `ScanMailbox` records `activity.mail = { scannedAt, count, shown, unread, returned, money, cod, earliestExpiry, entries }` (≤60 entries, ≤8 attachments each) while still aggregating all mail item counts; `ScanAuctionHouse` records `activity.auctions = { scannedAt, count, shown, totalBid, totalBuyout, earliestExpiry, entries }` for active owned auctions (≤120 entries). `ScanExternal("mail"/"auctions")` stores them in `charData.activity`, container rescans preserve `activity`, and new service methods `GetCharacterActivity(key)`, `GetActivities()`, `ClearActivity(key|nil)` expose/clear snapshots.
- **Summary Activity Overview (`Modules/Summary.lua`, view `summary.activity`)**: new second Summary view using `UI:CreateDataTable` (`summaryActivityTable`) with columns character (132), level (44), Mail count (68), Mail Gold (112), Mail Expiry (112), Auctions count (68), Auction Value (118), Auction Expiry (112) and Updated (132); all columns sortable. Scanned-but-empty shows `0`, never-scanned shows `·`, expired times show `已过期/Expired`; footer aggregates count (`共 n 项`), mail/auction counts, mail gold and auction buyout with tooltips (expiry/update blank). Toolbar has search (character name/realm/class), toggle filter `仅显示有活动记录的角色`/Only characters with activity data, Refresh and Columns config. Row tooltips list mail summary + up to 4 message lines and auction summary + up to 4 `item ×qty (bid · buyout · expiry)` lines; row click opens `characters`; right-click opens a confirmation dialog that calls `ClearActivity(key)` and refreshes. Module views list now includes `summary.account` and `summary.activity`; description/keywords updated.
- **Tests/docs**: extended inventory external scan test for mail/auction activity capture, metadata, summaries, persistence across bag rescans and service listing; added `summary activity view shows mail and auction metadata and clears cache` covering columns/rows/cells/footer/tooltips/filter/search/right-click confirm clear; updated summary view count assertion. Synced `ARCHITECTURE.md`, `CONTRACT.md`, `TERMINOLOGY.md`, `UI_STANDARD.md`, `WOW_API_NOTES.md` (`WOW-129`) and `CHANGELOG.md`. `python scripts\check_v2.py` passed (103 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 122/122.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-201932.zip`; all 11 addons at 2.1.0). Post-deploy log check shows SavedVariables snapshot 20:13:23 (`Logged: v2.1.0`) with no `blocked`/`forbidden`/error entries; run `/reload` in game to load the latest build, open 战团汇总 → 活动总览, and re-check `tools\Get-WarbandMateLog.ps1`.

### Warband table group-row aggregates and spaced count labels

- **Request**: on the 4 warband grouped table pages, group subtotals should not sit at the bottom of each group; show them directly on the group header row with `（共 n 项）` after the group name, and compute the other columns with the same common aggregations as the footer; change footer `共n项` to `共 n 项`.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 20:00:05, `Logged: v2.1.0`) showed only `perf:memory` diagnostics and no `blocked`/`forbidden`/error entries.
- **DataTable group aggregates (`UI/DataTable.lua`)**: group rows now aggregate their member rows with the shared `ComputeAggregate`/`FormatAggregate` path used by the footer. `groupHeader` accepts/derives aggregate rows (`spec.rows` or `entry.members`) plus optional `count`/`showCount`; group labels automatically append `（共 %d 项）`/` (%d items)`. Aggregated columns from the second column onward render formatted values in their own column positions (`row._dtGroup.cells[column.key] = { holder, label, text, meta, empty, column, tooltip }`), while non-aggregated columns stay blank; the group toggle/label expands left of the first aggregate column. Group-row cell hiding uses sparse-safe `pairs` loops. Default row-count footer format changed to `共 %d 项` (`%d items` unchanged).
- **Views migrated**:
  - Summary realm rows include `members`, remove the right-side `小计` text, and render realm label + `（共 n 项）` with column-aligned gold/played/item-level/rest-XP aggregates matching the footer and column definitions.
  - Currency, Profession and Mythic+ matrices no longer emit bottom `subtotal` rows; realm rows carry `members` so their group cells reuse footer logic (currency sums/account-wide max; profession coverage counts; Mythic+ keystone/map max and vault coverage count) and group labels include `（共 n 项）`; realm tooltips explain the shared footer aggregation logic.
- **Tests/docs**: updated Summary/Currency/Profession/Mythic+ and DataTable component tests for group labels with counts, group aggregate cells/meta, absence of subtotal rows, and `共 %d 项` footer text; synced `COMPONENTS.md`, `UI_STANDARD.md`, `ARCHITECTURE.md`, `TERMINOLOGY.md` and `CONTRACT.md`. `python scripts\check_v2.py` passed (103 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 121/121.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-201134.zip`; all 11 addons at 2.1.0). Post-deploy log check shows SavedVariables snapshot 20:00:05 (`Logged: v2.1.0`) with only `perf:memory` entries and no `blocked`/`forbidden`/error; run `/reload` in game to load the latest table build and re-check `tools\Get-WarbandMateLog.ps1`.

### DataTable dropdown indicators and multi-select filter group toggles

- **Request**: table Filters/Columns buttons need a small triangle marker so users can tell they open dropdowns; filter component group checkbox logic should stop listing an `全部`/All option and instead show a select-all/deselect-all checkbox after the group title.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 19:47:04, `Logged: v2.1.0`) showed only pre-existing `perf:list` warnings for `equipmentMatrixGrid` (24.07ms) and `currencyMatrixGrid` (35.51ms); no `blocked`/`forbidden`/error entries.
- **Dropdown triangle indicators (`UI/DataTable.lua`)**: Filters and Columns buttons now render a small 6×5 px muted triangle from `media/sort_down.tga` anchored at the right edge (`button.dropdownIndicator`) with reserved label right inset via a wrapped `_Layout`; tooltips unchanged.
- **Multi-select filter groups (`UI/DataTable.lua`)**: filter groups support `multiple = true` with `getSelected()` returning a selected-value set/array and `onChange(selectedSet, changedValue, checked)`. Multi-select group headers place a right-aligned master checkbox (`filterControls["master:"..key]`) after the title labelled `全选`/Select all, switching to `取消全选`/Clear all when all options are selected; checking selects all options, unchecking clears all, and child options toggle independently without rebuilding duplicate controls. Single-select/toggle groups keep existing `getValue`/`onSelect` behavior (no synthetic All rows).
- **Views migrated**:
  - Summary filter groups `faction`, `class`, `race` and Equipment groups `realm`, `faction`, `class`, `race` are now multi-select sets (`state.factions/classTokens/raceTokens/realms`) with no `全部`/All option; filters match when the set is empty (show all) or contains the entry value.
  - Currency scope becomes a multi-select group of `character`/`account` selections (both selected or none = all scope; one selected filters that scope); its `全部货币` row is removed and the master checkbox restores both.
  - Profile, profession expansion and toggle groups (favorites/transferable/known/vault) keep single-select/toggle behavior with no All row.
- **Tests/docs**: updated Summary/Equipment/Currency filter tests for multi-select sets, absence of `option:faction:`/`option:scope:all`, select-all/clear-all master checkbox states and labels, plus dropdown indicator presence; updated `COMPONENTS.md` and `UI_STANDARD.md`. `python scripts\check_v2.py` passed (103 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 121/121.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-200351.zip`; all 11 addons at 2.1.0). Post-deploy log check shows SavedVariables 20:00:05 (`Logged: v2.1.0`) with no `blocked`/`forbidden`/error entries; run `/reload` in game to load the latest table build and re-check `tools\Get-WarbandMateLog.ps1`.

### Adjust profession/class card watermark to 250%

- **Reported request**: 专业卡片和职业卡片的图标背景改为上右角对齐，大小为 250%（在上一轮 150% 基础上放大）。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 19:47:04, `Logged: v2.1.0`) showed only `perf:list`/`perf:memory`/`perf:frame` diagnostics and no `blocked`/`forbidden`/error entries.
- **Watermark size (`Modules/Professions.lua`, `Modules/CharacterData.lua`, `UI/Components.lua`)**: raised profession and class card watermark scale from `1.5×` to `2.5×` of the 20 px leading icon (`50×50 px`), still anchored flush to the card top-right corner (`TOPRIGHT`, `x=0, y=0`) and not full card height; updated shared contract comment.
- **Tests/docs**: updated class/profession watermark dimension assertions and messages to 50 px / 250%; synced `docs\v2\UI_STANDARD.md` and `docs\v2\COMPONENTS.md`. `python scripts\check_v2.py` passed (103 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 119/119.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-194848.zip`; all 11 addons at 2.1.0; `Modules/Professions.lua`, `Modules/CharacterData.lua` and `UI/Components.lua` installed hashes match source). Run `/reload` in game to apply and re-check `tools\Get-WarbandMateLog.ps1`.

### Refine profession/class card text spacing and watermark sizing

- **Reported request**: 专业卡片第二行信息上边距太窄；专业卡片和职业卡片的图标背景改为上右角对齐、大小为 150%，不再铺满高度，否则图标太大。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 19:17:39, `Logged: v2.1.0`) showed only `perf:memory`/`perf:frame`/`perf:list` diagnostics and no `blocked`/`forbidden`/error entries.
- **Profession card spacing (`Modules/Professions.lua`)**: moved the second-line `metaLabel` down from `y = -31` to `y = -36` to add clear breathing room under the title/icon row while keeping the card height; moved the character-filtered inline progress bar from `y = 6` to `y = 4` so it keeps bottom clearance from the new meta line.
- **Top-right 150% watermarks (`Modules/Professions.lua`, `Modules/CharacterData.lua`, `UI/Components.lua`)**: profession cards and class cards now size their diagonal-fade watermark to 150% of the 20 px leading icon (`30×30 px`) instead of the full card height (`78×78` / `92×92`), anchored explicitly `TOPRIGHT`/`TOPRIGHT` at `x=0, y=0` on the card; updated the shared `UI:CreateCardWatermark` contract comment.
- **Tests/docs**: added class watermark corner/30 px assertions, profession watermark corner/30 px assertions, profession meta-line `y=-36` and progress-bar `y=4` geometry checks; synced `docs\v2\UI_STANDARD.md` and `docs\v2\COMPONENTS.md`. `python scripts\check_v2.py` passed (103 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 119/119.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-193105.zip`; all 11 addons at 2.1.0; `Modules/Professions.lua`, `Modules/CharacterData.lua` and `UI/Components.lua` installed hashes match source). Run `/reload` in game to apply, then verify 专业总览 and 职业分布 cards and re-check `tools\Get-WarbandMateLog.ps1`.

### Optimize Progress & Stats page rendering, header layout and tracker resilience

- **Reported request**: 优化进度统计页面（截图显示进度页 Tab/工具栏错位重叠、下方内容整片空白，只露出 `ProgressView.lua:178` 的构建错误片段）。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 19:17:39, `Logged: v2.1.0`) showed only `perf:memory`/`perf:frame`/`perf:list` diagnostics with no `blocked`/`forbidden`/error entries; the view-creation failure was caught by `UI:BuildModulePanel` and rendered as a page error label under the overlapping toolbar instead of entering the runtime error log.
- **Root cause (blank page)**: `Views.CreateProgress` evaluated `Tracker:GetOption(...)` directly while building `showExpiredCheckbox` at `ProgressView.lua:178`; an error there aborted `view.create` before `ApplyLayout`, leaving the tracker tabs at `y=0` under the shared dungeon toolbar and the whole list/body blank. Wrapped all optional `Tracker` method calls (`GetOption`, `SetOption`, `RecordCurrent`, `GetCharacters`, `GetLockoutRows`, `GetCurrencyRows`, `GetWeeklyRows`, `Build*Tooltip`, `IsFavorite`, `ToggleFavorite`, `InsertChatLink`, currency visibility/name config) in `TrackerResult`/`TrackerOption`/`TrackerRows` helpers guarded by `type(Tracker) == "table"` and `pcall`, so missing or failing tracker helpers degrade to localized empty states instead of aborting page creation or refresh.
- **Header & tab layout (`WarbandMate_Dungeon/ProgressView.lua`, `Localization.lua`)**: added a dedicated 24 px transparent utility strip below the tracker tabs (`y = -(toolbarOffset + 30)`) holding a left-aligned 530 px account summary with its structured all-character tooltip and right-aligned tab-specific controls on a separate row: 72 px `刷新 / Refresh` button, 148 px favorite button, `Show expired` checkbox (`108 px` label), 158 px `Configure currencies` button, or `Show bonus rolls` checkbox (`136 px` label). Removed the old colliding absolute header positions; tabs now start at `y = -34` when the shared toolbar is visible and the list starts at `-96`; the instance tab keeps its original controls/cards/list positions with the utility strip hidden. Added tooltips to the refresh button, both checkboxes and the currency configuration button; fixed localized fallback currency names and `无声望数据` empty state.
- **Row controls & polish**: widened lockout status to 150 px and rebalanced lockout columns (`240 + 408 + 150 px`), kept the `Link`/favorite/route buttons unclipped, and added dedicated tooltips to Link, favorite `☆/★`, and route buttons; row hover tooltips and detail tooltips stay structured and guard missing tracker helpers.
- **Tests/docs**: extended the dungeon progress tracker test to assert utility strip parenting and non-overlapping anchor offsets, localized control/button widths, tab/header/list vertical positions, per-tab control visibility, instance list offset, and a fallback render when `Tracker.GetOption`/`GetLockoutRows` fail (page still builds with empty state and unchecked expired filter). Synced `docs\v2\UI_STANDARD.md` and `docs\v2\COMPONENTS.md`. `python scripts\check_v2.py` passed (103 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 119/119.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-192808.zip`; all 11 addons at 2.1.0; `ProgressView.lua`/`Localization.lua`/`Tracker.lua`/`TrackerData.lua` installed hashes match source). Run `/reload` in game to apply the updates, open 进度与统计 to verify all four tabs render, then re-check `tools\Get-WarbandMateLog.ps1`.

### Optimize Delves page layout, list rendering and status controls

- **Reported request**: 优化地下堡页面功能（截图显示左侧地下堡列表空白、表头复选框/刷新按钮文字重叠、右侧操作按钮文字截断、同伴进度条过重）。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 18:47:11) still showed the pre-fix `Modules/Chat.lua:22` secret-string comparison errors; re-check after deployment/reload at 19:09:46 shows only `perf:memory` diagnostics (no `blocked`/`forbidden`/error). Delves page changes add no raw protected actions; compile/load covered by `lua tests\v2\run.lua`.
- **Root cause (blank list)**: `DelvesView` anchored `listHolder` TOPLEFT to left panel TOPLEFT but BOTTOMRIGHT to left panel BOTTOMLEFT, collapsing its width to zero so every delve row was clipped while the header count/selected state still populated. Fixed to `BOTTOMRIGHT` of `left`/`BOTTOMLEFT` with `BOTTOMRIGHT` relative point, and added bounds/control regression assertions.
- **Header & list (`WarbandMate_Dungeon/DelvesView.lua`, `Localization.lua`)**: split the 468 px left header into a 276 px section bar + 176 px right-aligned control strip (`UI:CreateToolbar`): 18 px `仅显示丰裕` checkbox with 80 px label and 62 px `刷新` button with proper spacing (no overlap), tooltips on both controls, dynamic filtered empty state (`当前没有丰裕地下堡。`), and row hover tooltip with zone/type description. Clicking rows still selects and updates the right overview; refresh/view refresh now forces a fresh scan instead of relying on stale cache.
- **Right overview polish**: widened truncated action buttons (`设置路径点`/`离开地下堡` 112 px, `打开宏伟宝库` 132 px) with tooltips and adjusted selected-name width; companion line now shows a right-aligned XP/`已满级` label with an 8 px slim pill progress bar (no inline bar text / oversized green block); weekly resource lines highlight non-zero keys/shards/stashes/bounty/lure values and the Great Vault line turns good-colored when rewards are ready.
- **Tests/docs**: extended the Delves test to assert listHolder bounds, shared header control strip width/parenting, button widths, companion XP label + slim pill bar hidden text/height, tooltip-safe rebindings, forced view refresh and localized bountiful-only empty text; synced `docs\v2\UI_STANDARD.md` Delves page spec. `python scripts\check_v2.py` passed (103 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 118/118.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-191311.zip`; `DelvesView.lua`/`Localization.lua` installed copies match source by SHA-256; core UI/Chat fixes already deployed and verified). Run `/reload` in game to apply the Delves page, then re-check `tools\Get-WarbandMateLog.ps1`.

### Fix class/profession watermark background rendering and chat secret-string comparison

- **Reported request**: 角色和专业的图标作为背景（卡片水印）还是显示错乱；确认是图标作为背景没有显示好、图像花了，不是前景图标本身。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 18:17:18, `Logged: v2.1.0`) showed only `perf:list`/`perf:memory` diagnostics; a follow-up read (snapshot 18:47:11) also exposed repeated `Modules/Chat.lua:22: attempt to compare local 'value' (a secret string value...)` errors on `PLAYER_TARGET_CHANGED`/`GROUP_ROSTER_UPDATE` (`chat:chat.classColors`). Fixed in the same change by checking `IsSecretValue` before comparing strings in `SafeString`.
- **Root cause**: `UI:CreateCardWatermark` combined a diagonal fade mask with a second `ui_round_4.tga` nine-slice mask via `MaskTexture:SetTextureSliceMargins`, and bound masks before the target texture was set; the retail client rendered the masked background icon as only a cross-shaped strip (diagonal gradient + rounded mask combination corrupted). The same multi-mask pattern was used by `CreateArtworkCard` and the dungeon catalog photo.
- **Single pre-baked masks (`UI/Style.lua`, `UI/Components.lua`, `WarbandMate_Dungeon/Views.lua`, new media)**: `UI:ApplyTextureMask` now creates one plain mask texture with `CLAMPTOBLACKADDITIVE` wrap, anchors it with explicit TOPLEFT/BOTTOMRIGHT points, records masks per target and reattaches them in `SetArtworkTexture`/`SetIconTexture` after the target texture/texcoord is set; removed mask `SetTextureSliceMargins` slicing. `UI:CreateIcon` sets icon texture before binding its mask. `UI:CreateCardWatermark` now applies one pre-baked `ui_watermark_fade.tga` mask (diagonal fade + rounded corners baked into 64×64 TGA) and renders `ui_watermark_scrim.tga` directly as the diagonal scrim texture. `UI:CreateArtworkCard` and dungeon catalog photos use pre-baked `ui_art_fade.tga`/`ui_art_scrim.tga` (128×64) and `ui_catalog_fade.tga`/`ui_catalog_scrim.tga` (256×96) single masks/direct scrim textures; no second sliced round mask.
- **Chat secret guard (`Modules/Chat.lua`)**: `SafeString` now checks `type(value) ~= "string"`, then `IsSecretValue(value)`/`canaccessvalue`, then `value == ""`, preventing secret-string comparison errors.
- **Tests/docs**: updated class/profession/artwork/dungeon mask assertions to the pre-baked files; TGA regression verifies every new mask is bottom-left origin descriptor 8, correct dimensions, transparent rounded corners and correct diagonal direction; chat test asserts `SafeString` guard order. Recorded `WOW-126` (single pre-baked mask / no sliced multi-mask) and `WOW-127` (secret string comparison order); synced `COMPONENTS.md` and `UI_STANDARD.md`. `python scripts\check_v2.py` passed (103 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 117/117.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-190459.zip`; all 11 addons installed at 2.1.0, edited Lua + 6 new TGA files matched source by SHA-256). SavedVariables snapshot was still 18:47:11 (`Logged: v2.1.0`) with the pre-fix Chat.lua:22 errors; run `/reload` in game to apply and re-check `tools\Get-WarbandMateLog.ps1`.

### Begin 2.1 refactor: Warband Summary, roster snapshot fields, search filters and tooltip breakdown

- **Request**: follow the Altoholic gap analysis and start the 2.1 refactor with the minimal slice (version 2.1.0): roster snapshot v2, Warband Summary page, Inventory search filters, Tooltip storage breakdown and initial dungeon catalog performance deferral.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 14:45:00) showed no `blocked`/`forbidden`/error entries; only `perf:memory` (addonKB up to 94667, threshold 65536), `perf:list` (`dungeonInstanceList` SetData 126–533ms) and `perf:frame` (up to 1126ms) diagnostics. `dungeon catalog` kill-summary calculation was moved from the all-entries refresh loop to row binding so non-visible rows no longer compute kill summaries.
- **Version**: bumped host + all 10 companion TOC `## Version` to `2.1.0` (`Core/Init.lua` `ns.version = "2.1.0"`, `scripts/check_v2.py` version expectation, tests).
- **Roster snapshot (`Modules/CharacterData.lua`)**: `CollectCurrentCharacter` now safely records `GetSubZoneText` → `subZone`, `GetBindLocation` → `hearthstone`, `GetTimePlayed` → `played` seconds, `GetXPExhaustion` → `restXP`, `GetRestState` → `restState`/`restStateName`/`restBonus`, and `GetGuildInfo("player")` → `guildName`/`guildRank`/`guildRankIndex`; `ApplyCharacterInfo`/`BuildCharacterEntries` copy the fields through. Register host service `roster` v1 (`GetEntries`, `GetCharacter(key)`, `Refresh(opts)`).
- **Warband Summary (`Modules/Summary.lua`, new `character` group `warband`)**: new `summary` module/view `summary.account`: virtualized full-width account table grouped by realm with realm header rows, character rows, muted realm total rows and a bottom totals footer (characters/level/gold/played); profile dropdown switches Account Summary, Experience & Rest, Location & Hearthstone and Guild columns; a 240 px section bar (title + live stat) and a flush-right 688 px filter bar share the top row (20 px gutter, equal outer edges) with filters profile, faction, level-band (10-level bands), class, race, favorites and reset (4 px gaps, no confirm button, every change auto-refreshes); every table column header is a clickable host button with a `columnHeader` label plus stacked 7×5 px `sort_up.tga`/`sort_down.tga` triangle icons (7×12 px holder); active sort direction is accent-tinted and inactive/other direction muted; clicking selects a column and sorts ascending, clicking the active column toggles ascending/descending and swaps arrow colors; header and data cells share one content box (left-aligned name arrows follow measured text, right-aligned numeric columns reserve a trailing arrow slot) so headers and every data/total cell align on the same edge; each realm header row has a leading 18 px default (micro-rounded bordered) expand/collapse button (default expanded, `-` collapses, `+` expands) and right-aligned `小计` summary (character count, gold, played time), collapsing hides the realm's character rows and total row; expanded realms end with a muted total row labelled `总计：N 个角色` with only meaningful column-aligned totals (gold sum, played sum, `均`/`Avg` item-level average over positive ilvl entries; level/rest/location/guild/last-seen blank), and the footer summarizes characters/gold/played without any level sum; class icon + class-colored names; missing values `--`; row click opens the roster. All text localized (en/zh). `media/sort_up.tga` and `media/sort_down.tga` are generated 32×32 white alpha-masked triangle textures tinted by vertex color.
- **Inventory search (`WarbandMate_Inventory/Service.lua`, `Views.lua`, `Localization.lua`)**: `Inventory:Query` accepts `location`, `minQuality`, `equipLoc`, `minItemLevel`, `maxItemLevel`; `inventory.search` adds location / quality ≥ / equipment slot dropdowns, min/max item-level inputs and a reset button while keeping the existing virtualized list, detail panel, transfer/sort actions and shopping list.
- **Tooltip (`Modules/Tooltip.lua`)**: `tooltip.inventory` gains the `showBreakdown` sub-option to append one line with counts per storage (bags, bank, warband bank, reagent bag, equipped, mail, auctions, guild bank, void storage); default off.
- **Tests/docs**: `tests/v2/run.lua` updated for version/group/module expectations and extended (`summary module collects roster snapshot and renders account profiles`, inventory filter query/view assertions, tooltip breakdown assertion); `tests/v2/stub.lua` adds `GetBindLocation`/`GetXPExhaustion`/`GetRestState`/`GetTimePlayed`; `docs/v2/WOW_API_NOTES.md` adds `WOW-121`; synced `CONTRACT.md`, `ARCHITECTURE.md`, `TERMINOLOGY.md`, `UI_STANDARD.md`, `README.md`, `README.zhCN.md`. Summary detail pass: stacked 7×5 px up/down triangle icon textures (accent active / muted inactive) with clickable headers; filters moved beside the title in a symmetric header row (240 px title bar + 20 px gutter + 688 px filter bar) with auto-refresh; realm total rows renamed `总计` and aligned to the same header content boxes; realm rows gain a default-expanded `-`/`+` toggle that collapses character and total rows while the header keeps the right-aligned `小计` summary. Final data/style pass: realm toggle switched from link to the bordered default button face with centered glyph; all level subtotals removed (total rows, realm subtotal, footer); item-level total converted to explicit `均`/`Avg` average over positive item-level characters only (zero/missing excluded); realm subtotal and footer retain meaningful character count / copper gold sum / played-seconds sum. Runtime log re-checked before edits (SavedVariables 15:29:37 and 16:04:27, only `perf:*` entries, no `blocked`/`forbidden`/error). `python scripts\check_v2.py` passed (101 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 115/115.
- **Deployment**: deployed via `tools\deploy.ps1` (latest backup `backups\AddOns-20261223-171601.zip`; all 11 addons installed at 2.1.0, including the Summary bordered realm toggle, removed level totals, explicit item-level average and meaningful realm/footer summaries plus `media/sort_up.tga`/`sort_down.tga`). Post-deploy log check shows only `perf:*` entries and no `blocked`/`forbidden`/error; run `/reload` in game to load the updated 2.1.0 build and re-check the log.

### Phase 2 start: equipment slot snapshot and Warband Grids equipment matrix

- **Request**: continue the v2.1 refactor plan with the Phase 2 equipment snapshot and `grids.equipment` matrix while keeping module/data separation clear and data error-free.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 17:36:18, `Logged: v2.1.0`) showed no `blocked`/`forbidden`/error entries; only `perf:memory` diagnostics (addonKB up to ~77 MB, pre-existing over-threshold memory usage).
- **Roster snapshot (`Modules/CharacterData.lua`)**: `CollectCurrentCharacter` now records `equipment` as a compact `slot → itemID` map for slots 1–19 via guarded `GetInventoryItemID("player", slot)` (nil/0 empty slots omitted; no names/icons/quality persisted); `ApplyCharacterInfo` writes it and `BuildCharacterEntries` exposes it through the `roster` service while old snapshots without `equipment` remain valid.
- **Host matrix component (`UI/Components.lua`, `UI:CreateMatrixGrid`)**: reusable virtualized matrix grid with fixed row-header column, pinned column headers with tooltips, text or `UI:CreateItemIcon` cells (quality border mandatory), per-cell tooltip callback bound to shown item icons, row click callback, `SetRows` and `emptyText`; built only from host helpers and documented in `COMPONENTS.md`/`CONTRACT.md`.
- **Grids module (`Modules/Grids.lua`, `WarbandMate.toc`, category `character`, group `warband`, order 30)**: new `grids` module with view `grids.equipment`; section bar stat counts roster characters and those with equipment snapshots; pinned header with 160 px character column + 19 × 40 px equipment slot columns (localized short labels + full slot tooltips); virtualized 28 px character rows with class-colored `Name (Lv N)` labels; 22 px quality-bordered item icons or muted `--`; native item tooltips for equipped cells; row click opens `characters`; bottom refresh hint; lazy per-session item metadata cache that only keeps entries with a resolved icon and falls back to item ID text otherwise.
- **Tests/docs**: registration/group expectations cover `grids` in `warband` after `summary`; the summary snapshot test asserts the equipment map; new test `grids module renders equipment snapshot matrix` covers controlled slot capture, 19 columns, header/row labels, icon quality border, empty placeholders, per-row binding, cache and refresh. Added `WOW-124`; updated `ARCHITECTURE.md`, `CONTRACT.md`, `TERMINOLOGY.md`, `UI_STANDARD.md`, `COMPONENTS.md`. `python scripts\check_v2.py` passed (102 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 116/116.
- **Equipment grid refinement (account-summary alignment + filters)**: character column now mirrors `summary.account` with class icon/class color and name only; added right-aligned Level (40 px, `good`) and Item Level (68 px, `warn`, missing shows `·`) columns; 19 slot columns narrowed to 36 px (total 136 + 40 + 68 + 684 = 928 px). Added auto-refresh filters beside the title (260 px title bar + 16 px gutter + 672 px filter bar): realm, faction, level band, class, race, favorites and reset; stat/rows reflect filtered results; `UI:CreateMatrixGrid` gained per-column width/padding/alignment and optional `rowIcon`. Tests updated for 21 columns, right-aligned level/item-level headers and cells, row class icon, and realm/faction/class/level-band/favorites/reset filtering. Missing-data placeholder updated from `--` to `·` across Summary and Grids (fields, item-level averages, equipment slots) with UI_STANDARD rule/tests updated. Runtime log checked (SavedVariables 17:36:18, `Logged: v2.1.0`, only `perf:memory` entries, no `blocked`/`forbidden`/error). `python scripts\check_v2.py` passed (102 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 116/116.
- **Currency grid + matrix paging**: `UI:CreateMatrixGrid` gained column paging (`pageSize`, `visibleColumns`, `page`/`pageCount`, `SetPage`, `GetPageCount`, `Configure(columns, rows, page)`, `SetColumns`), reusable pooled header/cell slots that rebind on page changes, and optional `rowTooltip`. New `grids.currencies` view lists currencies (icon + name via row icon; account-wide rows clearly marked `（账号）` in accent) against paged roster character columns (88 px, 8 per page, right-aligned quantities) with row tooltips (currency ID, warband total, tracked count). Added filters (search name/ID, scope all/character/account-wide, hide zero default on, reset) auto-refreshing, bottom pager and source hint; recorded zero renders `0`, missing snapshot/entry renders `·`; empty state covers filtered-out currencies. `WarbandMate_Inventory/Service.lua` adds `items` service method `GetCharacterCurrencies(key)` (read-only per-character currency snapshot). Tests add `grids module renders currency matrix with paging and filters` covering 10-character paging, account/character rows, zero-vs-missing data, search/scope/hide-zero/reset, empty filter, and equipment view lookup by id; docs synced (`ARCHITECTURE.md`, `CONTRACT.md`, `TERMINOLOGY.md`, `UI_STANDARD.md`, `COMPONENTS.md`). Runtime log checked (SavedVariables 17:44:37, `Logged: v2.1.0`, only `perf:memory` entries, no `blocked`/`forbidden`/error). `python scripts\check_v2.py` passed (102 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 117/117.
- **Equipment grid sorting**: character, level and item-level headers are now clickable host sort buttons (row header button + sortable column buttons) with stacked 7×5 px `sort_up.tga`/`sort_down.tga` arrows (active direction accent, inactive/other columns muted). Widths rebalanced to 128 px character + 46 px level + 70 px item level + 19 × 36 px slots = 928 px so labels and arrows fit. Default sort is character name ascending; clicking selects a column and sorts ascending (level/item-level numeric compare, ties fall back to name), clicking the active header toggles direction; reset restores name ascending. `UI:CreateMatrixGrid` gained sortable row/column header buttons (`rowHeaderOnClick`, `rowHeaderSortDir`, `sortable`, `sortDir`, `onClick`, `SetRowHeaderSort`, arrow icon assets) and exposes header/arrow widgets for tests. Tests updated for new widths, default order, all three header sort toggles, accent/muted arrow colors and reset behavior. Runtime log checked (SavedVariables 17:52:01, `Logged: v2.1.0`; only `perf:memory` plus a `perf:list` warning for `equipmentMatrixGrid` SetData 40.54ms on 42 characters; no `blocked`/`forbidden`/error). `python scripts\check_v2.py` passed (102 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 117/117.
- **Summary & equipment filters / currency grid refit / transferable currency filter**: removed the level-band filter from `summary.account` and `grids.equipment` (rebalanced filter bars: summary profile/faction/class/race/favorites/reset; equipment realm/faction/class/race/favorites/reset; tests assert `summaryLevelDropdown` absent). Transposed `grids.currencies`: characters are grouped rows by realm (realm headers, character rows with class icon/colored name + right-aligned level, per-realm `小计`, final `总计`), currency columns are unpaged icon-only headers (number-scaled widths `min(44, floor(754/N))`, icon sizes 10–18 px) with rich hover tooltips (name, ID, warband total, tracked count, account-wide/transferable tags, click-to-sort). All columns sort (character/level/currency), active currency columns show a small accent direction arrow; no pager controls. Data handling: recorded zero `0`, missing snapshot/entry `·`, account-wide currencies skipped in realm subtotals and taken from account maximum in grand total, per-character currencies summed. Replaced hide-zero filter with `可战团转移`/Transferable (default off): confirmed via WoW 11.0 API (`C_CurrencyInfo.GetCurrencyListInfo().isAccountTransferable`, fallback `C_CurrencyInfo.IsAccountTransferableCurrency`) and recorded `WOW-125`; `WarbandMate_Inventory/Service.lua` stores/aggregates `isAccountTransferable` (old snapshots nil). Tests rewritten (`grids module renders currency matrix with grouping sorting and filters`, inventory scan/aggregate transferable flag) and docs synced (`ARCHITECTURE.md`, `CONTRACT.md`, `TERMINOLOGY.md`, `UI_STANDARD.md`, `COMPONENTS.md`, `WOW_API_NOTES.md`). Runtime log checked (SavedVariables 17:59:00, `Logged: v2.1.0`; only `perf:list` equipmentMatrixGrid warning 52.59ms, no `blocked`/`forbidden`/error). `python scripts\check_v2.py` passed (102 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 117/117.
- **Business DataTable component + fixed footer + compact toolbar + column config**: added `UI/DataTable.lua` (`UI:CreateDataTable`) and migrated Summary, Equipment Grid and Currency Grid to it. The component owns a rounded outer border, pinned header, pinned 26 px footer summary row, 1 px header/footer dividers, virtualized body, sortable/icon-only headers, group header rows with toggles, subtotal/data cells, row tooltips/click/double-click/right-click hooks, `Update`/`SetData`/`SetColumns`/`SetColumnVisible`/`Refresh` APIs. Footer auto-recommends count/sum/avg/min/max from column attributes (`dataType`/`aggregate`/`aggregateValue`), computes over filtered data rows only and renders only formatted values with mouse hover tooltips describing calculation, subject, result and samples (Summary count/sum/avg; Equipment count, item-level avg, per-slot equipped counts; Currency count, per-character sums, account-wide maxima). Replaced the wide filter bars with a compact right-aligned toolbar on every page: 190 px search input component, 76 px Filters button, 70 px Refresh button, 82 px Columns button (6 px gaps in order); Filters/Columns open scrollable checkbox popovers on UIParent with fullscreen blocker. Compact filter groups: Summary profile/faction/class/race/favorites; Equipment realm/faction/class/race/favorites; Currency scope (all/character/account) and `仅可战团转移` toggle. Column config lists configurable columns, persists hidden keys in shared `hiddenColumns`, removes hidden columns from header/body/footer, and locks required character/name columns. Added equipment search and summary search; border/separator/footer checks added to tests; Summary/Equipment/Currency tests rewritten around DataTable APIs (footer values/tooltips, compact toolbar/filter/column-config popups, sorting, grouping/subtotals, transferable filter). Docs synced (`UI_STANDARD.md`, `COMPONENTS.md`, `ARCHITECTURE.md`, `CONTRACT.md`, `TERMINOLOGY.md`). Runtime log checked (SavedVariables 18:17:18, `Logged: v2.1.0`; only `perf:list` equipmentMatrixGrid warning 52.63ms, no `blocked`/`forbidden`/error). `python scripts\check_v2.py` passed (103 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 117/117.
- **Table visual polish + column sizing/horizontal scroll**: table header increased to 26 px matching the 26 px footer; column header labels default to light yellow (`value`) instead of per-column data colors; outer table border dimmed from `borderStrong` to `border`, header/footer divider alpha reduced to 0.18; table content left inset narrowed to 4 px icon/toggle and 24 px text/header indent; global slim scrollbar narrowed to 4 px with darker `scrollTrack`/dimmed `scrollThumb` colors. Removed title-bar description stats on Summary/Equipment/Currency (`SetStat("")`, title only), removed Summary in-table realm `总计` rows (footer is the total), removed Currency bottom description hint, and changed row-count footer aggregates to the `共%d项`/`%d items` structure. `UI:CreateDataTable` now supports column `minWidth`/`maxWidth`, per-column or table default `align`, table width clamping, and 100% default width: when visible column widths exceed the viewport, a draggable 6 px horizontal scrollbar appears above the footer with synchronized header/body/footer horizontal scrolling (`SetHorizontalScroll`, `GetHorizontalScroll`, `GetHorizontalScrollRange`, `HasHorizontalOverflow`); otherwise it stays hidden. Currency columns use `minWidth=56`/`maxWidth=72` (5–7 digits) and trigger horizontal scrolling when numerous. Equipment columns define min/max ranges; summary/footer alignment matches column alignment geometry. Added component test `business data table supports min max width alignment footer and horizontal scroll`; updated Summary/Equipment/Currency tests (26 px header/footer, light-yellow header, dim border, title stats removed, `共N项` footer text, currency hint removed, currency min/max). Runtime log checked (SavedVariables 18:47:11, `Logged: v2.1.0`; `perf:memory` over threshold plus prior `Modules/Chat.lua:22` secret-string comparison errors which current source already guards in WOW-127 order before string compare, to load on next `/reload`; no new blocked/forbidden errors). `python scripts\check_v2.py` passed (103 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 118/118. Docs synced (`UI_STANDARD.md`, `COMPONENTS.md`, `ARCHITECTURE.md`, `CONTRACT.md`, `TERMINOLOGY.md`).
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-191021.zip`; all 11 addons installed at 2.1.0). Post-deploy log check shows SavedVariables 19:09:46 with `Logged: v2.1.0`, only `perf:memory` entries after 18:47 (the earlier Chat.lua:22 secret-string errors stopped once the 19:04 build loaded), and no `blocked`/`forbidden`/error; run `/reload` in game to load the 19:10 build and re-check `tools\Get-WarbandMateLog.ps1`.

### Phase 2: Mythic+ keystone, weekly bests, Great Vault tracking and grid

- **Request**: continue the 2.1 refactor per the Altoholic gap plan; next Phase 2 slice adds Mythic+ keystone, weekly best and Great Vault data to `dungeon.progress` and a cross-character `grids.mythicplus` matrix.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 19:47:04, `Logged: v2.1.0`) showed only `perf:list` warnings for `equipmentMatrixGrid` (24.07ms) and `currencyMatrixGrid` (35.51ms) over the 20ms threshold; no `blocked`/`forbidden`/error entries.
- **API verification (`WOW-128`)**: verified retail M+ / Great Vault APIs before coding: `C_MythicPlus.GetOwnedKeystoneChallengeMapID/GetOwnedKeystoneLevel`, `C_MythicPlus.GetWeeklyBestForMap(mapID)` (duration, level, score), `C_ChallengeMode.GetMapTable/GetMapUIInfo`, `C_WeeklyRewards.GetActivities(Enum.WeeklyRewardChestThresholdType.Activities=1)` and `HasAvailableRewards`, plus `WEEKLY_REWARDS_UPDATE`/`CHALLENGE_MODE_COMPLETED` events. Table-returning APIs are unwrapped from `PackCall` first, values pass secret-safe `ReadNumber`/`ReadText` guards, and weekly data is stored with `weeklyResetAt` for expiry checks.
- **Tracker snapshot (`WarbandMate_Dungeon/Tracker.lua`)**: new `RecordMythicPlus()` (called from `RecordCurrent`, `PLAYER_ENTERING_WORLD`, `WEEKLY_REWARDS_UPDATE`, `CHALLENGE_MODE_COMPLETED`) stores per-character `mythicPlus = { capturedAt, weeklyResetAt, keystone, bests, vault }`: owned keystone (mapID/level/name/icon/timeLimit), per-map weekly bests capped at 24 maps (mapID/name/level/duration/score), and Great Vault M+ activities capped at 12 (`index/threshold/progress/level/activityTierID`) plus `available = HasAvailableRewards()`. All APIs are optional/guarded and missing data degrades to empty fields.
- **Weekly tracker rows (`Tracker.lua`, `Localization.lua`)**: `GetWeeklyRows` adds three rows across characters (tooltip details list per-character values):
  - `mythicplus` — owned keystone as `+level map` with time limit in tooltip; `·` when none, missing-snapshot tooltip explains no data.
  - `mythicbest` — highest weekly best as `+level · mm:ss` with all dungeon bests in tooltip sorted by level/time; expired weekly snapshots (`now >= weeklyResetAt`) show `·` with expired-refresh tooltip.
  - `vault` — Great Vault M+ slot progress `unlocked/total` (+ `★` and tooltip line when rewards are available), slot-by-slot tooltip; expired snapshots show `·` with expired-refresh tooltip.
- **Mythic+ grid (`Modules/Grids.lua`, view `grids.mythicplus`)**: fourth Grids view using `UI:CreateDataTable` (`mythicPlusMatrixGrid`) and the dungeon service `GetTrackerCharacters()` snapshots: realm-grouped character rows (class icon/name, level, per-realm `小计`), fixed 156 px `Keystone` (`+10 Dungeon`) and 110 px `Vault` (`1/3 ★` when available) columns, and dynamic 52–64 px icon-only dungeon columns (season maps from `C_ChallengeMode.GetMapTable()` unioned with snapshot maps; icons/names/time limits from snapshot or `GetMapUIInfo`). Weekly bests and vault progress past `weeklyResetAt` are shown as `·` while the owned keystone remains; realm subtotals show max keystone/weekly-best levels and `·` for vault. Every column sorts (keystone/vault/map numeric, ties by name); footer shows `共N项`, highest keystone, vault coverage count (characters with ≥1 unlocked slot) and highest weekly best per dungeon with tooltips; header icon tooltips show map name/ID/time limit/sort hint; row tooltips list level/class, keystone + time limit, weekly bests `+level (mm:ss)` and vault slots. Compact toolbar: search matches characters or dungeon name/ID (dungeon match narrows map columns), Filters popover `仅宝库可领取`/unlocked rewards only, Refresh and Columns config; row click opens `characters`.
- **Tests/docs**: new tests `dungeon tracker records mythic plus keystone weekly bests and great vault` (API capture, sorting, weekly rows/tooltips, expired/missing placeholders) and `grids module renders mythic plus keystone vault and weekly best matrix` (columns, width clamps, icons, cells, subtotals, footer aggregations, tooltips, sorting, vault filter, search narrowing, empty state, column config); Grids view-count assertions updated to 4. Synced `ARCHITECTURE.md`, `CONTRACT.md`, `TERMINOLOGY.md`, `UI_STANDARD.md`, `WOW_API_NOTES.md` (`WOW-128`) and `CHANGELOG.md`. `python scripts\check_v2.py` passed (103 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 121/121.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-195635.zip`; all 11 addons installed at 2.1.0). Post-deploy log check shows SavedVariables snapshot still 19:47:04 (`Logged: v2.1.0`) with only the pre-existing `perf:list` warnings for equipment/currency grids and no `blocked`/`forbidden`/error; run `/reload` in game to load the Mythic+ tracker/grid build and re-check `tools\Get-WarbandMateLog.ps1`.

### Phase 2: profession skill matrix (`grids.professions`)

- **Request**: continue the 2.1 refactor per the Altoholic gap plan; next Phase 2 slice is the cross-character profession matrix using existing profession snapshots.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 19:09:46, `Logged: v2.1.0`) showed only `perf:memory` entries (over threshold diagnostics), no `blocked`/`forbidden`/error entries; the prior `Modules/Chat.lua:22` secret-string errors stopped after the fixed build loaded.
- **Profession service (`Modules/Professions.lua`)**: added `Professions:GetProfessionDefs()` returning all 14 ordered profession definitions (id/en/zh/order/line) so matrix UI reads profession metadata through the service instead of duplicating the list.
- **Profession grid (`Modules/Grids.lua`, view `grids.professions`)**: new full-width `UI:CreateDataTable` view `professionMatrixGrid` with 260 px title bar and compact search/filter/refresh/columns toolbar. Rows group roster characters by realm (realm headers, class icon + name, level column, per-realm `小计：N 个角色` rows) and show all 14 professions as icon-only columns (`profession:<id>`, `minWidth=52`/`maxWidth=64`, 18 px icons from `Professions:GetProfessionIcon`), reading skills via `GetSkillEntries(profId, expansion)`. Filters: expansion selector (Midnight/The War Within/Dragonflight, default `GetCurrentExpansionKey()`) and `仅已学专业`/Only known professions toggle. Search matches profession localized/English names/ids to narrow columns, otherwise filters characters by name/realm/class. Every column sorts (character/level/profession skill numeric, ties by name); realm subtotal cells count characters with each profession; footer shows `共N项` character count and per-profession coverage counts (skill > 0) with tooltips; header tooltips show profession name, selected expansion, tracked count and sort hint; row tooltips list level/class and learned skills as `skill/max` (or explain no recorded profession); missing entries show `·`, maxed skills use `good`; row click opens `characters`; column config can hide profession columns and keeps character column required. No pager and no bottom hint.
- **Tests/docs**: new test `grids module renders profession skill matrix with expansion filters` covers all 14 definitions, 16 columns, width clamps, realm grouping/subtotals, cell placeholders/maxed colors, footer counts/tooltips, header/row tooltips, sorting name/level/skill, expansion switch, only-known toggle, profession/character search, empty state and column config; updated equipment/currency tests for 3 Grids views. Synced `ARCHITECTURE.md`, `CONTRACT.md`, `TERMINOLOGY.md`, `UI_STANDARD.md`. `python scripts\check_v2.py` passed (103 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 119/119.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-191659.zip`; all 11 addons installed at 2.1.0). Post-deploy log check shows SavedVariables snapshot still 19:09:46 (`Logged: v2.1.0`) with only `perf:memory` entries in the recent window; earlier Chat.lua:22 entries are pre-19:04 history; no new blocked/forbidden/error. Run `/reload` in game to load the profession grid build and re-check the log.

## Unreleased - 2026-12-23

### Profession skill progress uses global inline progress component

- **Reported request**: 专业熟练度进度的进度条组件不对，它是全局基本组件，不是放到整个行下边，而是一个内联组件，宽度固定（和普通按钮一行）上下居中，鼠标悬停显示说明。后面显示 n/m 数字，请优化调整细节。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 10 -Full` (SavedVariables snapshot 2026-12-23 16:04:27) showed no `blocked`/`forbidden`/error entries; only `perf:memory`/`perf:list`/`perf:frame` entries.
- **Global component (`UI/Components.lua`)**: added `UI:CreateInlineProgress(parent, opts)` — a global inline progress base component with a fixed 120 px track, 8 px gap and 54 px right-aligned value label, 22 px height matching common buttons and vertical centering. It composes `UI:CreateProgressBar` (`variant = "skill"` mint tokens by default, `barHeight` 8 skill / 4 pill), exposes `bar`/`fill`/`valueLabel`/`SetValue(current, maximum, displayText)`/`SetProgress`/`GetValueText`, displays `n/m` after the bar, enables mouse with a localized hover explanation tooltip (including current value; `opts.tooltip` overrides) and forwards `OnMouseUp` to its clickable parent so rows remain clickable through the bar.
- **Profession surfaces (`Modules/Professions.lua`, `WarbandMate_Archaeology/Views.lua`, `WarbandMate_Cooking/Views.lua`, `WarbandMate_Fishing/Views.lua`)**: removed the full-width bars stretched under character rows/companion panels. Skill and recipe rows now render the inline component at the right edge vertically centered (the old right label is hidden); overview cards show it inline on the bottom row only when a character filter is active and hide the duplicate `n/m` count label; the level-3 detail card places it on the right of the `Skill` row with `detailSkillValue` aliasing its value label; companion Fishing/Cooking/Archaeology skill rows place it directly after the `Skill` label. Concentration bars are unchanged.
- **Docs/tests**: updated `docs/v2/UI_STANDARD.md`, `docs/v2/COMPONENTS.md` and `docs/v2/CONTRACT.md`; `tests/v2/run.lua` asserts fixed 120/22 geometry, right-side value label text/position, tooltip show/hide with current value, click forwarding, and inline placement on overview/skill/recipe/detail/companion surfaces. `python scripts\check_v2.py` passed (102 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 116/116.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-173450.zip`; installed `Components.lua`/`Professions.lua`/companion `Views.lua` matched source by SHA-256). World of Warcraft was running; post-deploy `tools\Get-WarbandMateLog.ps1` snapshot 2026-12-23 17:27:53 shows `Install: v2.1.0`, `Logged: v2.1.0` with only `perf:*` entries and no `blocked`/`forbidden`/error. Run `/reload` in game to load the new build and re-check the log.

### Dungeon catalog shows up to 10 boss avatars with a + overflow pseudo avatar

- **Reported request**: 副本列表的首领头像数量太少，超过10在最后侧增加一个伪头像中间加号代表超过10个首领
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 10 -Full` (SavedVariables snapshot 2026-12-23 16:04:27) showed no `blocked`/`forbidden`/error entries; only `perf:memory`/`perf:list`/`perf:frame` entries.
- **Boss avatar row (`WarbandMate_Dungeon/Views.lua`, `Localization.lua`)**: raised `CATALOG_BOSS_MAX_VISIBLE` from 5 to 10. When an instance has more than ten bosses, the row shows ten circular `BossAvatar` portraits plus one matching right-end overflow pseudo avatar with a centered `+` (`overflowLabel`), hidden portrait texture and kill slash; its tooltip reports the remaining boss count (`WM_DG_BOSS_OVERFLOW_TITLE`/`WM_DG_BOSS_OVERFLOW_FMT`) while clicking still opens instance detail. Reused rows hide the overflow slot again when the next instance has ten or fewer bosses, and the boss bar width stays 276 px for ten bosses / 304 px with the overflow slot.
- **Docs/tests**: updated `docs/v2/UI_STANDARD.md` and `docs/v2/COMPONENTS.md`; `tests/v2/run.lua` asserts the 10-avatar cap, 304 px overflow layout, `+` pseudo avatar state, remaining-count tooltip and cleanup on rebind. `python scripts\check_v2.py` passed (102 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 116/116.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-172427.zip`; installed `Views.lua`/`Localization.lua` matched source by SHA-256). World of Warcraft was running; post-deploy log still showed the 16:04:27 snapshot with only `perf:*` entries and no `blocked`/`forbidden`/error. Run `/reload` in game and re-check the log.

### Item icons always show quality-colored borders (shared rule)

- **Reported request**: 梳理当前的实现要确保物品是按照等级显示对应的图标边框，比如灰、白、绿、蓝、紫、橙等，并沉淀为规则，不要再让我反复说了
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 15:10:29) showed no `blocked`/`forbidden`/error entries; only `perf:memory`/`perf:list`/`perf:frame` entries.
- **Shared quality border helper (`UI/Style.lua`, `UI/Components.lua`)**: added `UI:ApplyItemQualityBorder(frame, quality, opts)` using `UI.Data.QualityColor` (0 gray, 1 white, 2 green, 3 blue, 4 purple, 5 orange, 6 artifact gold, 7 heirloom cyan; unknown falls back to common white) with a rounded border overlay; `UI:CreateIcon` accepts `quality`/`qualityColor` and exposes `SetItemQuality`/`SetQuality`; new `UI:CreateItemIcon(parent, opts)` always applies a quality border (default common white) so item icons cannot be created bare. Existing `CreateItemButton`, `CreateToyButton`, `CreateTransmogButton` and `CreateCollectionCard` keep using the same quality tokens on their border surfaces.
- **Item surfaces (`WarbandMate_Dungeon/Catalog.lua`, `Views.lua`, `LootView.lua`, `Preview.lua`, `Modules/Collection.lua`)**: dungeon detail loot rows, loot browser rows/detail and preview card icons now use `UI:CreateItemIcon` + `SetItemQuality(info.quality)` on every bind; `GetItemInfo` resolves missing quality from `C_Item.GetItemInfo` and `C_Item.GetItemQualityByID`; collection cards always receive a quality color with common white fallback. Audited remaining `UI:CreateIcon` call sites: class/race/profession/expansion/map/delve/macro/currency/category/settings icons stay neutral; item/toy/transmog buttons and collection rows already carry quality borders.
- **Rule/docs**: codified the mandatory item icon quality-border rule in `docs/v2/UI_STANDARD.md`, `docs/v2/COMPONENTS.md` and `docs/v2/CONTRACT.md`; recorded `WOW-123` in `docs/v2/WOW_API_NOTES.md`.
- **Tests**: `tests/v2/run.lua` asserts the 0-7 quality palette, `CreateIcon`/`SetItemQuality`/`CreateItemIcon` border colors, and dungeon loot row/detail/preview quality borders. `python scripts\check_v2.py` passed (101 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 115/115.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-151937.zip`; all 11 addons installed at 2.1.0 and edited Lua files matched source by SHA-256). World of Warcraft was running; post-deploy `tools\Get-WarbandMateLog.ps1` still showed the 15:10:29 snapshot with only `perf:*` entries and no `blocked`/`forbidden`/error. Run `/reload` in game and re-check the log.

### Dungeon loot uses native item tooltips and accurate item types

- **Reported request**: 副本战利品悬停使用原生物品预览，并按原生物品类型显示分类，而不是一律显示幻化
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 15:00:16) showed no `blocked`/`forbidden`/error entries; only `perf:list`/`perf:memory`/`perf:frame` entries.
- **Item metadata (`WarbandMate_Dungeon/Catalog.lua`, `Localization.lua`)**: `GetItemInstantInfo` now also returns native `itemType/itemSubType`; `GetItemInfo` stores `itemType`, `itemSubType` and item `link`, and no longer defaults every non-mount/pet/toy item to `kind = "transmog"`. Equipment items (equipLoc or classID 2/4) are classified as `equipment`, pure transmog items as `transmog`, and others as `item`. Added `Dungeon:GetItemTypeText(info)` returning mount/pet/toy labels, else the client `itemSubType` / `itemType`, then the equip-slot label, then `装备 / 物品`; added `WM_DG_KIND_EQUIPMENT`.
- **Native preview tooltip (`Views.lua`, `LootView.lua`, `Preview.lua`)**: loot row/detail hover now returns a native `UI:AttachTooltip` spec `{ native = { kind = "item|mount|toy|pet|transmog", itemID = ..., link = ... } }`, so Blizzard's `GameTooltip:SetItemByID` / `SetToyByItemID` / `SetMountBySpellID` / `SetCompanionPet` renders the native item preview (with link/text fallback) while the optional `collection.lootPreview` try-on card remains. Loot row meta and loot view detail meta now use `Dungeon:GetItemTypeText(info)`; Preview card fallback uses the same type helper.
- **Tests/docs**: updated loot locator and dungeon detail tests to assert native `GameTooltip` calls/show/hide, equipment subtype classification (not transmog) and mount type label. Recorded `WOW-122` and updated `UI_STANDARD.md`. `python scripts\check_v2.py` passed (101 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 115/115.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-151114.zip`; installed copies matched source by SHA-256). World of Warcraft was running; run `/reload` in game and re-check `tools\Get-WarbandMateLog.ps1`.

### Unify Shift-drag movement across all floating panels

- **Reported request**: 所有浮动面板统一支持按住 Shift 拖动移动，并新增默认勾选的设置项
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 14:45:00) showed no `blocked`/`forbidden`/error entries; only `perf:*` entries.
- **Panels (`Modules/StatsPanel.lua`, `Modules/InfoBar.lua`, `WarbandMate_Fishing/Hud.lua` + `Manifest.lua`, `WarbandMate_Leveling/Views.lua` + `Manifest.lua`)**: all four floating panels now use one default-on `按住 Shift 拖动移动 / Shift-drag to move` checkbox. Checked requires holding Shift to drag; unchecked blocks dragging completely (even with Shift held). Removed the old modifier selector (`moveModifier`) from Stats Panel, Fishing HUD and Leveling HUD; drag callbacks use `UI:EnablePanelDrag` with `modifier = "shift"` and an option-gated `canMove`. InfoBar `shiftMove` unchecked now disables dragging instead of allowing direct drag. Localization updated for the new label/description.
- **Tests/docs**: updated settings hierarchy assertions (modifier options removed), Stats/Fishing/InfoBar drag tests for unchecked-blocking behavior, and added Leveling HUD Shift-drag option/drag gating coverage. Updated `UI_STANDARD.md` and `WOW-119`. `python scripts\check_v2.py` passed (100 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 114/114.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-150025.zip`; installed copies matched source by SHA-256). World of Warcraft was running; run `/reload` in game and re-check `tools\Get-WarbandMateLog.ps1`.

### Dungeon detail 2:1:1 layout, adaptive full map, simplified lists and uncollected-only filter

- **Reported requests**: (1) 副本详情改为地图 + 首领 + 战利品 2:1:1 布局；地图宽度 100%，高度自适应，全部显示且不变形；(2) 首领列表右侧收藏进度只显示数字，不要“战利品”三字；(3) 战利品列表名称下边只显示类型，不显示首领来源与是否收集（已有颜色区分）；(4) 战利品列表右上角下拉改为默认勾选的“仅未收藏”勾选框。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 14:45:00) showed no `blocked`/`forbidden`/error entries; only `perf:memory` entries.
- **2:1:1 layout and adaptive map (`WarbandMate_Dungeon/Views.lua`)**: columns are now map 462 px (`x = 0`), boss list 231 px (`x = 474`) and loot list 231 px (`x = 717`) with 12 px gutters. Map width fills 100% of the map column; `RenderMapArt` uses contain-fit (`scale = 462 / layerWidth`) with height `layerHeight * scale`, origin `0,0`, full tile UVs and no cropping/distortion. `UpdateMapColumnLayout` resizes `mapArea`/`mapPanel`, repositions the footer/target panel, and overlays the footer on the map bottom for tall maps (`height > 420`) so square 512×512 maps render 462×462 with the 42 px single-row target panel at `y = -514` inside the 556 px viewport.
- **Simplified boss/loot rows (`Views.lua`, `Localization.lua`)**: boss meta text is only `collected/total` (no `战利品/drops` suffix); loot row second line shows only `KindText(info.kind)` (no boss source); removed collected/uncollected status text/dot while keeping dimmed name/icon color for collected entries. Row geometry adjusted for 219 px rows (boss avatar 24 px, compact labels; two-line loot rows 44 px).
- **Uncollected-only checkbox (`Views.lua`, `Localization.lua`)**: replaced the loot filter dropdown with `仅未收藏 / Uncollected only` checkbox at top-right of the loot header, default checked; checked hides collected loot, unchecked shows all; selection still narrows loot to the selected boss.
- **Tests/docs**: updated detail/raid/historical/map-art layout assertions and added checkbox default/filtering plus square-map adaptive height/footer-overlay assertions. Recorded `WOW-120` and updated `UI_STANDARD.md`. `python scripts\check_v2.py` passed (100 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 114/114.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-145752.zip`; installed copies matched source by SHA-256). World of Warcraft was running; run `/reload` in game and re-check `tools\Get-WarbandMateLog.ps1`.

### Move Info Bar above bag bar and add default-on Shift-drag moving

- **Reported request**: 信息栏被包裹遮挡了，请适当往上移动，并且在设置项增加 Shift 移动选项并进行支持，默认勾选。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 14:19:27) showed no `blocked`/`forbidden`/error entries; only `perf:memory`/`perf:list` entries.
- **Anchor placement (`Modules/InfoBar.lua`)**: `ResolvePerformanceAnchor` now prefers visible `BagsBar` (`TOPRIGHT`, `-4, 8`), then `MicroMenuContainer`, then `MicroMenu` with a raised fallback offset (`-4, 34`), then `MainMenuBar`, and finally `UIParent` (`BOTTOMRIGHT`, `-14, 84`), so the readout sits above the bag slots instead of being covered by them.
- **Shift-drag support (`Modules/InfoBar.lua`)**: the FontString now lives inside a transparent mouse-enabled `WarbandMatePerformanceBarFrame` container using `UI:EnablePanelDrag`; dragging saves `infoBarX/infoBarY` in module settings values and restores the saved position, while `Frame:IsMoving()` skips re-anchoring during a drag so the 1 s refresh ticker cannot interrupt movement. Added `infobar.performance` boolean option `shiftMove` (`Shift-drag to move / 按住 Shift 拖动移动`, default `true`): checked requires Shift to drag, unchecked allows direct dragging; option changes apply live at drag time.
- **Tests/docs**: `tests/v2/run.lua` asserts the default-on option metadata, BagsBar-preferred anchor with raised MicroMenu/UIParent fallbacks, wrapper/label relationship, movable/mouse-enabled drag container, Shift gating, unchecked direct drag, position save/restore and live option behavior. Recorded `WOW-119` in `WOW_API_NOTES.md` and updated `UI_STANDARD.md`. `python scripts\check_v2.py` passed (100 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 114/114.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-144806.zip`; installed copies matched source by SHA-256). World of Warcraft was running; run `/reload` in game and re-check `tools\Get-WarbandMateLog.ps1`.

### Dungeon detail: full-width header, flush map, 1:1:1 map/boss/loot layout and loop-seam trail fix

- **Reported requests**: (1) 顶部通栏显示副本名称，当前位置不够把难度挤到第二行；(2) 地图四周有空白，盛满当前区域；(3) 地图 + 首领 + 战利品按 1:1:1 布局，选中首领显示该首领战利品，否则显示全部战利品；(4) 修复路线动画结束重新开始移动时出现终点到起点拖尾的问题。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 14:19:27) showed no `blocked`/`forbidden`/error entries; only `perf:memory`/`perf:list` entries.
- **Full-width header (`WarbandMate_Dungeon/Views.lua`)**: detail toolbar now spans the full 948 px content width at 36 px height; instance icon sits at far left, instance name label spans `x = 30..344` (`y = -10`, top-left anchored so it is visible), difficulty buttons start at `x = 356` on the same row (`y = -7`), sync at `x = 716`, reset at right inset 90 and entrance at top-right. Content starts at `y = -44`.
- **1:1:1 layout and flush map (`Views.lua`)**: body uses three equal 308 px columns with 12 px gutters: map column at `x = 0` (308×300 map canvas flush to the 308×336 map panel top/left/right edges, footer at `y = -306`, 96 px `打开地图` button, 72 px target panel below), boss list at `x = 320` and loot list at `x = 640`. Removed the `首领列表 / 战利品` switching tabs and drop-scope dropdown; both virtualized lists stay visible simultaneously (boss rows 38 px pitch, loot rows 44 px two-line pitch, 292 px width). Selecting a boss filters the loot column to that boss's drops, clearing selection restores all-boss loot, and the loot header keeps the collected filter dropdown. Narrow-row labels/avatars/status were repositioned for the 308 px columns.
- **Route animation seam (`Views.lua`)**: `DrawTrailLines` now clamps active trail length to `min(trailLength, distance)` and samples from `max(0, distance - activeTrail)`, so when `distance` wraps from `total` back to 0 the trail grows forward from the route start instead of drawing a segment from route end back to route start. Applies to both the detail floor map and the world-map overlay.
- **Tests/docs**: updated dungeon detail layout, raid difficulty row, historical header and map-art crop assertions; added assertions for 1:1:1 column geometry, flush map canvas, simultaneous visible boss/loot lists, selected-boss-only loot filtering and loop-seam trail segment length. Recorded `WOW-118` in `WOW_API_NOTES.md` and updated `UI_STANDARD.md`. `python scripts\check_v2.py` passed (100 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 114/114.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-144251.zip`; installed copies matched source by SHA-256). World of Warcraft was running; run `/reload` in game and re-check `tools\Get-WarbandMateLog.ps1`.

### Add mint skill progress bars across profession pages

- **Reported request**: 专业的熟练度进度增加进度条，样式参考 mint fill on dark rounded track。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 12:04:34) showed no `blocked`/`forbidden`/error entries; only `perf:memory`/`perf:list` entries.
- **Skill bar style (`UI/Style.lua`, `UI/Components.lua`)**: added mint tokens `skillProgressFill` / `skillProgressTrack` / `skillProgressTrackBorder` and vertical micro-gradient `skillProgressFillTop` (`0.700, 0.945, 0.835`) → `skillProgressFillBottom` (`0.500, 0.845, 0.705`); `UI:CreateProgressBar` supports `variant = "skill"` with default height 8, full pill radius up to 4 px (`ui_round_4.tga` track, inner `ui_round_3.tga` fill), rounded dark track, mint fill and hidden inline text label so numeric values stay in the surrounding stat text.
- **Profession displays (`Modules/Professions.lua`, `Fishing/Views.lua`, `Cooking/Views.lua`, `Archaeology/Views.lua`)**: overview cards show a mint skill bar only when a character filter yields a learned skill ratio; skill-by-character rows use the mint bar (`75/100` text remains on the right); level-3 detail skill card uses the mint bar; Fishing and Cooking skill bars convert to the mint rounded style and remove duplicate inline text; Archaeology overview adds a mint skill bar under the skill/bonus rows. Recipe progress bars and concentration bars keep their existing styling.
- **Tests/docs**: `tests/v2/run.lua` asserts the `skill` variant tokens, rounded masks, mint gradient, fill width/zero fill, hidden label, overview bar show/hide rules, skill row and detail bar styling, and one mint skill bar on each Fishing/Cooking/Archaeology companion page. Updated `UI_STANDARD.md` (tokens and profession page spec). `python scripts\check_v2.py` passed (100 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 114/114.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-135508.zip`; installed copies of all 9 edited Lua files matched source by SHA-256). World of Warcraft was running; the SavedVariables log is still the 2026-12-23 12:04:34 snapshot with only `perf:*` entries, so run `/reload` in game and re-check `tools\Get-WarbandMateLog.ps1`.

### Promote Collection and Macros to first-level category tabs

- **Reported request**: 战团藏品改成一级选项卡藏品，宏命令改成一级选项卡宏。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 12:04:34) showed no `blocked`/`forbidden`/error entries; only `perf:memory`/`perf:list` entries.
- **Navigation (`Core/Runtime.lua`)**: added first-level categories `collection` (`藏品 / Collection`, order 4) and `macros` (`宏 / Macros`, order 6) to `CATEGORY_ORDER` / `CATEGORY_LABELS`; bottom category strip order is now 角色 · 物品 · 探索 · 藏品 · 界面 · 宏 · 专业 · 设置.
- **Modules (`Modules/Collection.lua`, `WarbandMate_Macros/Manifest.lua`)**: collection module moved to `category = "collection"` and renamed to `藏品 / Collection` (search keywords still include 战团藏品); macros module moved to `category = "macros"` (title already `宏 / Macros`). Explore top strip now shows 地下城与团队副本 · 地图与传送 · 任务; Interface top strip drops Macros.
- **Tests/docs**: updated category order/count, labels, Explore/Interface group expectations, first-level collection/macros group assertions, bottom category tab label/active checks, and collection module title assertion; synced `CONTRACT.md`, `TERMINOLOGY.md`, `UI_STANDARD.md`, `ARCHITECTURE.md`, `README.md`, `README.zhCN.md`. `python scripts\check_v2.py` passed (100 Lua files / 11 addon folders); `lua tests\v2\run.lua` passed 114/114.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-135508.zip`; installed copies of edited Lua files matched source by SHA-256). Run `/reload` in game and re-check `tools\Get-WarbandMateLog.ps1`.

### Add inline panel and reload markers to setting rows

- **Reported request**: 对设置项进行标识：拥有独立面板的设置项后面增加面板图标，需要重载页面的设置项后面增加刷新图标。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 12:04:34) showed no `blocked`/`forbidden`/error entries; only `perf:memory`/`perf:list` entries.
- **Renderer (`Settings/Renderer.lua`, `UI/Components.lua`)**: 新增 `ResolveSettingMarkers` / `SettingMarkerReserve` / `AddSettingMarkers`：feature、option、自定义 boolean/button/value 行按元数据 `panel = true`（别名 `hasPanel`）在标题文字后追加 14 px 面板图标，按 `reload = true` / `requiresReload = true` 追加 14 px 刷新图标；两项同时存在时依次为面板、刷新（4 px 间距）。图标通过 `UI:CreateIcon(..., crop = false)` 创建（`UI:CreateIcon` 新增 `opts.iconOpts` / `crop = false` 支持，避免 8% `SetTexCoord` 裁切自定义字形），分别以 `info` / `accent` 着色、禁用时随行降至禁用透明度，具有 `独立面板 / Independent Panel` 与 `需要重载界面 / Requires UI Reload` 结构化悬停提示；标签宽度预留图标空间，图标按实际文字测量宽度紧跟标题，按钮行/值控件行不会与右侧控件重叠。
- **Metadata (`Core/Runtime.lua`, manifests/modules)**: `Registry:BuildControls` 为生成的 feature/option 控件透传 `panel` 与 `reload`（feature 的 `reload` 会传给其 option 行，feature 的 `panel` 只标记拥有者行，不传给子选项）。标记为独立面板设置项：`fishing.hud`、`leveling.hud`、`dungeon.delveHelper`、`statspanel.show`、`infobar.performance`、`gearlv.panel`、`collection.lootPreview`；标记为需要重载：`windowmove.resetPositions`、`windowmove.resetScales`（按钮点击后 `Reload:MarkPending`）及既有 `uielements.talkingHead` / `uielements.zoneText` / `uielements.bossBanner`。新增 32×32 bottom-left origin 32-bit TGA 字形 `WarbandMate/media/ui_marker_panel.tga`、`ui_marker_reload.tga`。
- **Tests/docs**: `tests/v2/run.lua` 扩展合成设置页回归（面板/刷新/双图标、面板 feature 子选项不继承面板标记、reload feature 子选项继承刷新标记、14 px 尺寸、完整 `SetTexCoord`、标题后定位），新增真实元数据标记断言，并在 TGA 测试中校验两个 marker 字形的 32×32 尺寸、descriptor=8、透明边角与可见像素。同步 `CONTRACT.md`、`UI_STANDARD.md`、`COMPONENTS.md`、`TERMINOLOGY.md`。`python scripts\check_v2.py` 通过（100 Lua files / 11 addon folders）；`lua tests\v2\run.lua` 通过 114/114（0 failed）。
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-132308.zip`; installed copies of all 11 edited Lua files and 2 new marker TGA files matched source by SHA-256). World of Warcraft was running; the SavedVariables log is still the 2026-12-23 12:04:34 snapshot, so run `/reload` in game and re-check `tools\Get-WarbandMateLog.ps1`.

### Fix dungeon route line, flow trail, boss pin badges and selected pin drift

- **Reported request**: 副本地图路线显示异常：线条像许多倾斜短直线拼成的伪路线，流动线没有完全贴合路线；地图上首领位置与序号位置不准确，选中首领后位置漂移；要求分析是数据还是渲染问题并修复。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 12:04:34) showed no `blocked`/`forbidden`/error entries; only `perf:memory`/`perf:list` entries.
- **Root cause analysis**: 导入的 `Data.lua`（RetroRuns 3.7.1）路线是 0..1 归一化折线，Classic–Dragonflight 共 148 个实例有路线点，数据本身不是逐段断裂的；旧渲染把 `SmoothRoutePoints` 的每个折线段都变成一个 `Texture` 矩形（`SetSize(length + width, width)` + `SetRotation`）再叠影线，导致矩形端帽重叠/缺口和半透明接缝，视觉上成为许多斜短条；同时世界地图 overlay 与自定义地图的动画（`waypoint_glow` 单纹理偏移）基于不同路径/直线腿，未沿同一条平滑折线按弧长采样，所以流动线与路线不贴合。Boss 图钉序号原先锚在按钮右上角 `(4, 4)` 外侧；选中图钉时对按钮自身 `SetScale(1.12)`，而 WoW 会同时缩放 Frame 的锚点偏移（原生 `MapCanvasMixin:ApplyPinPosition` 因此显式除以 `pin:GetScale()`），导致离地图左上角越远漂移越大，这与数据坐标无关。无路线点的实例/楼层仍保留相邻 Boss 图钉回退连线。
- **Rendering fixes (`WarbandMate_Dungeon/Views.lua`, `BossAvatar.lua` usage)**: 自定义副本地图与 `worldMapOverlay` 改用原生 `Frame:CreateLine` 线段（`SetThickness` / `SetStartPoint` / `SetEndPoint` / `SetColorTexture` / `SetHitRectThickness`，阴影 subLevel 2、主线 subLevel 3）替代旋转矩形纹理，并保留无 `CreateLine` 环境的纹理回退；`SampleAnimationPath` 按像素弧长在同一 `animPath`/`animLegs` 上取点，`DrawTrailLines` 用 `ROUTE_TRAIL_SEGMENTS=4` 段原生线段绘制流动尾迹，marker/导航箭头/起点提升 subLevel（6/5/6）避免被路线覆盖。选中图钉只缩放内层 32 px 头像 `1.12`，外层按钮保持缩放 1；序号改为左上角徽章锚点 `CENTER / TOPLEFT + (7, -7)`。
- **Pin accuracy (`WarbandMate_Dungeon/Catalog.lua`)**: 图钉坐标统一经 `NormalizeMapCoord` 归一化（兼容 0..1 与 0..100 输入并 clamp），`CollectMapEncounterPins` 首用 `C_EncounterJournal.GetEncountersOnMap` 并补充 `EJ_GetMapEncounter` 回退；Boss 匹配同时支持 `journalEncounterID` 与 `dungeonEncounterID`；无官方图钉时 `ApplyRouteFallbackPins` 优先取最后一段有效 `path` 的终点而不是后续 POI 点。
- **Tests/docs**: `tests/v2/stub.lua` 增加 `Line` 的 `SetStartPoint`/`SetEndPoint`/`SetThickness`/`SetHitRectThickness` 记录；`tests/v2/run.lua` 断言路线使用 `Line` 类型、端点/线宽、流动线同样为原生线、选中图钉 frame 缩放为 1 且头像缩放 1.12、序号徽章左上角锚点。同步 `docs/v2/UI_STANDARD.md` 与 `docs/v2/WOW_API_NOTES.md` 新增 `WOW-116`（Frame 缩放放大锚点偏移导致漂移）、`WOW-117`（原生 Line 绘制与同路径弧长采样动画）。`python scripts\check_v2.py` 通过（100 Lua files / 11 addon folders）；`lua tests\v2\run.lua` 通过 113/113（0 failed）。
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-131144.zip`; installed `WarbandMate_Dungeon/Views.lua` and `Catalog.lua` matched source by SHA-256). World of Warcraft was running; the SavedVariables log is still the 2026-12-23 12:04:34 snapshot, so run `/reload` in game and re-check `tools\Get-WarbandMateLog.ps1`.

### Unify open-action button labels to `打开**` / `Open ...`

- **Reported request**: 所有打开官方界面/目标页面的按钮统一文案为 `打开**`，例如打开地图、打开藏品、打开角色、打开工程、打开钓鱼等；排查并修复。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 12:04:34) showed no `blocked`/`forbidden`/error entries; only `perf:memory`/`perf:list` entries.
- **Button labels**: 收藏页官方按钮改为 `打开藏品 / Open Collection`（tooltip 标题与 Alt+左键提示同步）；副本详情地图按钮、导航地图按钮与 MapNotes 地图按钮统一为 `打开地图 / Open Map`；副本战利品详情按钮改为 `打开藏品 / Open Collection`（宽度 104→120）；MapNotes 主操作按目标动态显示 `打开副本 / Open Instance`、`打开传送 / Open Teleport`，专业标记动态显示 `打开<专业名> / Open <Profession>`（例如 `打开工程学`、`打开钓鱼`，保留官方术语 `工程学`）；宏伟宝库保持 `打开宏伟宝库 / Open Great Vault`，日志保持 `打开日志`；专业页面快捷命令帮助同步为 `打开<专业名>` 风格。
- **Tests/docs**: 更新 `tests/v2/run.lua` 断言（收藏、副本、MapNotes 按钮文案与专业动态标签、命令帮助）；同步 `docs/v2/UI_STANDARD.md`、`docs/v2/TERMINOLOGY.md`、`docs/v2/MAP_NOTES_PLAN.md` 的 `打开**` 动作按钮规范。`python scripts\check_v2.py` 通过（100 Lua files / 11 addon folders）；`lua tests\v2\run.lua` 通过 113/113（0 failed）。
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-125024.zip`; installed copies of all 7 edited Lua files matched source by SHA-256). World of Warcraft was running; the SavedVariables log is still the 2026-12-23 12:04:34 snapshot, so run `/reload` in game and re-check `tools\Get-WarbandMateLog.ps1`.

### Fix class and profession diagonal gradient mask artifacts

- **Reported request**: ???????????????????????????????/???????
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 12:04:34) showed no `blocked`/`forbidden`/error entries; only `perf:memory`/`perf:list` entries.
- **Root cause and media fix (`WarbandMate/media/`)**: `ui_fade_diag_bl_tr.tga`?`ui_scrim_diag_bl_tr.tga` ??????????????? top-left origin?TGA descriptor `0x28`????????? bottom-left origin?descriptor `0x08`?????????????/??????????????/???????????/?????????? 64?64 32-bit ??? TGA?`descriptor=8`?bottom-up ????????????fade ???????????scrim ???????????????????????? / scrim ??? 0????? 6 ? collection ?? TGA ??????????????
- **Regression and docs (`tests/v2/run.lua`, `docs/v2/WOW_API_NOTES.md`)**: ?? `WOW-115` ???? TGA origin/??????? `diagonal card masks use bottom-left TGA orientation and fade correctly` ??????????????? descriptor=8?64?64 ????? alpha ???????/??????`python scripts\check_v2.py` ???100 Lua files / 11 addon folders??`lua tests\v2\run.lua` ?? 113/113??? 1 ?????
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-123402.zip`; installed media hashes matched source for all 10 normalized TGA files). World of Warcraft was running; run `/reload` in game and re-check `tools\Get-WarbandMateLog.ps1`.

### Macro tabs use 1:2 layout, compact icon+name cards and editor quick commands

- **Reported requests**: 通用宏、常用宏改为左右 1:2 布局；左侧标题栏简化为标题+数量、搜索框（通用宏）/职业筛选框（常用宏）；宏卡片重新设计，只显示图标和名称；右侧编辑器增加快速命令功能，可快速插入常用的宏命令代码片段（例如对象选择代码段）辅助宏编辑。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 12:04:34) showed no `blocked`/`forbidden`/error entries; only `perf:memory`/`perf:list` entries.
- **1:2 layout and simplified headers (`WarbandMate_Macros/Views.lua`)**: 两个宏页签共用 312 px 左栏 + 12 px 间距 + 624 px 右侧编辑器（严格 1:2）。左侧标题栏只保留 `通用宏（N）`/`常用宏（N）` 标题+数量与内联控件：通用宏为名称/内容搜索框（x=144, 168×22），常用宏为职业筛选下拉框（x=154, 158×22）；移除原筛选按钮/弹出菜单、刷新按钮和“仅当前可用”复选框。列表区域从标题栏下方 32 px 开始满宽显示。
- **Macro cards (`Views.lua`)**: 通用宏与常用宏列表统一为 52 px 行距的 288×44 紧凑卡片（选中/悬停使用 `surfaceSelected`/`surfaceHover` 与 `borderFocus`/`borderStrong` 状态色），仅显示解析后的 26 px 宏图标与单行名称，移除原两行内容/分类描述预览。
- **Quick commands (`Views.lua`, `Localization.lua`, `Manifest.lua`)**: 右侧编辑器新增 `快速命令 / Quick Commands` 区域，包含 `对象 / Targets`、`条件 / Conditions`、`命令 / Commands` 三个分类页签和 3×4 的 196×22 px 片段按钮网格：对象选择（`[@target]`、`[@focus]`、`[@mouseover]`、`[@player]`、`[@targettarget]`、`[@party1]`、`[@raid1]`、`[@arena1]`、`[@boss1]`、`[@pet]`、`[@cursor]`、`[@none]`）、条件块（`[harm]`/`[help]`/`[exists]`/`[nodead]` 等）与命令片段（`/stopcasting`、`/startattack`、`/targetenemy [noharm][dead]`、`/cast [@mouseover,harm,nodead] ` 等）。点击片段在编辑框有光标时插入光标处，否则按片段类型智能追加（命令换行、条件/对象选择自动补空格或紧邻括号/逗号）；片段按钮带悬停提示，所有新增标题/分类/提示的英文与中文本地化已补齐。
- **Tests/docs**: 重写宏页签回归，覆盖 1:2 宽度与编辑器位置、简化标题/内联搜索与职业筛选、卡片尺寸与仅图标+名称、通用宏编辑/新建/删除/复制、常用宏导入/覆盖确认、快速命令分类切换与插入行为；同步 `UI_STANDARD.md`、`COMPONENTS.md`。`python scripts\check_v2.py` 通过（100 Lua files / 11 addon folders）；`lua tests\v2\run.lua` 通过 112/112。
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-122832.zip`; installed hashes matched source for `WarbandMate_Macros/Views.lua`, `Localization.lua`, `Manifest.lua`). World of Warcraft was running; run `/reload` in game and re-check `tools\Get-WarbandMateLog.ps1`.

### Profession tabs promoted to level-2 top tabs with character overview and level-3 gathering/crafting detail

- **Reported requests**: 把 11 个专业页签从 `professions` 模块内层视图提升为二级顶部选项卡；确认专注值、专业配饰、专业工具能否通过 API 读取（读不到就移除）；每个专业二级页面左侧显示所有资料片，右侧显示熟练度角色列表 / 配方角色列表（按情况显示熟练度或配方进度、专注值、专业配饰、专业工具），点击角色进入专业采集或专业生产三级页面。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 11:49:26) showed no `blocked`/`forbidden`/error entries; only `perf:memory`/`perf:frame`/`perf:list` diagnostics.
- **API verification**: 专注值通过 `C_TradeSkillUI.GetConcentrationCurrencyID(分线 skillLineID)` + `C_CurrencyInfo.GetCurrencyInfo(currencyID)` 读取；专业工具/配饰通过 `GetInventoryItemID("player", slot)` 读取槽位 20-30（`GetProfessions()` 5 个位置映射：主专业 1 的 20-22、主专业 2 的 23-25、考古学无槽位、钓鱼 28-30、烹饪 26-27）；扩展分线变体来自 `GetChildProfessionInfos()` / `GetChildProfessionInfo()`（继续遵守 `WOW-113`/`WOW-114`）。这些 API 可读取，保留并只显示在角色行/角色详情中，不再出现在总览专业卡片上；读取不到时对应字段自动隐藏，采集专业不显示专注值。
- **Top navigation (`Modules/Professions.lua`, companion `Manifest.lua`)**: `professions` 仅保留专业总览模块（单视图 `professions.overview`，3 列 × 14 专业卡片 + 资料片栏）；11 个制造/采集专业拆分为独立顶部模块 `blacksmithing`/`engineering`/`alchemy`/`enchanting`/`herbalism`/`mining`/`leatherworking`/`tailoring`/`jewelcrafting`/`inscription`/`skinning`（每个单视图 `professions.<profId>`），按总览 → 11 专业 → 钓鱼(40)/烹饪(41)/考古学(42) 排序，总计 15 个专业顶部页签。总览卡片、`/wm <profId>` 与短别名（如 `/wm bs`）、MapNotes 专业标记都直接打开对应专业模块；`/wm professions` 打开总览。
- **Profession level-2 page**: 左侧为 Exploration 风格资料片卡片栏（Midnight / The War Within / Dragonflight，含 artwork/tier/统计 tooltip）；右侧标题栏含专业图标、`角色总览 / Character Overview`、当前资料片与角色统计、共享角色下拉框。下方上下两个列表：`熟练度角色 / Skill by Character` 显示角色名/职业色、熟练度进度值与进度条；`配方角色 / Recipes by Character` 按角色聚合已学/总配方进度与进度条；每行按数据情况显示专注值（制造专业）、专业工具与专业配饰名称/槽位（来自角色级 API 数据）。
- **Profession level-3 page (`Modules/Professions.lua`)**: 点击任意角色行进入该角色在该专业/资料片的详情页：返回按钮 + 角色标题、职业/角色卡片、熟练度进度卡片、专注值卡片（仅制造专业，含回满预估）、专业工具与配饰槽位卡片；制造专业右侧为角色配方列表（`已学 n / m 配方`），采集专业（草药学/采矿/剥皮）右侧为采集记录列表；返回按钮回到角色总览。
- **Tests/docs**: 更新模块注册/顶部页签顺序、总览卡片直达专业模块、MapNotes 专业标记直达页面、专业页面双列表与条件字段、角色详情（制造/采集）及 API 分线扫描回归；同步 `ARCHITECTURE.md`、`CONTRACT.md`、`UI_STANDARD.md`、`TERMINOLOGY.md`。`python scripts\check_v2.py` 通过（100 Lua files / 11 addon folders）；`lua tests\v2\run.lua` 通过 112/112。
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-121912.zip`; installed hashes checked for all 12 changed files). World of Warcraft was running; run `/reload` in game and re-check `tools\Get-WarbandMateLog.ps1`.

### Dungeon difficulty buttons match common button height; catalog card layout, collection progress and right-edge artwork fix

- **Reported requests**: 副本列表和副本详情难度按钮尺寸与常用按钮组件一致高度并适当缩短宽度；调整副本卡片布局；卡片标题一行最右侧增加副本收藏进度 `n/m`；难度按钮组与首领头像组同一行、左右对称布局位于卡片底部且四周内边距一致；修复副本卡片背景图与边框右侧有间隙的问题。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-23 11:49:26) showed no `blocked`/`forbidden`/error entries; only `perf:memory`/`perf:frame`/`perf:list` diagnostics.
- **Difficulty buttons (`WarbandMate_Dungeon/Catalog.lua`, `Toolbar.lua`, `WarbandMate/UI/Components.lua`)**: 统一尺寸从 `96×26` 调整为 `80×22`，高度与常用按钮组件 `Style.sizes.buttonHeight` 默认值一致；`UI:CreateDifficultyButton` 默认值同步为 `80×22`，副本列表、副本详情/工具栏、列表徽章与按钮填充/规则色系保持共用；四档团队副本按钮仍可在左列内对齐。
- **Catalog card (`WarbandMate_Dungeon/Views.lua`)**: 行距 `84 px` / 卡片 `78 px`，四周统一 `12 px` 内边距；标题行：左侧 20 px 类型图标/fallback 类型文字，阴影标题位于 `y=-12`，最右侧 `x=-12` 显示副本收藏进度 `n/m`（`Dungeon:GetInstanceCollectionStats`）；底部同一行左侧为难度按钮组（`x=12`，底边居中 `y=13`），右侧为首领头像组（透明右对齐容器 `x=-12`，底边 `y=12`），两侧与底部对称对齐。
- **Right-edge artwork fix (`UI/Style.lua`, `media/ui_fade_diag_bl_tr_card.tga`, `media/ui_scrim_diag_bl_tr_card.tga`, `WarbandMate_Dungeon/Views.lua`)**: 新增副本卡片专用对角渐变遮罩与背景色 scrim：右侧边缘保持完全不透明 / scrim 右侧为 0，配合右侧/顶部/底部贴齐卡片边缘的 220×78 背景图与 `ui_round_4_border.tga` 边框覆盖层，消除背景图与边框右侧之间露底间隙。
- **Tests/docs**: 更新副本卡片行距/卡片/背景图/遮罩路径/标题位置/收藏进度/难度按钮 `80×22`/底部对称布局/头像组几何/详情与工具栏按钮尺寸回归；同步 `UI_STANDARD.md`、`COMPONENTS.md`、`TERMINOLOGY.md`。`python scripts\check_v2.py` 通过（100 Lua files / 11 addon folders）；`lua tests\v2\run.lua` 通过 112/112。
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-121912.zip`; installed hashes matched source). Post-deploy log snapshot 2026-12-23 12:04:34 showed only `perf:memory`/`perf:list` entries and no `blocked`/`forbidden`/error; run `/reload` in game to apply the latest deploy and re-check the log.

### About diagnostics uses neutral log wording and four-character action buttons

- **Reported request**: 关于页日志移除“错误”表达（诊断信息包含多种日志类型而不是只有错误日志），按钮文案统一为 4 个字：打开日志、复制信息、清除日志。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 10 -Full` (SavedVariables snapshot 2026-12-23 11:42:23) showed no `blocked`/`forbidden`/error entries; only `perf:memory`/`perf:list` diagnostics.
- **About page (`Modules/About.lua`)**: renamed visible labels to `打开日志 / 复制信息 / 清除日志` (Open Log / Copy Info / Clear Log; all three 140 px wide), stats row `日志数量 / Log Entries`, recent block `最近日志 / Recent Log`, copy summary `日志 / Log`, empty state `暂无日志记录。 / No logs recorded.`, clear feedback `日志已清除。 / Log cleared.`; manifest description/keywords now use `日志 / logs` instead of `错误 / errors`.
- **Log viewer/commands (`Core/ErrorLog.lua`, `Core/Runtime.lua`, `UI/Components.lua`)**: neutral empty log text (`暂无日志记录。 / No logs recorded.`), viewer title `WarbandMate 日志 / WarbandMate Log`, default label fallback `log`, `/wm errors` help `查看、清除或复制日志。 / Show, clear or copy the log.`, clear feedback `日志已清除。 / Log cleared.`, and `/wm version` trailing field `Logs`.
- **Tests/docs**: added regression covering About view texts (all four-character buttons and neutral log labels), empty ErrorLog text and viewer title; synced `UI_STANDARD.md` and `CHANGELOG.md`. `python scripts\check_v2.py` passed (100 Lua files, 11 addon folders); `lua tests\v2\run.lua` passed 112/112.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-115152.zip`; installed hashes checked). World of Warcraft was running; run `/reload` in game to apply and then re-check `tools\Get-WarbandMateLog.ps1`.

### Diagonal background art fades and surface-blended scrims for class/profession/expansion/dungeon cards

- **Reported requests**: 职业分布、专业总览卡片背景图高度铺满卡片，渐变方向改为图标左下到右上，并调整渲染与背景色融合；资料片、副本卡片背景图也改为图片左下到右上渐变，并调整整体渲染与背景色融合。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 10 -Full` (SavedVariables snapshot 2026-12-23 11:30:00) showed no `blocked`/`forbidden`/error entries; only `perf:memory`/`perf:list` diagnostics.
- **Media masks (`WarbandMate/media/`)**: generated 64×64 top-left-origin 32-bit TGA masks: `ui_fade_diag_bl_tr.tga` (alpha 0 at bottom-left → 255 at top-right via smoothstep) and `ui_scrim_diag_bl_tr.tga` (matching bottom-left-heavy background veil → transparent top-right). Added `Style.artwork.fadeDiagonal` / `scrimDiagonal` tokens.
- **Card watermark (`UI/Components.lua`)**: new `UI:CreateCardWatermark(parent, opts)` renders a full card-height square watermark anchored top-right, using the diagonal bottom-left→top-right fade, `ui_round_4.tga` corner clip, warm icon tint (0.90/0.86/0.80) and a `surfacePanel`-colored diagonal scrim inside the watermark holder; `SetWatermarkAlpha(alpha)` keeps the scrim slightly stronger while adjusting icon opacity. Class Distribution (`CharacterData.lua`) now uses 92×92 watermark (full 92 px card height), Profession Overview (`Professions.lua`) uses 78×78 (full 78 px card height); active/empty opacity values are 0.24/0.10.
- **Artwork cards (`UI/Components.lua`, `Dungeon/Views.lua`)**: `UI:CreateArtworkCard` defaults right-side art to `ui_fade_diag_bl_tr.tga`, adds warm artwork tint and a `BORDER`-level `ui_scrim_diag_bl_tr.tga` + rounded-mask scrim that is recolored with the card surface state (`surfacePanel`/`surfaceHover`/`surfaceSelected`/`surfaceInset`). Dungeon catalog rows use the same diagonal fade and scrim (`row.photoScrim`, hidden/shown with `row.photo`, color synced in `RefreshCardState`). Expansion rail cards inherit the diagonal fade + scrim from `CreateArtworkCard`.
- **Tests/docs**: updated class/profession watermark, expansion artwork and dungeon catalog art regressions for diagonal mask/scrim paths, full-height watermarks and rounded masks; synced `UI_STANDARD.md`, `COMPONENTS.md` and `CHANGELOG.md`. `python scripts\check_v2.py` passed (100 Lua files, 11 addon folders); `lua tests\v2\run.lua` passed 111/111.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-114814.zip`; installed hashes checked). World of Warcraft was running; run `/reload` in game to apply and then re-check `tools\Get-WarbandMateLog.ps1`.

### Difficulty buttons: official lockout hues, name-only fixed-width face and five-stage collection fill

- **Reported requests**: 难度收藏统计改为该难度全部唯一战利品（不再按坐骑/宠物/玩具/幻化/物品分类统计）；锁定规则按官方定义命名（无/每日/每周/单次）不要自定义；难度按钮只显示难度名称并统一宽度，锁定规则用不同颜色区分，按钮背景和边框用同一色系且边框更暗，背景按 0%-25%-50%-75%-100% 五档收藏进度填充（未达到阶段不进入下一档）。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 8 -Full` (SavedVariables snapshot 2026-12-23 11:10:06, and 11:30:00 after the prior `/reload`) showed no `blocked`/`forbidden`/error entries; only `perf:memory`/`perf:list` diagnostics. After deploying this build, `/reload` in game to flush SavedVariables and re-check the log.
- **Unique loot stats (`WarbandMate_Dungeon/Catalog.lua`)**: `Dungeon:GetDifficultyCollectionStats` now counts all unique `itemID` loot for the difficulty with no per-kind buckets; removed `Dungeon:GetCollectionBreakdownText` and the third return value. Tooltips show only total `collected/total` unique progress.
- **Official lockout rules (`Catalog.lua`, `Localization.lua`)**: `GetDifficultyCDRule` uses official cadence keys `none/daily/weekly/once`: normal dungeons None, heroic dungeons Daily, Mythic dungeons and all raids (including LFR) Weekly, fallback Once. Localized labels are `无 / 每日 / 每周 / 单次` and `None / Daily / Weekly / Once`; format line uses `锁定规则：%s` / `Lockout rule: %s`; no-lockout state wording is `无锁定` / `No lockout`.
- **Difficulty button redesign (`UI/Components.lua`, `UI/Style.lua`)**: shared fixed 96×26 px width across catalog, detail header and toolbar; face shows only the centered difficulty name (`ruleLabel`, `valueLabel` and progress bar removed). Added `Style.colors.lockoutRule` palette (none/daily/weekly/once); each button derives a dark tinted base, a darker same-hue border and a same-hue vertical-gradient `progressFill` sweep. Collection ratio advances in five discrete stages (`fillStage` 0..4; `0/25/50/75/100%`, threshold-only) and fill width is quantized to the reached stage. Tooltips retain state, official lockout rule, aggregate unique loot progress and click hint.
- **Dungeon views/toolbars (`WarbandMate_Dungeon/Views.lua`, `Toolbar.lua`)**: catalog rows use the shared 96×26 fixed width at `y=-27` with 4 px gaps; detail/toolbar difficulty buttons use fixed 96 px width and 4 px gaps; removed variable width/badge shrink logic and breakdown tooltip lines. Toolbar/button data now pass `ruleKey`, `collected`, `total`, `fillStage`/`fillFraction`.
- **Tests/docs**: updated dungeon regressions for official `无/每日/每周/单次` labels and rule keys, fixed 96×26 widths, single-line face, rule palette hue distinction, darker border vs fill, five-stage fill width/visibility, unique-loot stats without breakdown, and official tooltip text. Synced `UI_STANDARD.md`, `COMPONENTS.md`, `TERMINOLOGY.md` and `CHANGELOG.md`. `python scripts\check_v2.py` passed (100 Lua files, 11 addon folders); `lua tests\v2\run.lua` passed 111/111.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-114000.zip`; installed hashes checked). World of Warcraft was running; run `/reload` in game to apply and then re-check `tools\Get-WarbandMateLog.ps1`.

### Unified page/section header hierarchy and flattened settings grouping

- **Reported requests**: 统一二级页面标题/描述标题栏的上、下边距；梳理所有三级页面子区域标题栏为左侧标题+统计、右侧搜索/筛选/操作，默认不显示描述并统一上下对齐；设置页只保留一层分类，设置项父子关系最多两层，去掉之前出现的多层分组分级。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1` (SavedVariables snapshot 2026-12-23 10:48:15 and 11:10:06) showed no `blocked`/`forbidden`/error entries; only `perf:memory`/`perf:list` diagnostics. After deployment the snapshot still shows only perf entries; `/reload` in game is required to flush the new build and re-check the log.
- **Page header bar (`UI/Style.lua`, `UI/Components.lua`)**: added spacing tokens `pageHeaderTitleOffset=4`, `pageHeaderDescriptionOffset=28`, `pageHeaderToolbarOffset=4`, `sectionBarHeight=24`, `sectionBarGap=8`; `UI:AddPageHeader` now applies title/description top margins and moves the reset/reload toolbar onto the title row while keeping `pageHeaderHeight=50`, `subtabOffset=50`, `subtabContentOffset=90` so page content height is not compressed.
- **Section bar (`UI/Components.lua`)**: added `UI:CreateSectionBar` (24 px fixed height, left vertically-centered title + live stat via `SetStat`, right-aligned search/filter/action slots via `AddControl`); content starts at `sectionBarGap=8` below the bar. Applied to Profiles saved/backups/sync views (counts become live stats, section descriptions moved to hover tooltips, no inline description rows), Collection category rail/header alignment, About column headers, Dungeon catalog header (count left, search right), Delves left header, and aligned section titles/controls in Macros, Leveling history, Cooking, Archaeology, Fishing, Inventory and Dungeon Delves/Loot/Navigation/Progress views.
- **Settings hierarchy (`Core/Runtime.lua`, `Settings/Renderer.lua`, manifests)**: options stay one level under their owning feature; option-to-option parents are normalized to the feature-level parent and behavioral links use `dependsOn` (`dungeon.delveHelper.delveFastTier`, `dungeon.mapPins.bountifulOnly`, `tooltip.cursor.modifierShowInCombat`, `windowmove.drag.scaleStep`, `statspanel.show.moveModifier`, `leveling.hud.moveModifier`, `fishing.hud.moveModifier`, `waypoint.nativePin.pinpointDistance`/`hideDistance`). Renderer evaluates `dependsOn` requirements plus parent chains for disable/dim state, and indents custom controls with a parent. Grouped multi-module settings pages render only module title headers (inner feature-group/custom headers suppressed); single-module pages render flat headers with same-group features kept contiguous so headers never repeat. Collection custom controls start with a `通用 / General` header.
- **Tests/docs**: added settings hierarchy regression (no option parent points to another option, no duplicate tooltip group headers, grouped page header per module) and section bar/page header spacing assertions; synced `UI_STANDARD.md`, `COMPONENTS.md`, `CONTRACT.md`, `ARCHITECTURE.md` and `CHANGELOG.md`. `python scripts\check_v2.py` passed (100 Lua files, 11 addon folders); `lua tests\v2\run.lua` passed 111/111.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-112600.zip`; 26 checked changed host/companion files match installed hashes). World of Warcraft was running; run `/reload` in game to apply and then re-check `tools\Get-WarbandMateLog.ps1`.

## Unreleased - 2026-12-22

### Dungeon difficulty controls redesign, per-kind collection breakdown and detail two-column alignment

- **Reported requests**: 副本列表和副本详情的难度按钮需要承载难度名称、难度 CD 规则（重复/每周/每日/其他）和收藏进度（已收集/总战利品，含坐骑、玩具、小宠物等全部可统计项），用颜色与进度条区分且尺寸受控、不能只铺文字；同时首领列表显示在右侧，与标题+难度形成左右对齐布局，并调整标题与难度之间的间距。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 12 -Full` (SavedVariables snapshot 2026-12-23 10:48:15) showed no `blocked`/`forbidden`/error entries; only `perf:list` (`dungeonInstanceList`), `perf:frame` and `perf:memory` diagnostics.
- **Shared difficulty control (`UI/Components.lua`)**: added `UI:CreateDifficultyButton(parent, opts)` — a compact 26 px two-line button with difficulty name + short CD rule on top, a state-tinted progress bar + `collected/total` count below, bounded 84–108 px widths, state colors (`bad` locked, `good` repeatable, `accent` ready), selected focus surface/glow, and built-in structured tooltip. Catalog rows and detail toolbars now both use this component instead of text-only badges.
- **Catalog rows (`WarbandMate_Dungeon/Views.lua`)**: title moved to `y=-5`, difficulty buttons sit at `y=-27` with 4 px gaps and one compact row (raids' four buttons shrink to 97 px inside the text column); each button shows name, CD rule, progress bar and count, with state-tinted border/name/bar; tooltip includes state, remaining lockout, CD rule, collection progress and a per-kind breakdown. Boss portrait row remains bottom-left (24 px, up to 5).
- **Collection stats (`WarbandMate_Dungeon/Catalog.lua`)**: `Dungeon:GetDifficultyCollectionStats` now also returns a per-kind breakdown (mount/pet/toy/transmog/item) with collected/total counts across every unique loot entry of the difficulty; added `GetDifficultyCDRule`, `GetDifficultyRuleLabel` (`normal` dungeon = repeatable, `heroic`/`mythic` dungeon = daily, raids incl. LFR = weekly, fallback other) and `GetCollectionBreakdownText`; lockout snapshot entries expose `cdRule`.
- **Detail layout (`WarbandMate_Dungeon/Views.lua`, `Toolbar.lua`)**: left 468 px column now has a 30 px title row (icon/name + sync/reset/entrance actions) and a 26 px difficulty row at `y=-35` below it; the right 456 px 首领列表/战利品 panel starts at `y=0`, top-aligned with the title row (boss list on the right side of title+difficulty). Map panel starts at `y=-68` (440×300 canvas + 346 px panel), target action row remains 8 px below the map. Raid 4-button row fits exactly 28..456 (104 px each, 4 px gaps). Removed old status-dot/text-only button logic; tooltips retain official state wording and reset time.
- **Localization/docs**: added `WM_DG_CD_RULE_*` (en/zh) and synced `UI_STANDARD.md`, `COMPONENTS.md`, `TERMINOLOGY.md`; kept `首领` / `战利品` terminology.
- **Tests/verification**: `python scripts\check_v2.py` passed (100 Lua files, 11 addon folders); `lua tests\v2\run.lua` passed 110/110; updated regressions cover new button fields/heights/widths, CD rule labels (repeatable/daily/weekly), collection values/progress bars, per-kind breakdown text, click-through to detail, right-panel top alignment and title/difficulty spacing.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-105944.zip`; installed `WarbandMate/UI/Components.lua`, `WarbandMate_Dungeon/Catalog.lua`, `Toolbar.lua`, `Views.lua`, `Localization.lua` hashes match source). WoW was running; `/reload` in game to apply, then re-check `tools\Get-WarbandMateLog.ps1`.

### Profession workspace: top overview and profession tabs, expansion rail, character filter, concentration/config/tools

- **Reported requests**: (1) 专业顶端的选项卡第一个是总览，后面跟所有专业选项卡，总览点击后直接跳转到对应二级选项卡；(2) 专业界面左侧参考探索的资料片显示资料片列表；(3) 专业目前战团共享，需要按资料片和角色切换，既能系统展示又能定位某个角色在某个资料片的专业，并重新评估布局；(4) 新资料片有专注值、专业配置与专业工具。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 12 -Full` (SavedVariables snapshot 2026-12-23 10:16:54) showed no `blocked`/`forbidden`/error entries; only existing `perf:list` (`dungeonInstanceList`), `perf:frame` and `perf:memory` diagnostics.
- **Top navigation (`Modules/Professions.lua`, `UI/Components.lua`)**: replaced the `professions.overview` + `professions.workspace` pair with `professions.overview` followed by all 11 craft profession views (`professions.blacksmithing` … `professions.skinning`, titles localized); overview craft cards now jump directly to their `professions.<profId>` sub-tab (fishing/cooking/archaeology still open their companion pages). Slash commands and MapNotes profession pins target the matching `professions.<profId>` sub-tab. `UI:CreateSubTabBar` now shrinks gaps/widths to fit the 948 px content width so 12 English/Chinese tabs stay on one row.
- **Expansion and character scope (service + UI)**: added the 3 profession skill-line expansions (`midnight` 至暗之夜 / `warwithin` 地心之战 / `dragonflight` 巨龙时代) as an Exploration-style left artwork-card rail on the overview and every profession page; tier ordinal on cards and character/profession/recipe counts in tooltips. Added a shared right-header character dropdown (`全部角色 / All characters` default) that scopes overview cards and profession lists across tabs. Data is now stored per expansion (`db.professions.skills|concentration|configs|tools[profId][expansion][charKey]`); legacy `current` buckets resolve to the current expansion on read.
- **Concentration, profession config and tools (`Modules/Professions.lua`)**: `ScanCurrentCharacter` scans all 5 `GetProfessions` positions and, when a profession window is open, `GetChildProfessionInfos()` expansion variants using their variant `professionID` (`C_TradeSkillUI.GetConcentrationCurrencyID` + `C_CurrencyInfo.GetCurrencyInfo`, `C_ProfSpecs` knowledge/spec tab states); profession tools/accessories come from equipment slots 20-30 mapped to the 5 profession positions with safe uncached-item fallbacks. Module `OnEnable`/`OnDisable` registers/unregisters profession, currency, equipment and spec events for live refreshes. Each profession page has inner tabs `熟练度 / 专注值 / 专业配置 / 专业工具 / 配方 / 记录` (gatherers omit concentration); concentration rows include a progress bar and recharge estimate, config rows show unlocked specialization names + available knowledge, tools rows list equipped tool/accessory names + slot count.
- **Layout evaluation (`Modules/Professions.lua`)**: with the 220 px expansion rail and 244 px offset, the right column is 704 px; the overview was re-laid out as a 3-column grid of 14 compact 226×78 cards (12 px/8 px gaps, header meta offset from the character dropdown) so 5 rows fit the 466 px page height instead of a 4-column × 228×92 grid that overflowed both width and height. Profession pages reserve 704 px for tabs/lists (inner tabs at y=-42, scroll lists from y=-74) and share the same rail/dropdown header.
- **Localization/docs**: all new labels, empty states, tooltips, recharge/estimate strings and tab titles are bilingual. Synced `WOW_API_NOTES.md` (`WOW-113`, `WOW-114`), `UI_STANDARD.md`, `ARCHITECTURE.md`, `CONTRACT.md` and `TERMINOLOGY.md`.
- **Tests/verification**: `python scripts\check_v2.py` passed (100 Lua files, 11 addon folders); `lua tests\v2\run.lua` passed 110/110; updated the profession icon/view regression and added `professions expansion rail, character filter, concentration, config and tools` covering view order, overview tab jumps, expansion rail/default/switch, character filter, overview/lists, concentration bar/estimate, config summary, tools summary, open-window variant scan and MapNotes sub-tab routing.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-104504.zip`; installed `Modules/Professions.lua`, `UI/Components.lua` and `WarbandMate_MapNotes/Pins.lua` hashes match source). WoW was running; `/reload` in game to apply, then re-check `tools\Get-WarbandMateLog.ps1`.

### Macro list display fix and unified left header with filter popover

- **Reported request**: 修复不显示问题，统一左侧顶部的布局（子选项卡名称+数量统计，右侧放筛选按钮）。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 8 -Full` (SavedVariables snapshot 2026-12-23 01:14:11) showed no `blocked`/`forbidden`/error entries; only existing `perf:list` (`dungeonInstanceList`), `perf:event` and `perf:memory` diagnostics.
- **Macro list fix (`WarbandMate_Macros/Views.lua`)**: both `generalHolder` and `commonHolder` anchored their bottom-right to `left BOTTOMLEFT`, producing a zero-width list viewport in game (scrollbar visible but rows invisible). Both now anchor `TOPLEFT 0,-28` to `BOTTOMRIGHT left BOTTOMRIGHT 0,0` so lists render at the full left-pane width.
- **Unified left header (`Views.lua`, `Localization.lua`)**: General and Common tabs now share one header layout: sub-tab name + live count on the left (`通用宏（N）` / `常用宏（N）`) and a `筛选 / Filter` button on the right. The old inline common filter row was removed; its class dropdown + only-currently-usable checkbox moved into a popover filter menu under the button. General's filter popover contains a name/body search box and the Refresh action; active filters highlight the button and update the count/empty state. Filter buttons/popovers share level layering and tooltips; labels are localized (en/zh).
- **Tests**: extended `macro tabs split general and common macros with icons and import` for the fixed holder anchors, unified title+count headers (`通用宏（2）` / `常用宏（104）`), same top-right filter button geometry, filter popover open/close, filter control parenting, general name/body search filtering and active-button highlight; `python scripts\check_v2.py` passed and `lua tests\v2\run.lua` passed 109/109.
- **Docs**: synced `COMPONENTS.md`, `UI_STANDARD.md` and `CHANGELOG.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-102004.zip`; `WarbandMate_Macros/Views.lua` and `Localization.lua` installed hashes match source). WoW was running; `/reload` in game to apply, then check `tools\Get-WarbandMateLog.ps1`.

### Dungeon loot naming/tooltips, official map badges/route/gear, custom map frame/action row and terminology fixes

- **Reported requests**: (1) 掉落改成官方一致的名称战利品，修复名称和悬停提示问题；(2) 官方地图没有路线，官方地图有头像不再重复显示只显示序号（头像左上角徽章），右上角没有显示设置按钮；(3) 自定义地图外边框没有盛满、顶部工具栏没有对齐、左下角改为一行（左首领、右标记和导航）、自定义地图上面没有显示头像；(4) 修正 Boss 官方中文命名，不再显示 Boss 列表或 Boss 相关文案。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 5 -Full` (SavedVariables snapshot 2026-12-23 01:14:11) showed no `blocked`/`forbidden`/error entries; only `perf:list` (`dungeonInstanceList`), `perf:event` and `perf:memory` diagnostics.
- **Loot naming/tooltip (`Catalog.lua`, `Views.lua`, `LootView.lua`)**: `CollectEJLoot` now passes `EncounterJournalItemInfo` `name`/`icon`/`link` hints; `GetItemInfo(itemID, hint)` strips color codes, rejects uncached client `物品 #0`/`Item #0` placeholders, prefers client/journal names and item-link names, and uses localized `未知物品` fallback instead of raw number labels. Fixed the detail panel `GetItem` colon-call mismatch (`panel.GetItem = GetCachedItem` made `itemID` become the panel table, producing the `物品 #0` tooltip); it is now a real `panel:GetItem(itemID, hint)` method shared by rows, hover previews and structured tooltips.
- **Official world map (`Views.lua`, `UI/MapPins.lua`)**: floor boss native pins set `hideIcon = true` and `labelStyle = "badge"` so they no longer duplicate official boss avatars; only a rounded order-number badge is rendered at the avatar top-left (disabling numbers hides badge pins). `MapPins` supports badge frames with `UI:ApplySurface` styling. The world-map settings gear is anchored to `WorldMapFrame:GetCanvas()` TOPRIGHT (-50, -12) with DIALOG strata/high frame level and re-shown on refresh so the top-right button is visible. Automatic floor routes fall back to connected boss-pin legs when `GetFloorRouteSegments` is empty, and map-pin source queries wake/update the overlay when the displayed floor changes.
- **Custom dungeon map (`Views.lua`, `BossAvatar.lua`)**: `RenderMapArt` cover-fits the 440×300 canvas with per-tile visible-rect clipping and cropped `SetTexCoord` UVs plus a rounded border overlay so map art fills the outer border without overflow. Header icon/title/difficulty/sync/reset controls share one vertical center. The target action panel is a 42 px single row (selected boss avatar/name left, mark and navigate buttons right) replacing the two-row 58 px layout. `BossAvatar.Create` now anchors explicit `point` options even when no x/y offsets are passed, restoring avatars on route map pins.
- **Terminology (`Localization.lua`, `Manifest.lua`, `TrackerData.lua`, `scripts/check_v2.py`, docs)**: Chinese UI replaces every `Boss` with official `首领` and uses `战利品` for the loot tab/list/related strings (removed `战利品` from banned display terms and updated terminology docs); item fallback uses localized Unknown Item.
- **Tests**: extended dungeon detail/navigation/map-settings tests for journal loot names vs placeholder client metadata and hover tooltips, official badged boss pins/route fallback, canvas-anchored gear, cover-cropped map UVs, single-row target action bar, aligned detail title and anchored pin avatars plus Chinese terminology assertions; `python scripts\check_v2.py` passed and `lua tests\v2\run.lua` passed 109/109.
- **Docs**: synced `UI_STANDARD.md`, `COMPONENTS.md`, `ARCHITECTURE.md`, `CONTRACT.md`, `TERMINOLOGY.md`, `WOW_API_NOTES.md` (`WOW-111`, `WOW-112`) and `CHANGELOG.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-101417.zip`; installed `WarbandMate_Dungeon` Views/Catalog/Localization/BossAvatar/Manifest, `WarbandMate` UI/MapPins + Core/CollectionExtras + Modules/Collection/ItemOverlay hashes match source). WoW was running; `/reload` in game to apply, then check `tools\Get-WarbandMateLog.ps1`.

### Collection rail drops all-categories entry and defaults to mounts

- **Reported request**: 藏品左侧不需要所有分类，默认坐骑。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 5 -Full` (SavedVariables snapshot 2026-12-23 01:14:11) showed no `blocked`/`forbidden`/error entries; only `perf:list` (`dungeonInstanceList`), `perf:event` and `perf:memory` diagnostics.
- **Collection UI (`Modules/Collection.lua`)**: removed the `全部类型 / All Types` entry from the left category rail in both `collection.catalog` and `collection.wishlist`; the rail now starts with `坐骑 / Mount` (selected by default) followed by pets, toys, heirlooms, appearances, housing decor and the seven special collection groups. Wishlist also defaults to mounts and per-category wishlist counts; internal aggregate wishlist progress remains only for empty-state detection.
- **Tests**: updated collection catalog/wishlist regressions for the 13-entry rail, absence of `all`, mount default selection and per-category wishlist behavior; `python scripts\check_v2.py` and `lua tests\v2\run.lua` (109/109) pass.
- **Docs**: synced `UI_STANDARD.md`, `ARCHITECTURE.md`, `TERMINOLOGY.md`, `WOW_API_NOTES.md`, `CHANGELOG.md` and `Modules/Collection.lua` comment.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-093326.zip`, `Modules/Collection.lua` installed hash matches source). WoW was running; `/reload` in game to apply, then check `tools\Get-WarbandMateLog.ps1`.

### Collection rail restores special categories, compact header and smaller card icons

- **Reported requests**: (1) 左侧分类要包含之前特殊收藏的分类内容；(2) 右侧顶部简化，保留搜索、收集进度、打开藏品（官方藏品）；(3) 列表中卡片图标缩小，优化细节。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 5 -Full` (SavedVariables snapshot 2026-12-23 00:52:31) showed no `blocked`/`forbidden`/error entries; only `perf:memory` diagnostics.
- **Collection UI (`Modules/Collection.lua`)**: restored the seven special collection groups (dragonriding manuscripts, soulshapes, Delver's Dirigible, Pepe hats, druid forms, warlock demon skins, hunter skill books) to the left category rail in `collection.catalog` and `collection.wishlist`, backed by `ns.CollectionExtras` progress/query data with special-group wishlist counts/targets. Removed the expansion/source/status/sort dropdowns and clear button from the right header; the header now keeps only a search box, collection summary line + progress bar and the official Collections Journal button, with the grid starting at y=-56. Grid, search and progress use the selected main kind or special group; card click/preview/wishlist shortcuts work for special entries too.
- **Card details (`UI/Components.lua`)**: reduced the collection card icon from 52 px to a compact 40 px on the 216×76 card, widened the 2-line name area accordingly and kept the strong outer border/collected states; meta remains tooltip-only.
- **Tests**: updated collection catalog/wishlist regressions for the 14-entry category rail (main kinds + specials), special group switching/search/wishlist targets, compact header with no dropdowns/clear button, 40 px card icons and 3-column grid; `python scripts\check_v2.py` passed and `lua tests\v2\run.lua` passed 109/109.
- **Docs**: synced `UI_STANDARD.md`, `COMPONENTS.md`, `ARCHITECTURE.md`, `CONTRACT.md`, `TERMINOLOGY.md`, `WOW_API_NOTES.md` (`WOW-099`) and `CHANGELOG.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-010525.zip`, `Modules/Collection.lua` and `UI/Components.lua` installed hashes match source). WoW was running; `/reload` in game to apply, then check `tools\Get-WarbandMateLog.ps1`.

### Collection catalog defaults to mounts, wishlist tab and 3-column icon+name cards

- **Reported requests**: (1) 不要总览，直接显示藏品目录默认坐骑；(2) 删除掉落与外观、特殊收藏；(3) 新增心愿单，显示心愿单中的藏品列表；(4) 藏品列表显示图标+名称+外边框的卡片，1 行 3 列；(5) 优化布局和结构。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 5 -Full` (SavedVariables snapshot 2026-12-23 00:26:28) showed no `blocked`/`forbidden`/error entries; only `perf:memory` diagnostics.
- **Collection views (`Modules/Collection.lua`)**: removed the `collection.overview`, `collection.drops` and `collection.special` tabs; the module now exposes only `collection.catalog` + new `collection.wishlist` views. Catalog opens directly with `坐骑 / Mount` selected by default; the left rail lists `全部类型` + six main kinds (special collection groups removed), and both pages share the same category rail, search/expansion/source/status/sort/clear toolbar, summary/progress row, official journal button and virtualized card grid. Wishlist lists all main-kind target entries with wishlist collected/total rail counts, filters, clear, empty state and instant refresh/removal when toggling targets.
- **Card layout and structure (`Modules/Collection.lua`, `UI/Components.lua`, `UI/Style.lua`)**: `UI:CreateCollectionCard` is now a wide horizontal card (3 columns × 216×76 at the 680 px viewport, 16 px column gap, 12 px row gap) with a visible strong outer border (`collection`/`collectionDim` card states, `borderStrong` at rest and `borderFocus` hover), 52 px icon with status glyph, vertically centered 2-line name and wishlist heart; the visible meta line was removed (details stay in the native/extended tooltips). Catalog toolbar widths/spacing were compacted to fit all six controls and the summary/progress/journal row at 704 px.
- **Tests**: updated collection view/shortcut/rail regressions for default mount selection, removed overview/drops/special tabs, 3-column 216×76 cards, visible border states and icon+name-only cards; added wishlist view coverage for rail counts, category/search filters, empty state and right-click removal; kept Extras data-layer coverage while asserting `collection.special` is no longer registered.
- **Docs**: synced `UI_STANDARD.md`, `COMPONENTS.md`, `ARCHITECTURE.md`, `CONTRACT.md`, `TERMINOLOGY.md`, `WOW_API_NOTES.md` (`WOW-099` compatibility note) and `CHANGELOG.md`.
- **Verification**: `python scripts\check_v2.py` passed (100 Lua files, 11 addon folders); `lua tests\v2\run.lua` passed 109/109.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-005212.zip`, `Modules/Collection.lua`, `UI/Components.lua` and `UI/Style.lua` installed hashes match source). WoW was running; `/reload` in game to apply, then check `tools\Get-WarbandMateLog.ps1`.

### Dungeon difficulty collection pills, smooth route lines, map control sync and GPS route markers

- **Reported requests**: (1) 副本详情难度参考副本列表：直接用按钮颜色表示是否可击杀，按钮显示“难度+收集进度”，移除后面单独的收藏进度与最左侧返回按钮；(2) 副本详情路线导航要像参考图一样连续平滑，而不是断断续续的线条；(3) 地图右上角控制开关在官方世界地图中同步显示；(4) GPS/导航规划路线也要有路线标识，不能只显示目的地路标。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 6 -Full` (SavedVariables snapshot 2026-12-23 00:06:53) showed no `blocked`/`forbidden`/error entries; only `perf:memory`/`perf:list` diagnostics.
- **Dungeon detail header (`WarbandMate_Dungeon/Views.lua`, `Toolbar.lua`, `UI/Components.lua`)**: removed the back button (icon/name moved to far left) and the trailing collection progress widget; difficulty buttons now show `难度 收藏/总数` (e.g. `普通 3/8`), dynamically size to localized labels, and encode lockout/ready state through button border+label colour (`bad` locked, `good` repeatable, `accent` ready) via new `UI:CreateButton:SetStatusTint`, with status dots removed and lockout wording kept in tooltips; reset/sync/entrance buttons keep wider no-wrap labels.
- **Smooth route rendering (`Views.lua`, `Navigation.lua`)**: route segments are Chaikin-smoothed into bounded continuous polylines, extended by one stroke width to overlap joints and drawn with a dark underlay; fixed map/overlay texture rotation conversion for y-down map coordinates vs screen-up `SetRotation`; detail map animation follows the smoothed path; world map overlay builds connected paths with the same smoothing/outlines; navigation routes now project plan legs onto the displayed map when needed and draw direction arrow chevrons plus a start marker alongside the destination pin.
- **Shared map controls (`Views.lua`, `UI/MapPins.lua`)**: official world map gear menu now includes the shared dungeon-map display switches (Boss pins, Boss numbers, route, route animation) wired to `dungeon.routeMap.*`; detail-map and world-map toggles synchronize both directions, drive official floor-map boss pin visibility/number labels, route overlay visibility and route animation; `MapPins` descriptors support optional pin `label` font strings.
- **Tests/docs**: extended dungeon detail/toolbar/navigation/map-settings regressions for difficulty+collection labels, button status tint, removed back/drops widgets, smooth route/arrow/start marker overlay, shared route-map controls and native boss pin labels; synced `WOW_API_NOTES.md` (`WOW-110`), `UI_STANDARD.md`, `COMPONENTS.md` and `CHANGELOG.md`.
- **Verification**: `python scripts\check_v2.py` passed (100 Lua files, 11 addon folders); `lua tests\v2\run.lua` passed 109/109.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-003733.zip`, installed addons match source). WoW was running; `/reload` in game to apply, then check `tools\Get-WarbandMateLog.ps1`.

### Warband Collection card-grid rewrite; dungeon detail header cleanup

- **Reported requests**: (1) 深度重构“收藏 / 战团藏品”模块，按坐骑、宠物、玩具、传家宝、外观、营区以及驭龙术手稿、灵魂形态、发掘者飞艇、佩佩帽子、德鲁伊变形皮肤、术士恶魔皮肤、猎人技能书七类特殊收藏分类，改为卡片/网格列表并提供分类搜索筛选、原生图标预览、标题扩展信息与快捷键（Shift+左键发送、Ctrl+左键预览、Shift+Ctrl+左键心愿单等）；(2) 副本详情页移除顶部击杀统计、清空标记和 CD 文案（Boss 列表头像已表达击杀、难度提示已表达 CD），Boss 列表单击选中、双击切换击杀，按钮避免换行。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 8 -Full` (SavedVariables snapshot 2026-12-22 23:21:25) showed no `blocked`/`forbidden`/error entries; only `perf:memory` diagnostics and one `perf:collection.query` (`sort=expansion queryMs=40.0 threshold=30 scanned=5672 results=5672`).
- **Collection data layer (`Core/Collection.lua`, `Core/CollectionExtras.lua`)**: added `heirloom` (`C_Heirloom.GetHeirloomItemIDs`/`GetHeirloomInfo`/`PlayerHasHeirloom`, `Enum.HeirloomSource`) and `housing` 营区 (`C_HousingCatalog.CreateCatalogSearcher` async results + `GetCatalogEntryInfoByRecordID`, 12.0.5 stored/placed/redeemable collection detection) kinds with labels/colors/progress/snapshots; added `Extras.GetEntryByKey/GetProgress/GetTotalProgress/GetGroupIcon` and special sort support; wishlist aliases (`SetWishlist/ToggleWishlist/IsWishlisted/GetWishlist`) and special-key targets; precomputed sort keys (`_sortExpansion/_sortName/_sortQuality/_sortKind`) replace nested comparators to remove the 40 ms query perf warning.
- **Collection UI (`Modules/Collection.lua`, `UI/Components.lua`)**: renamed module to `战团藏品 / Warband Collection`; replaced catalog row lists with a 220 px category rail (all/main kinds + seven special groups with counts) and 704 px toolbar + virtualized `UI:CreateCardGrid` (5 × 128×118 `UI:CreateCollectionCard`s); added search, expansion/subcategory context dropdown, source/status/sort filters, clear, summary/progress, official Collections Journal button, overview 6 kinds + special summary + wishlist/recent, per-type special integration in `collection.special`; cards dim/desaturate uncollected entries, show `✓`/`×`/`★`/`♥` glyphs, native `GameTooltip` preview on icon hover (`SetMountBySpellID`/`SetCompanionPet`/`SetToyByItemID`/`SetItemByID`) and extended structured tooltip on title hover; shortcuts left/Ctrl preview (FrameXML `DressUp*` with official journal fallback), Shift send link, Shift+Ctrl or right-click wishlist, Alt official journal; `UI:CreateButton` labels explicitly disable word wrap.
- **Dungeon detail header/list (`WarbandMate_Dungeon/Views.lua`, `Toolbar.lua`, `Localization.lua`)**: removed header kill progress widgets, `清空标记` button and CD label (difficulty status dot/tooltip carries lockout/ready state); kept loot progress, sync, entrance and dungeon reset buttons with wider localized labels and no-wrap font strings; right-side boss list single-click selects (toggle selection), double-click within 0.35 s toggles that boss's kill mark with a tooltip hint; `ToggleBossKill(index)` shared by target-panel mark button and double-click.
- **Tests**: updated collection overview/catalog/special view regressions for the category rail/card grid and added `collection heirloom and housing kinds build filter and render cards` plus `collection virtual card grid and shortcuts cover preview link wishlist and journal`; updated dungeon detail/toolbar/historical header tests for removed kill stats/clear marks/CD label and added single/double-click boss list coverage; stub added `C_Heirloom`, housing searcher, `DressUp*` and `ToggleCollectionsJournal`, and `C_MountJournal.GetMountLink`.
- **Docs**: synced `docs/v2/WOW_API_NOTES.md` (`WOW-107` heirloom, `WOW-108` housing searcher, `WOW-109` preview/link shortcuts), `UI_STANDARD.md`, `COMPONENTS.md`, `ARCHITECTURE.md` and `TERMINOLOGY.md`.
- **Verification**: `python scripts\check_v2.py` passed (100 Lua files, 11 addon folders); `lua tests\v2\run.lua` passed 109/109.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261223-000113.zip`, installed addons match source). WoW was running; `/reload` in game to load the new build, then run `tools\Get-WarbandMateLog.ps1` to confirm no new errors/perf:collection.query warnings.

### Dungeon detail single-row header/map footer; catalog card redesign and expansion artwork fix

- **Reported requests**: (1) 副本详情页将工具栏、实例标题、状态卡 3 行合并为一行（左：图标+名称+难度切换，右：收集进度+操作按钮），地图下方改为地图层列表（左）+ 打开地图按钮（右），Boss 列表去掉文字状态只保留头像/选中态与右侧战利品收集/总数；(2) 资料片 12 图片错误、序号去掉固定两位零填充、卡面图片移到右侧无缝贴边、名称/难度左移并加地下城/团队副本类型标识、恢复 Boss 头像列表、难度徽章显示收集进度且点击直达对应难度详情页。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 4 -Full` (SavedVariables snapshot 2026-12-22 22:32:24) showed no `blocked`/`forbidden`/error entries; only `perf:memory` and `perf:collection.query` diagnostics.
- **Expansion artwork/ordinal fix (`UI/Data.lua`, `Localization.lua`)**: detected reused previous-expansion banner atlas (Midnight level 11) and fall back to validated logo texture so expansion 12 no longer shows the wrong banner; added `Data.ResetExpansionDisplayCache()`; ordinal format changed from `%02d` to `%d` (01 → 1). Documented as `WOW-106`.
- **Catalog card redesign (`Views.lua`, `Catalog.lua`)**: 220×86 artwork moved to the right edge flush to card top/right/bottom with `ui_fade_left.tga` mask and rounded clip; text block moved left to x=42 with a 20 px dungeon/raid type icon at x=16 (localized type text fallback); restored boss avatar row bottom-left (24 px avatars, max five, transparent container); `Catalog:GetDifficultyCollectionStats` computes per-difficulty loot collected/total (short cache) and renders `难度 收集/总数` on difficulty pills; pill tooltips include state, collection and click hint; clicking a pill calls `SetSelectedDifficulty` then opens `dungeon.route` at that difficulty.
- **Detail header/map footer/boss row consolidation (`Views.lua`, `Toolbar.lua`)**: `Toolbar.Create` gained an `inline` layout; route detail merges toolbar, instance header and progress cards into one 42 px row (back + icon + name + difficulty tabs left; kill/loot compact progress + sync + clear marks + entrance + reset right). Map bottom row now holds floor list (left), optional variant selector and world-map button (right); action bar below map only keeps selected boss context + mark/undo and navigate-to-boss actions. Right boss rows hide status text/dot (avatar + row selection carry state) and right-align collected/total loot; drops rows keep collected status.
- **Tests/docs**: updated route detail/catalog regressions (single-row header geometry, map footer button anchor, no status text on boss rows, flush-right art anchor/fade, type icon + text fallback, boss avatar sizes/row, badge progress/tooltip/click-through, ordinal 1/2, reused-banner fallback); updated `UI_STANDARD.md`, `COMPONENTS.md`, `WOW_API_NOTES.md` (`WOW-106`), localization en/zh.
- **Verification**: `python scripts\check_v2.py` passed (100 Lua files, 11 addon folders); `lua tests\v2\run.lua` passed 106/106.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261222-225936.zip`; installed `WarbandMate/UI/Data.lua` and `WarbandMate_Dungeon` (`Catalog.lua`, `Views.lua`, `Toolbar.lua`, `Localization.lua`) match source). WoW is running; `/reload` in game to load the new detail/catalog layout and re-check `tools\Get-WarbandMateLog.ps1` for new errors.

### Map display settings buttons on world map and dungeon maps

- **Reported request**: 世界地图、副本地图右上角的设置按钮功能还没实现吗？
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 6 -Full` (SavedVariables snapshot 2026-12-22 22:15:41) showed no `blocked`/`forbidden`/error entries; only `perf:collection.query`, `perf:memory` and `perf:list` diagnostics.
- **World map gear always reachable (`dungeon.mapControls`, default on)**: the top-right `WarbandMateWorldMapConfigButton` on `WorldMapFrame` (shared by world maps and native dungeon floor maps) was previously created only when the default-off `dungeon.worldMap` feature was active. Added default-on `dungeon.mapControls` feature (`Views.ActivateMapControls`/`DeactivateMapControls`) that keeps the gear button accessible; the menu now starts with a master `启用地图标记 / Enable map markers` toggle bound to `dungeon.worldMap` via new host `WarbandMateAPI:SetFeatureEnabled`, and checking any layer option auto-enables markers. Turning markers off hides pins/overlay but keeps the gear button visible.
- **Dungeon detail map gear (`Views.CreateRoute`)**: added `WarbandMateDungeonMapConfigButton` at the top-right of the route detail map panel with `WarbandMateDungeonMapConfigMenu` containing four live toggles backed by new settings `dungeon.routeMap.pins`, `.numbers`, `.route`, `.animation` (all default on). `RenderPins` now honors these settings for Boss pins, order numbers, route lines and moving-light animation; the route view refresh updates immediately.
- **Tests/docs**: added `dungeon map settings buttons configure world and route maps` covering default-on feature, route gear button/menu/checkbox effects and persistence, world map gear visibility with `dungeon.worldMap` off, master enable toggle via `SetFeatureEnabled`, auto-enable when checking an option; updated localization en/zh, `UI_STANDARD.md`, `COMPONENTS.md`, `ARCHITECTURE.md`.
- **Verification**: `python scripts\check_v2.py` passed (100 Lua files, 11 addon folders); `lua tests\v2\run.lua` passed 106/106.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261222-224044.zip`; installed `WarbandMate/Core/Init.lua`, `WarbandMate_Dungeon` (`Views.lua`, `Manifest.lua`, `Localization.lua`) match source). WoW is running; `/reload` in game to load the map settings buttons and re-check `tools\Get-WarbandMateLog.ps1` for new errors.

### Route detail layout cleanup and enlarged map area

- **Reported request**: 截图显示副本详情页重复操作较多、按钮换行、左侧地图偏小；要求重新梳理为左侧地图+操作按钮区、右侧 Boss+掉落，收紧信息并保留单一操作方式。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 6 -Full` (SavedVariables snapshot 2026-12-22 22:15:41 after `/reload`) showed **no** `blocked`/`forbidden`/error entries; the earlier 21:37:38 `SetPassThroughButtons` combat issue is resolved by `WOW-104`. Only `perf:collection.query`, `perf:memory` and `perf:list` diagnostics remain.
- **Enlarged left map area (`Views.lua`)**: route map canvas increased from 440×190 to 440×300 (map panel 346 px) with aspect-fit real map art; status cards compacted from 44 to 36 px; map bottom duplicate kill-progress label removed; single-variant instances hide the redundant variant dropdown; right panel starts aligned with the map top.
- **Single action set under the map**: removed duplicate `上一个/下一个` step buttons (boss selection stays on map pins and the right-side boss list); action bar is now 58 px with selected boss avatar/name and three non-wrapping buttons: mark/undo kill (`140 px`), navigate to boss (`160 px`, renamed from misleading `标记并导航`), and world map (`132 px`). Instance level shows the shortened selection hint and only the world map action; right tab renamed `Boss 列表 / Boss List`.
- **Tests/docs**: updated route layout regression assertions (440×300 map area, 36 px status cards, 354 px map-to-action gap, no prev/next buttons, hidden single variant, aspect-fit tile origin) and `UI_STANDARD.md`/`COMPONENTS.md`.
- **Verification**: `python scripts\check_v2.py` passed (100 Lua files, 11 addon folders); `lua tests\v2\run.lua` passed 105/105.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261222-223128.zip`; installed `WarbandMate_Dungeon/Views.lua` and `Localization.lua` match source). Post-deploy log check still shows the 22:15:41 snapshot (no blocked/forbidden/error entries; only perf diagnostics); `/reload` in game to view the new route layout and re-check the log.

### Dungeon route enhancements, world-map navigation planner and combat-safe map pins

- **Reported request**: 基于 Dungeon Maps Navigation 与 EasyFind GPS 的评估，最大化实现 Retail 可行的副本内导航与世界地图导航，尽量扩展现有原生魔兽窗体（世界地图、小地图、原生路径点），并做成可配置开关。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-22 21:41:26) showed 12 new `[blocked]` entries at 2026-12-22 21:37:38 in `太阳之井高地` combat while opening the world map: `Frame:SetPassThroughButtons() blocked` (Blizzard `MapCanvas_DataProviderBase.CheckMouseButtonPassthrough` from `map:AcquirePin`) and `UNKNOWN() blocked` from `WarbandMate/UI/MapPins.lua:165` `OnAcquired`; fixed in the same update.
- **Combat-safe world map pins (`UI/MapPins.lua`)**: `OnAcquired` no longer calls `SetPassThroughButtons`; provider `RefreshAllData`/`RemoveAllData` and `MapPins:Refresh` skip protected pin acquire/remove during `InCombatLockdown()` and set `pendingRefresh`, which `PLAYER_REGEN_ENABLED` retries automatically. Documented as `WOW-104`.
- **Dungeon route map polish (`Views.lua`, `Catalog.lua`)**: route map Boss pins show order numbers; defeated steps draw dimmed, the selected/current step keeps the bright cyan line and the next alive Boss step is highlighted gold (both on the route page and on the world-map overlay). Added `GetFloorRouteSegments`/`GetInstancesForFloorMap`; Boss pin tooltips include the localized route note.
- **Instance floor Boss pins and automatic world-map route (`Views.lua`)**: `dungeon.worldMap` now also registers `dungeon.floorBosses` on `mapPins` (boss portrait/fallback icon, killed/current/next state, route note tooltip, left-click focus/Boss page, right-click waypoint), filterable via new `dungeon.mapPins.bosses` setting and the top-right menu. The `WorldMapFrame` overlay resolves routes by priority: navigation plan > explicit route-view route > automatic current-floor dungeon route, with map/state key caching and line colors/width inherited from step state (documented as `WOW-105`).
- **World-map navigation planner (`Navigation.lua`, `NavigationView.lua`)**: new `dungeon.navigation` view searches dungeons, raids, delves, authorized MapNotes nodes and custom coordinates; plans multi-map steps through `C_Map` parent hierarchy projection (with explicit target-map fallback), shows current step and step list, opens the world map at the destination, sets the native Waypoint service (beam/Minimap arrow/native user waypoint fallback), and clears user waypoints. New `dungeon.navigation` feature defaults **off** with options `showWorldRoute`, `useWaypoint`, `autoRecalculate`; registers `dungeon.navigation` world pin source and subscribes to area-change recalculation. Added `/wm dungeon nav [map:<id>] x y [name]` and `nav clear`.
- **Tests/docs**: extended `tests/v2/run.lua` with `dungeon navigation planner, boss floor pins and combat-safe map refresh` covering route pin numbers/next-alive, floor Boss pins/filter/click, imported floor auto-route overlay, target search/plan/native waypoint/world pin/option toggles/view/command/clear and combat-deferred pin refresh. Updated `WOW_API_NOTES.md` (`WOW-104`/`WOW-105`), `ARCHITECTURE.md`, `UI_STANDARD.md`, `COMPONENTS.md` and localization en/zh.
- **Verification**: `python scripts\check_v2.py` passed (100 Lua files, 11 addon folders); `lua tests\v2\run.lua` passed 105/105.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261222-220829.zip`; installed `WarbandMate/UI/MapPins.lua`, `WarbandMate_Dungeon` (`Catalog.lua`, `Navigation.lua`, `NavigationView.lua`, `Views.lua`, `Manifest.lua`, `Localization.lua`, `Toolbar.lua`, `.toc`) and `WarbandMate_Waypoint` (`Views.lua`, `Manifest.lua`) match source). Post-deploy log check (SavedVariables snapshot 2026-12-22 22:04:17, before `/reload`) still only contains the historical 21:37:38 `blocked` entries plus `perf:memory` diagnostics; WoW is running, so `/reload` in game to load the new build and re-check `tools\Get-WarbandMateLog.ps1` for blocked/forbidden/error entries.

### Follow-up audit fixes: module separation, single map pin source, UI simplification and dependency rules

- **Reported request**: 收尾上一轮 8 项整改（侵入改动按模块分离、世界地图双轨只留一个、自动化/社交拦截二选一并取消自定义分组、性能栏独立、专业总览卡片页、设置重复与归属分散、依赖约束、命令与文案一致性）。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 4 -Full` (SavedVariables snapshot 2026-12-22 17:54:02) showed only `perf:memory`/`perf:frame` diagnostics; no current-version blocked/forbidden/error entries.
- **Intrusive defaults separated by module**: all 8 `actionbars.*` features, `leveling.hud`, `dungeon.delveHelper`, `dungeon.worldMap`, `quest.combatGlow` and the new `infobar.performance` now default off for fresh installs (existing saved choices are preserved; removed the forced Leveling HUD auto-enable migration). Passive tracking/scanning features (`leveling.track`, `inventory.autoScan`, `vendor.alerts`, `dungeon.track`, `collection.history`, `fishing.tracker`) remain default on.
- **Single world map pin source**: removed `mapnotes.worldMap` and MapNotes' `mapPins` source registration; `WarbandMate_Dungeon` (`dungeon.entrances` + `delves.entrances`, top-right filter menu, bountiful state) is now the only world-map entrance/delve pin source. MapNotes keeps its search view and optional minimap sync; description/keywords updated.
- **Automation / social blocking conflict removed**: deleted `chat.socialShield` (handlers + feature) and dissolved the custom `automation` group; `quest` is now an adventure page and `autointeraction` a standalone interface page. Removed the conflicting social-block option set entirely.
- **Independent Info Bar (`Modules/InfoBar.lua`)**: `infobar.performance` (FPS/Ping/durability) moved out of `statsPanel` into config-only `infobar` module (`interface`, order 75), default off; `OnEnable` migrates legacy `statspanel.performance` enabled/options once; `StatsPanel` now only owns the character attribute panel. Hoisted the feature id before migration and verified migration with seeded old settings.
- **Profession overview (`professions.overview`)**: added a 4-column × 14-card overview matching class-distribution cards (icon, watermark, character/recipe counts, tooltip), now the first profession tab; clicking a crafting profession selects it and switches to `professions.workspace`, clicking fishing/cooking/archaeology opens that companion page. Profession slash commands and MapNotes profession links now open the workspace view directly.
- **Settings duplicate/ownership consolidation**:
  - new `Modules/ItemOverlay.lua` (`itemoverlay`, items/bags, order 40) owns `itemoverlay.itemLevel` + `itemoverlay.collection` with one shared scope control set (`itemoverlay.showBags/showBank/showMerchant/showAuction/showOther/showFlyout`) and per-badge position/fontSize/hideKnown; legacy `gearlv.itemOverlay`/`collection.itemOverlay` settings migrate once and shared scope changes refresh active overlays live;
  - `dungeon.lootPreview` moved to `collection.lootPreview` (Collection settings) with one-time migration; Dungeon `Preview.IsEnabled` reads Collection settings with legacy fallback;
  - Tooltip ID features (`tooltip.currencyID/questID/achievementID`) ordered adjacent to `tooltip.itemid`; price features renamed to distinct `Ledger Sale Prices 账本成交价` vs `Auction Reference Price 拍卖行参考价`.
- **Dependency constraints**: `Registry:BuildControls` now honours option-level `parent` (sibling key or full control id); Renderer `IsParentEnabled` recursively checks ancestor chains and evaluates actual parent values (fixing real dimming); added parent links for `delveFastTier → delveFastEnter`, `tooltip.cursor.modifierShowInCombat → hideInCombat`, Leveling/Fishing/StatsPanel `moveModifier → allowMove`, Waypoint `pinpointDistance → showPinpoint`, `hideDistance → showInfo`, `windowmove.drag.scaleStep → allowScale`, plus existing Dungeon custom-control parents; regression covers control parent keys and live renderer dimming.
- **Command/copy consistency**: Waypoint now exposes one canonical `/wm waypoint [...]` command with `way` alias (the separate auto module command is gone); Chat exposes `/wm chat [copy]` while keeping hidden legacy `/wm chatcopy`; craft profession commands get consistent short aliases (`bs/eng/alch/ench/herb/mine/lw/tailor/jc/insc/skin`); removed duplicated usage prefixes in Dungeon/MapNotes/Waypoint help descriptions; localized hardcoded Chat/Collection module-failure fallback messages; added regression for `/wm chat copy`, waypoint alias and help formatting.
- **Tests/verification**: `python scripts\check_v2.py` passed (98 Lua files, 11 addon folders); `lua tests\v2\run.lua` passed 104/104; docs synced (`ARCHITECTURE.md`, `COMPONENTS.md`, `CONTRACT.md`, `TERMINOLOGY.md`, `UI_STANDARD.md`, `WOW_API_NOTES.md`, `LESSONS.md`, `QUALITY_AUDIT_2026-12-22.md`).
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261222-213756.zip`; installed host and companion files hash-match source). WoW is running; `/reload` in game to load the new build and flush SavedVariables (post-deploy log still the 17:54:02 snapshot), then re-check runtime log.

### Standards consolidation, full-project quality audit and core UX fixes

- **Reported request**: 把最近的优化调整梳理成标准规则并沉淀下来，然后重新对当前项目做一次完整梳理，找出不合理、冗余、冲突、不符合插件定位、交互不符合用户心智、功能设置不顺手等问题。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 5 -Full` (SavedVariables snapshot 2026-12-22 17:54:02) showed only `perf:memory`/`perf:frame` diagnostics; no current-version blocked/forbidden/error entries.
- **Standards sedimented**: appended “9. 近期优化标准规则（2026-12-22 沉淀）” to `docs/v2/LESSONS.md` (reference/authorization boundaries, compact HUD/readout rules, task-oriented tabs/lists and search deep links, shared map-pin/filter rules, compact collection data and detection fallbacks, settings/dependency/help/localization rules, audit cadence) and added UI standard bullets to `docs/v2/UI_STANDARD.md` for the performance readout, world map pin config menu, macro tabs and global search behavior (also see the new `docs/v2/QUALITY_AUDIT_2026-12-22.md`).
- **Quality audit report (`docs/v2/QUALITY_AUDIT_2026-12-22.md`)**: recorded the already-fixed defects below and prioritized open product/experience findings: 26 default-on feature flags including all 8 action-bar features and 3 HUDs (aggressive first-run UI mutation); Dungeon vs MapNotes world-map pin overlap (delve/passage pins intentionally not deduped) plus flat MapNotes category hierarchy; `chat.socialShield` block party invites/shared quests vs `auto.invite` / `quest.autoAccept` event conflicts; performance bar misfiled under Units & Nameplates › Stats Panel; profession hub excluding fishing/cooking/archaeology while they are separate top-level tabs; duplicated item-overlay settings and misplaced `dungeon.lootPreview` ownership; duplicated HUD options/missing position reset; overlapping tooltip cursor combat options; command naming inconsistencies; option-level dependency gap; docs/localization drift.
- **Fixed defects (`Core/Runtime.lua`, `UI/Window.lua`, `Modules/Collection.lua`, `WarbandMate_Dungeon/Manifest.lua`)**: (1) lifecycle now enables all registered modules including hidden ones so the hidden `weekly` module's roster-snapshot scanner actually runs, and hidden module auto commands inherit `hidden`; (2) auto-generated Chinese command help no longer inserts an extra space (`打开关于`); (3) `PrintHelp` summarizes plain page openers so `/wm help` drops from 51 lines to 17 lines in the full-load check while rich parameterized commands remain listed; (4) global search now indexes visible view titles/keywords with sub-view deep links (`viewId`), skips static hidden controls, no longer sends page results to settings, and ranks view entries above settings controls; added “猎人技能书 / special collections” compound search keywords; (5) Dungeon tracker/map-pin custom controls now declare `parent` dependencies (`dungeon.track`, `dungeon.worldMap`, `dungeon.mapPins.delves`).
- **Docs/TOC sync**: fixed stale `ARCHITECTURE.md` Collection category/views (now `adventure` with overview/catalog/drops/special), `CONTRACT.md` category example (added `items`), and `WarbandMate.toc` Notes (replaced hidden weekly-progress claim with collection/dungeon/delve wording).
- **Tests/verification**: extended `tests/v2/run.lua` with search view/deep-link/hidden-control assertions and two new regressions (`hidden legacy modules still enable background scanners without appearing in help`, `dungeon settings declare feature dependencies`); `python scripts\check_v2.py` passed (96 Lua files, 11 addon folders); `lua tests\v2\run.lua` passed 104/104.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261222-182431.zip`; installed `WarbandMate/Core/Runtime.lua`, `UI/Window.lua`, `Modules/Collection.lua`, `WarbandMate.toc` and `WarbandMate_Dungeon/Manifest.lua` hashes match source). WoW was running; `/reload` in game to load the new build and flush SavedVariables (post-deploy log still shows the 17:54:02 snapshot), then re-check runtime log.

### Special collections: Hunter Skill Books (taming tomes & manuals)

- **Reported request**: collection.special 是否有猎人技能书，如果少了请补充。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 10 -Full` (SavedVariables snapshot 2026-12-22 17:54:02) showed only `perf:memory` diagnostics; no current-version blocked/forbidden/error entries.
- **New `tametomes` group (`Core/CollectionExtrasData.lua`, `CollectionExtras.lua`)**: added `猎人技能书 / Hunter Skill Books` as the seventh special-collection group tab with 11 entries derived from the authorized ManuscriptsJournal TameTomes data: Ancient Tome of Dinomancy, Mecha-Bond Imprint Matrix, Tome of the Hybrid Beast, Blood-Soaked Tome of Dark Whispers, How to School Your Serpent, Simple Tome of Bone-Binding, Gargon Training Manual, How to Train a Dragonkin, Ottuk Taming, Cinder of Companionship and Trials of the Florafaun Hunter. Each entry stores compact factual IDs/source metadata plus English/Chinese names, notes on the tame family unlocked, and localized vendor/boss/rare/profession/zone details where applicable.
- **Collection detection & icons**: `EntryCollected` uses existing quest (`questID`), account quest (`accountQuestID` for Ottuk Taming 66444), and learned spell (`IsPlayerSpell` for non-item tomes such as Mecha-Bond Imprint Matrix) checks; `EntryIcon` now also falls back to `spellID` spell texture when no item ID exists (Ottuk Taming). Source dropdown derives `rare` / `profession` / `vendor` / `reputation` / `raid` / `zoneDrop` / `quest`; search matches localized item/source names and stored nameZh, with `工程学`, `哈籁恩达尔稀有精英` and unlock notes in structured tooltips.
- **Tests/docs**: updated `tests/v2/run.lua` special collections regression for seven groups, 11 hunter skill books, profession/rare/zoneDrop source filters, Chinese search, quest/account-quest collected states, spell icon fallback, engineering profession tooltip and new tab count; added `IsQuestFlaggedCompletedOnAccount` fixture to `tests/v2/stub.lua`. Updated `ARCHITECTURE.md`, `UI_STANDARD.md`, `NOTICE.md`, `WOW_API_NOTES.md` (`WOW-099`, 627 entries total) and `collection.special` keywords. `python scripts\check_v2.py` passed (96 Lua files, 11 addon folders); `lua tests\v2\run.lua` passed 102/102.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261222-180533.zip`; installed `WarbandMate` `Core/CollectionExtras.lua`, `Core/CollectionExtrasData.lua`, `Modules/Collection.lua` hashes match source). WoW was running; `/reload` in game to load the new tab and flush SavedVariables, then re-check runtime log.

### Real dungeon route map, world map delve pins and top-right map display filter

- **Reported request**: 当前副本导航不显示真实地图是什么问题？是否可以增加在大地图中直接显示功能，并增加右上角配置按钮，类似提供的世界地图“显示:”过滤菜单截图。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot updated 2026-12-22 17:54:02; earlier 16:24:49) showed only `perf:memory`/`perf:frame` diagnostics; no current-version blocked/forbidden/error entries.
- **Root cause & fix for real route map (`Views.lua`)**: `RenderMapArt` created map tile textures with `panel.mapArea:CreateTexture(nil, "BACKGROUND")` at sublevel 0, while host `UI:CreatePanel(..., variant="inset")` paints its border/fill on `BACKGROUND` sublevels 1–2, so the real map art was completely covered in game even though `mapUsed > 0`. Tiles now use `BACKGROUND` sublevel 3; the map is aspect-fit (`scale = min(440/layerWidth, 190/layerHeight)`) into a centered `panel.mapRect` using real `layerWidth/layerHeight/tileWidth/tileHeight`, tiles keep their true tile dimensions/ratios instead of stretching across 440×190, and boss pins, route lines, fallback segments and route animation all transform through `MapPoint(panel, x, y)`.
- **World map direct display (`Views.lua` + `Delves.lua`)**: `dungeon.worldMap` now registers a second native `mapPins` source `delves.entrances` alongside `dungeon.entrances`; `Delves:GetEntranceMarkersForMap` projects cached delve POIs across the map ancestor chain, `BuildDelveNativeDescriptors` clusters them and shows standard/bountiful icons with delve tooltips; left-click opens `地下堡 / Delves` and queues that delve, right-click sets a waypoint via the Waypoint service or `Delves:NavigateTo`. Filter settings (`dungeon.mapPins.dungeons/raids/delves/bountifulOnly/route`, defaults true/true/true/false/true) are declared as module controls and persist in module settings; raid/dungeon entrance markers are filtered independently and the world map route overlay respects the route toggle.
- **Top-right world map config button**: anchored `TOPRIGHT` on `WorldMapFrame` (`WarbandMateWorldMapConfigButton`, options icon), opens host checkbox menu `WarbandMateWorldMapConfigMenu` with `显示：` + `副本入口`, `团队副本入口`, `地下堡入口`, `仅显示丰裕地下堡`, `导航路线`. Changes refresh native pins and route overlay immediately; menu closes on re-click/world-map hide; controls are hidden when `dungeon.worldMap` is deactivated. `OnSettingsChanged` refreshes pins when settings are changed from the settings page.
- **Tests/docs**: added `dungeon route real map art and world map filter controls with delve pins` covering tile layer/sublevel, aspect-fit rect/tile ratios, pin coordinate transform, delve pin source/icons/tooltips, top-right button placement, menu checkbox labels/defaults, bountiful/delve/dungeon/raid/route filter persistence and live refresh, and click-to-open Delves with queued selection; added `WOW-103` in `docs/v2/WOW_API_NOTES.md` and updated `docs/v2/COMPONENTS.md`, `docs/v2/UI_STANDARD.md`, `docs/v2/ARCHITECTURE.md`. `python scripts\check_v2.py` passed (96 Lua files, 11 addon folders); `lua tests\v2\run.lua` passed 102/102.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261222-180052.zip`; installed `WarbandMate_Dungeon` 2.0.0 files match source). WoW was running; `/reload` in game to load the fixed route map and world map filter button, then re-check runtime log.

### Delve list, companion HUD and delve helper inspired by DelveBuddy / EasyDelves

- **Reported request**: 参考 DelveBuddy、EasyDelves 增加地下堡列表显示，并增强地下堡体验。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 10 -Full` (SavedVariables snapshot 2026-12-22 16:24:49) showed only `perf:memory`/`perf:frame` diagnostics; no current-version blocked/forbidden/error entries.
- **New `dungeon.delves` page (`DelvesView.lua`)**: added to the Dungeon module tab bar as `地下堡 / Delves`. Left column is a 468 px two-column-layout delve list scanning `C_AreaPoiInfo.GetDelvesForMap`/`GetAreaPOIInfo` across the world-map chain, deduping parent/child POIs by name + ancestor chain, sorting bountiful delves first, with 24 px icons, zone meta, `丰裕 / 当前` badges, bountiful-only checkbox, refresh button and empty state. Right column shows selected delve details + `设置路径点 / Set Waypoint` (reuses `Dungeon:NavigateToPosition`), current delve name/tier/lives/deaths + `离开地下堡 / Leave Delve`, companion name/level + XP progress bar + role/trait/combat/utility curio setup, weekly resources (Restored Coffer Keys, Coffer Key Shards earned/max/owned, Gilded Stashes, Trovehunter's Bounty, Nemesis Lure), Great Vault world activity progress + `打开宏伟宝库 / Open Great Vault`, and formatted reminders.
- **New `Delves.lua` service**: `IsInDelve`, `IsDelveComplete`, `IsInBountifulDelve`, `GetCurrentName`, `GetAllDelves`, `GetCurrentDelve`, `GetCurrentTier`, `GetLivesRemaining`, `GetDeathCount`, `GetCompanionProgress`, `GetCompanionSetup`, `GetResources`, `GetVaultActivities`, `HasAvailableVaultRewards`, `OpenVault`, `GetReminderState`, `LeaveDelve`, `NavigateTo`, `TryFastTier`, `ActivateHelper`/`DeactivateHelper`. All optional client APIs are pcall/type/secret guarded; delve scan results are cached for the session with manual refresh clearing cache.
- **`dungeon.delveHelper` feature (default on)**: adds a compact 330×96 host-built HUD at top-center shown only inside delves with delve name, tier/lives, optional companion level/XP progress bar/full bar, short reminder badges, and Leave Delve button; entering a delve prints localized reminders for unset companion role, missing Restored Coffer Keys, available Trovehunter's Bounty, or Nemesis Lure after checkpoint. Options: `显示同伴进度` (default true), `显示地下堡提醒` (default true), `快刷层级选择` (default **false**), `快刷目标层级` 1–11 (default 11). Leave Delve and opt-in Speed Run tier selection both check `InCombatLockdown`; no combat/loot automation.
- **Localization/stub/docs**: added full en/zh strings for the Delves page, HUD, options and reminders; updated module description/TOC notes/keywords; extended `tests/v2/stub.lua` with `__delveFixtures` and fixture-aware `C_AreaPoiInfo`, `C_PartyInfo`, `C_DelvesUI`, `C_Traits`, `C_UIWidgetManager`, `C_Scenario`, `C_WeeklyRewards`, `C_Map`, `C_Item`, `C_GossipInfo`, `C_Reputation`, `C_UnitAuras`; updated `docs/v2/COMPONENTS.md`, `docs/v2/UI_STANDARD.md`, `docs/v2/ARCHITECTURE.md` and added `WOW-102` in `docs/v2/WOW_API_NOTES.md`.
- **Tests/verification**: added `tests/v2/run.lua` regression `delve list and helper cover companions resources reminders waypoints and speed run` covering feature/view registration, option defaults, POI scan/dedupe/icon/filter, current delve tier/lives/deaths, companion level/XP/setup, resources/bounty/vault, entering reminders/HUD badges, waypoint, leave (and combat block), vault open, Speed Run default-off and target tier selection, companion HUD toggle, and leaving delve HUD/page behavior; `python scripts\check_v2.py` passed (96 Lua files, 11 addon folders); `lua tests\v2\run.lua` passed 101/101.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261222-174924.zip`; installed `WarbandMate_Dungeon` 2.0.0 `Delves.lua`/`DelvesView.lua` hashes match source). WoW was running; `/reload` in game to load the Delves tab and helper HUD, then re-check runtime log.

### Macro page tabs, macro icons and common macro import

- **Reported request**: 通用宏和常用宏应该分为两个页签，且要显示宏的图标。常用宏可以导入。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 10 -Full` (SavedVariables snapshot 2026-12-22 16:24:49) showed only `perf:memory`/`perf:frame` diagnostics; no current-version blocked/forbidden/error entries.
- **Two page tabs (`WarbandMate_Macros/Manifest.lua`, `Views.lua`)**: split the former unified `macros.workspace` page into `macros.general` (`通用宏 / General Macros`) and `macros.common` (`常用宏 / Common Macros`) views, each with its own left list + right editor. General tab keeps the live account-wide slot list from slots 1–120, Refresh button, Save/New/Delete/Copy actions; Common tab owns class filter, only-mine checkbox, Import/Copy actions and no general-macro Delete button.
- **Macro icons**: every general row shows the `GetMacroInfo` icon FileID (22 px `UI:CreateIcon`), every common row resolves its icon (24 px) through new `Macros:GetEntryIcon(entry)` in `Catalog.lua`: explicit `entry.icon`, `#showtooltip`/`/cast`/`/use`/`/cancelaura` spell name → `SPELL_IDS` → `C_Spell.GetSpellTexture`/`GetSpellTexture`/`UI.Data.Spell`, with verified `Interface\Icons\...` category/entry fallbacks; added `SPELL_IDS` entries for Arcane Surge, Dragonrage and Incarnation: Tree of Life; `Macros:Create` now uses the resolved icon as well.
- **Common macro import**: `导入 / Import` primary button disabled until a common template is selected; creates an account-wide general macro with the editor's current name/body and resolved icon via `CreateMacro(name, icon, body, false)`, confirms before overwriting an existing macro via `EditMacro`, prints localized `已导入常用宏：%s / Imported common macro: %s`, and the General tab refreshes with the imported macro when shown. Existing long-body preview, notes, and Copy behavior preserved.
- **Localization/docs**: added `WM_MAC_BTN_IMPORT` / `WM_MAC_IMPORTED`, updated macro description and TOC notes, mapped `CatalogView.lua` facade to the Common tab, updated `docs/v2/COMPONENTS.md` Macros section, refreshed `WOW-091` and added `WOW-101` in `docs/v2/WOW_API_NOTES.md`.
- **Tests/verification**: replaced the macro regression test with `macro tabs split general and common macros with icons and import` covering both tab callbacks, general/common icon resolution and placement, editor actions, common filter/notes/long body, import creation, localized confirmation, General tab refresh after import, and duplicate-import overwrite confirmation; `python scripts\check_v2.py` passed (94 Lua files, 11 addon folders); `lua tests\v2\run.lua` passed 100/100.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261222-173254.zip`; installed `WarbandMate_Macros` 2.0.0 files match source). WoW was running; `/reload` in game to load the new tabs and flush SavedVariables, then re-check runtime log.

### MiniMeter-style FPS, latency and durability readout above the bottom-right toolbar

- **Reported request**: 参考 MiniMeter，在右下角工具栏上面显示帧率（FPS）、延迟（Ping）等信息。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-22 16:24:49) showed only `perf:memory`/`perf:frame` diagnostics; no current-version blocked/forbidden/error entries.
- **New `statspanel.performance` feature (`Modules/StatsPanel.lua`)**: default-enabled compact outlined readout rendered through host `UI:CreateLabel` + `UI:StyleOutlinedText` (no raw `CreateFontString`), anchored above the bottom-right toolbar: resolves first visible `MicroMenu` → `MicroMenuContainer` → `BagsBar` → `MainMenuBar` (`TOPRIGHT`, offset `-4, 7`) and falls back to `UIParent` bottom-right `-14, 66`; re-resolves every refresh so Edit Mode/addon visibility changes are followed.
- **Metrics and thresholds**: `GetFramerate()` floating FPS rounded down (`≤30` bad / `≤60` warn / else good); `GetNetStats()` world latency from the 4th return value (falls back to home latency when world latency is 0, `≤50` good / `≤200` warn / else bad); overall durability from `GetInventoryItemDurability(slot)` slots 1–19 skipping shirt slot 4, summing only `maximum > 0` as `Σcurrent/Σmaximum` (`≤0.4` bad / `≤0.7` warn / else good). Colors use host `UI.Style` semantic tokens (`good`/`warn`/`bad`/`muted`).
- **Options and lifecycle**: new settings group `性能信息 / Performance` with `showFps`, `showPing`, `showDurability` (defaults true) and `updateInterval` slider 0.5–5 s (default 1 s); option changes apply immediately and rebuild the ticker; refreshes on `PLAYER_ENTERING_WORLD`, `PLAYER_REGEN_ENABLED`, `UPDATE_INVENTORY_DURABILITY`, `PLAYER_EQUIPMENT_CHANGED`; hides text and label when all metrics are unavailable/secret; deactivate hides the label and cancels the ticker; all reads are `pcall`/type/secret-number guarded.
- **Tests/docs**: added `tests/v2/run.lua` regression `stats panel performance readout shows fps ping durability and anchors above toolbar` (defaults, text and threshold colors, option toggles/hide-all, interval ticker rebuild, MicroMenu anchor and UIParent fallback, disable cleanup, secret-value skip with no recorded errors); documented `WOW-100` in `docs/v2/WOW_API_NOTES.md`.
- **Verification**: `python scripts\check_v2.py` passed (94 Lua files, 11 addon folders); `lua tests\v2\run.lua` passed 100/100.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261222-172031.zip`; installed `WarbandMate/Modules/StatsPanel.lua` hash matches source). WoW was running; `/reload` in game to flush SavedVariables, then re-check runtime log.

### Special Collections: dragonriding manuscripts, soulshapes, dirigible, Pepe hats, druid forms and warlock demon skins

- **Reported request**: 参考 Manuscripts Journal 扩展收藏：查看游戏中当前存在的所有驭龙术手稿，轻松分辨是否已收集，查找获取地点，按已收集/未收集/不可获得/来源筛选；并加入灵魂形态、发掘者飞艇、佩佩帽子、德鲁伊变形皮肤、术士恶魔皮肤等其他收藏。用户已确认已获得参考插件授权，可使用其数据。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 4 -Full` (SavedVariables snapshot 2026-12-22 16:24:49) showed only `perf:memory`/`perf:frame` diagnostics; no current-version blocked/forbidden/error entries.
- **Compact factual dataset (`Core/CollectionExtrasData.lua`)**: stores only IDs/source metadata/names for 616 entries extracted from the local ManuscriptsJournal data (with authorization): 365 dragonriding manuscripts across 7 drakes, 73 soulshapes, 40 Delver's Dirigible schematics, 18 Pepe hats, 85 druid form skins and 35 warlock demon grimoires. Localized item/spell/zone/faction/quest/encounter names and icons are resolved at runtime through client APIs (`C_Item`, `C_Spell`, `C_Map`, `C_Reputation`, `C_ArtifactUI`, `C_QuestLog`, `EJ_GetEncounterInfo`) with stored fallbacks. Attribution added to `NOTICE.md`.
- **`Core/CollectionExtras.lua` service**: `GetGroups`, `GetGroupDefinition`, `GetCategoryOptions`, `GetSourceOptions`, `Query`, `GetEntryTooltip`, `ClearCache`, `EnsureHooks`, `CaptureCustomizations`. Handles collected state from `C_QuestLog.IsQuestFlaggedCompleted` / `IsQuestFlaggedCompletedOnAccount`, `C_ArtifactUI.GetAppearanceInfoByID` 5th-return unlock and name/swatch, captured `C_BarberShop.GetAvailableCustomizations` choice IDs, `IsPlayerSpell`, and explicit default `collected` entries (squirrel/vulpine soulshapes). Marks `unobtainable` entries (explicit flag or missing source on source-filtered lists) and supports bilingual English/Chinese search over names, sources, zones and tooltip fields.
- **New `collection.special` view (`特殊收藏 / Special Collections`)**: six group tabs, search box, subcategory dropdown (drakes / druid forms / warlock demons where applicable), status filter (`全部状态 / 已收集 / 未收集 / 不可获得`), source filter (dynamic per group), clear-filters `×`, summary line (`已收集 x / y · 未收集 · 不可获得 · 显示`) + progress bar, and a virtualized 48 px row list with 30 px icons, dimmed uncollected rows and structured hover tooltips listing source, location/zone, vendor/NPC, rare/boss/chest, quest/achievement, faction/renown/covenant and unobtainable reason.
- **Tests/docs**: added `tests/v2/run.lua` regression `collection special collections cover manuscripts and extra categories` covering all six entry counts, manuscript filters (rare/unobtainable/subcategory/localized search/vendor tooltip), soulshape default states and source options, artifact unlock/name, view tab switching, virtual list and clear filters; documented `WOW-099`, `ARCHITECTURE.md`, `UI_STANDARD.md`, `TERMS`-consistent terminology and `CONTRACT.md`; added `CollectionExtrasData.lua`/`CollectionExtras.lua` to the host TOC. `python scripts\check_v2.py` passes (94 Lua files); `lua tests\v2\run.lua` passes **99/99**.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261222-171102.zip`, installed `WarbandMate` 2.0.0 with `Core/CollectionExtras.lua`, `Core/CollectionExtrasData.lua`, updated `Core/Collection.lua` reference integration via `Modules/Collection.lua` view `collection.special`, host TOC and `NOTICE.md`). In game `/reload`; open 收藏图鉴 › 特殊收藏 and verify all six groups, collected/uncollected/unobtainable/source filters, search, progress bar, row tooltips with source/location/vendor details, and re-check the runtime log.

### Can I Mog It? inspired collection item reminders, tooltips and recycled-overlay fixes

- **Reported request**: 参考 Can I Mog It? 优化物品提醒，包括但不限于扩展功能、优化当前问题（例如背包、商人等物品图标移动/翻页后附加层未更新）。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 8 -Full` (SavedVariables snapshot 2026-12-22 16:24:49) showed only `perf:memory`/`perf:frame` diagnostics; no current-version blocked/forbidden/error entries.
- **New `UI/CollectionStatus.lua`**: read-only resolver for transmog appearances (learned from this item / another item, unusable armor type, unknown, not transmoggable), mounts, pets, toys, decor, ensembles (partial progress), bind type (soulbound / bind on equip / warbound / consumable) and catalyze readiness. Guards every client API with `pcall`/secret checks; caches per item id and invalidates on collection/item events; handles `GetAllAppearanceSources` / `GetAllSetAppearancesByID` single-table and sparse returns, `PlayerCanCollectSource` second return, warbound detection through GlobalStrings/locale fallback instead of hard-coded English, and `C_Container` `isBound`.
- **New overlay feature `collection.itemOverlay`**: shared with the item level overlay engine so native bag, bank, warbound bank, guild bank, merchant, auction, mail/vault/flyout buttons and host `CreateItemButton` icons get a compact reminder badge (default `topLeft`, 14 px / 10–12 px compact). Glyph shape encodes state (check, double check, lock, question, slash, half-disc) and color encodes bind type (soulbound blue, BoE gold, warbound pink, consumable green), so state never relies on color alone. Options: position (`topLeft`/`topRight`/`bottomLeft`), `hideKnown`, and category toggles (`showBags`, `showBank`, `showMerchant`, `showAuction`, `showOther`, `showFlyout`). Added six host-owned TGA glyphs under `media/collection_*.tga`.
- **Tooltip feature `tooltip.collections` upgraded**: name/description now cover collection & appearance status; new options `transmog`, `bindType`, `catalyze` (defaults true). Appends 12 px icon + colored status line, colored bind line and `可催化` line; catalyze comes from guarded `SetBagItem`/`SetInventoryItem` post-hooks with `ItemLocation`; collection cache invalidates on collection events even when the collection module is not enabled.
- **Overlay freshness fixes**: removed stale cached item-id fallback when a button exposes live item accessors; clears cached id/quality on empty textures and `SetItemButton*` updates; hooks additional `SetItemButton*VertexColor` variants, merchant paging/tabs/wheel and force-refreshes bag/bank/merchant/auction/mail/guild-bank categories on matching events for both `collection.itemOverlay` and `gearlv.itemOverlay`. Item level and collection overlays now toggle independently and share button tracking.
- **Tests/docs/stub**: added `tests/v2/run.lua` regressions `collection item reminders cover appearance bind overlay move and tooltip state` and `item level badges refresh when bag and merchant buttons recycle`; extended `tests/v2/stub.lua` with transmog player-state/appearance info methods, ensemble/decor fixtures, `ItemLocation` and tooltip bag/inventory methods; updated `docs/v2/WOW_API_NOTES.md` (`WOW-097`, `WOW-098`), `UI_STANDARD.md` and `COMPONENTS.md`. Added `UI/CollectionStatus.lua` to the host TOC. `python scripts\check_v2.py` passes (92 Lua files); `lua tests\v2\run.lua` passes **98/98**.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261222-165719.zip`, installed `WarbandMate` 2.0.0 with `UI/CollectionStatus.lua`, `collection_*.tga` glyphs, updated host TOC/`UI/ItemLevel.lua`/`Modules/Collection.lua`/`Modules/Tooltip.lua`/`Modules/InterfaceConfig.lua`). In game `/reload`; enable 收藏图鉴 › 设置 › 物品图标显示收藏提醒 (and 提示信息 › 收藏与幻化状态 if desired), then verify bag/bank/merchant/auction/mail/flyout badges distinguish appearance state by glyph and bind by color, bag/merchant pages update after moving/paging items, tooltips show `幻化已学会/未学会` + bind color + collection lines + `可催化`, and re-check the runtime log.

### Unified boss avatar component with killed-state effects across list and map

- **Reported request**: 副本 Boss 的头像样式统一设计，击杀状态显示不同效果，不管是列表还是地图中的；请深度评估设计。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 5 -Full` (SavedVariables snapshot 2026-12-22 16:07:45) showed only `perf:memory` diagnostics; no current-version blocked/forbidden/error entries.
- **Design evaluation**: chose one shared circular portrait language instead of separate list/map treatments — catalog list avatars (34 px outer), route map pins (32 px), detail boss rows (26 px) and the target panel boss avatar (34 px) now all use the same layer stack and state model. The previous route map pins actually rendered a placeholder skull icon, so hidden icon differences would have made kill states inconsistent across views; the new component renders the real boss portrait on map pins too and removes the old square inset pin panel.
- **`BossAvatar.lua`**: new host-style component created through `UI:CreatePanel` (no raw frames), stacking circular rim (outer size) → dark circular plate (`size-2`) → circular-cropped portrait (`size-4`, 0.08–0.92 crop, `TempPortraitAlphaMask`) → diagonal kill slash. Alive state keeps the `surfaceInset` plate, `border` rim and full-colour portrait; killed state uses `surfaceDangerPressed` plate, muted `bad` rim (55% alpha), desaturated portrait at 42% alpha (64% when hovered/selected) and a 2 px `bad` slash (100% active / 92% idle). Hover uses `borderStrong`, selection uses `borderFocus`, selected map pins keep 1.12 scale; state is conveyed by grayscale/alpha + slash + rim/plate, not colour alone. API: `SetIcon/GetIconSpec`, `SetKilled`, `SetSelected`, `SetHovered`, `SetState`, `IsKilled/IsSelected`.
- **Kill-state data alignment**: `Dungeon:GetCatalogBossKillSummary(module, instance, savedLockouts)` resolves catalog row avatars using selected-difficulty lockout/manual marks first, then the highest locked difficulty with recorded kills (priority mythic > heroic > normal > LFR); detail boss rows, target panel and route map pins reuse the existing selected-difficulty live + manual `killSummary`. Hovering a boss avatar now prefixes a localized status line (`状态：已击杀/未击杀`) to the journal introduction or boss list tooltip. `Catalog.lua` no longer loses boss kills when the selected difficulty has no lockout but another difficulty is locked.
- **Tests/docs**: updated catalog/detail assertions for shared avatar sizes, circular masks, alive/killed/hover/selected states, map pins rendering the boss portrait (969101) instead of the skull placeholder, manual/lockout kill marks propagating to target/list/map, and status tooltip text. Updated `docs/v2/UI_STANDARD.md` and `docs/v2/COMPONENTS.md`; added `BossAvatar.lua` to the Dungeon TOC. `python scripts\check_v2.py` passes (91 Lua files); `lua tests\v2\run.lua` passes **96/96**.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261222-162702.zip`, installed `WarbandMate_Dungeon` 2.0.0 with new `BossAvatar.lua` and updated TOC/Views/Catalog/Localization). In game `/reload`; verify 探索 › 地下城与团队副本 catalog/detail/map show the same circular boss avatars, map pins use real boss portraits, locked/heroic kills or manual marks show the muted killed state (desaturated portrait + dark red plate/rim + slash) in list and map, hover tooltips include `状态：已击杀/未击杀`, and selected/hover states highlight without changing kill state; then re-check the runtime log.

### SavedInstances-style account progress tracker in Dungeon Progress & Stats

- **Reported request**: 副本进度参考 SavedInstances 优化：鼠标提示显示所有角色当前锁定和数据并可选择显示已过期锁定；每个锁定次级提示显示可用首领/状态/剩余时间并可链接到聊天；追踪荣誉/征服及周上限、印记/资源/金钱与可配置常用货币、每周世界首领战利品、随机团队副本已拾取首领、节日首领、每日/周常任务（悬停列出已完成任务）、塔纳安油井首领、要塞入侵奖励、暗月马戏团月度任务、永恒岛/雷神岛每周特殊掉落、专业技能冷却、跨服跨阵营角色、收藏副本常驻显示、每账号每小时 10 次副本限制，以及默认隐藏的额外拾取机会。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 5 -Full` (SavedVariables snapshot 2026-12-22 15:49:46) showed only `perf:memory`/`perf:frame` diagnostics; no current-version blocked/forbidden/error entries.
- **Snapshot tracker (`TrackerData.lua`, `Tracker.lua`)**: stores read-only per-character snapshots in `WarbandMate_DungeonDB.data.tracker.characters[characterKey]` across realms/factions and updates the current character on login/zone/currency/quest/instance/encounter/bonus-roll events and when the progress view refreshes. Lockouts are derived from `GetSavedInstanceInfo` only when `locked == true`, keyed by base instance/difficulty + lockout ID to avoid LFR wing collisions, retain previously active lockouts as expired records for the optional `Show expired` toggle, and are never allowed to drive reset/difficulty APIs. `Catalog.lua` now also reads `GetSavedInstanceChatLink` for each saved lockout.
- **Tooltips and linking**: the progress header summary label owns a structured tooltip listing every character's current/expired lockouts and money/honor/conquest weekly data; each lockout row hover shows character, lock status, remaining/expired time, killed/available boss list, progress and chat link; `ChatEdit_InsertLink` inserts the lockout link into chat (copy fallback), and favorite `☆/★` rows always remain visible as a `关注 · 可击杀` shopping reminder when no active lockout exists.
- **Currencies/resources**: money plus a preset currency/item list (Honor, Conquest, Valorstones, Undercoin, Resonance Crystals, Coffer Keys, Kej, Timewarped Badge, Marks of Honor, Darkmoon Prize Ticket, optional legacy resources/seals) with weekly earned/cap; `Configure currencies` popup toggles visible entries and persists in tracker data.
- **Weekly trackers**: current-expansion world bosses, holiday LFG bosses (`GetNumRandomDungeons`/`GetLFGRandomDungeonInfo`/`GetLFGDungeonInfo` isHoliday/`GetLFGDungeonRewards`), LFR looted bosses from saved lockouts, daily/weekly quest lists with completed-quest hover detail and reset expiry guards, Tanaan oil bosses, garrison invasion rewards, Darkmoon monthly quests (quest turn-in event/currency detection), Timeless Isle and Isle of Thunder special loot, curated profession cooldowns via `C_TradeSkillUI.GetRecipeCooldown`, rolling 1-hour account instance limit (excluding delves/LFG/garrison/housing) and recent bonus rolls (`BONUS_ROLL_RESULT`, hidden by default). Favorite instances and all 4 tab views work on the existing host UI components; the original current-instance boss/achievement/reputation view is preserved under `当前副本`.
- **Settings/localization/docs**: added controls `dungeon.tracker.showExpired` / `dungeon.tracker.showBonusRolls` (both default false), full en/zh tracker strings, and documented `WOW-096`, `ARCHITECTURE.md` data-scope update, `UI_STANDARD.md` and `COMPONENTS.md` progress-tracker conventions. `python scripts\check_v2.py` passes (90 Lua files); `lua tests\v2\run.lua` passes **96/96** including new account-tracker regression test.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261222-161625.zip`, installed `WarbandMate_Dungeon` 2.0.0 with `TrackerData.lua`/`Tracker.lua`, updated `Tracker.lua`/`ProgressView.lua` and TOC). In game `/reload`; open 探索 › 地下城与团队副本 › 进度与统计 and verify: account summary tooltip across characters, lockout rows with boss/link tooltips and expired toggle, currencies/configuration popup, weekly trackers (world boss, holiday, LFR, daily/weekly, Tanaan, garrison, Darkmoon, Timeless/Thunder, cooldowns, hourly limit, optional bonus rolls), favorite shopping row, and current-instance tab; then re-check the runtime log.

### Expansion rail header/art polish + per-portrait boss background

- **Reported requests**: 资料片名称放上面、补丁代号放右上角作为次要信息；资料片卡片适当缩窄；滚动条与卡片不能叠加、要和其它滚动条一致留边距；背景图片不透明度降低、标题左上角对齐，背景效果参考给定横幅（暗底 + 右侧隐约画面）；Boss 深色背景改为每个圆角头像各自拥有，而不是给整个 Boss 列表加一块深色底。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-22 15:12:59) showed only `perf:memory`/`perf:list` diagnostics; no current-version blocked/forbidden/error entries (2026-12-20 auto-shout `[blocked]` is historical and already fixed).
- **Expansion rail cards (Dungeon + Collection)**: `UI:CreateArtworkCard` reworked to 196×54 (narrowed from 212×54): right-anchored 112×54 expansion banner remains flush/cover-cropped/rounded-clipped but now fades in from the left through the new mirrored `media/ui_fade_left.tga` mask, with lowered artwork opacity (0.58 normal / 0.64 hover / 0.72 selected / 0.319 dim). Foreground now places the localized expansion name top-left as primary `titleLabel` and the ordinal/patch code top-right as secondary muted `metaLabel` (right-aligned, small font); header positions stay stable when artwork is missing. `UI.Style.artwork.fadeLeft` token added.
- **Scrollbar gutter**: both Dungeon and Collection expansion rails now use `rowWidth = 196`, `rightInset = 24` (standard gutter), placing the 5 px scrollbar 15 px clear of the cards (previously `rowWidth=212`, `rightInset=8` overlapped cards by 1 px and looked inconsistent with other list scrollbars).
- **Dungeon boss portraits**: removed the shared dark inset panel (`UI:ApplySurface(row.bossBar, ...)`) behind the whole boss list; `bossBar` is now a transparent right-aligned layout container. Each 34 px circular slot owns a 32 px `surfaceInset` dark circular plate (circle-masked) behind its 30 px portrait plus a subtle outer `border` ring, so every rounded boss avatar has its own dark background; max 5 portraits / hidden overflow unchanged.
- **Tests/docs**: updated Collection and Dungeon browser/catalog tests for 196×54 cards, right-anchored 112×54 artwork + `ui_fade_left.tga`, lowered/selected opacity, title top-left / meta top-right, standard 24 px gutter with 15 px card-to-scrollbar gap, no shared boss panel, and per-slot dark circular boss background/mask. Updated `docs/v2/UI_STANDARD.md`, `docs/v2/COMPONENTS.md`, `docs/v2/WOW_API_NOTES.md` (`WOW-095`). `python scripts\check_v2.py` passes; `lua tests\v2\run.lua` passes **95/95**.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261222-154818.zip`, installed `WarbandMate` 2.0.0 incl. `media/ui_fade_left.tga`, `WarbandMate_Dungeon`, `WarbandMate_MapNotes`). In game `/reload`; verify 探索 › 地下城与团队副本 and 收藏与幻化 left expansion rails show 196 px cards with name top-left, patch code top-right, dim right-side banner art, and scrollbar separated by a gutter; verify dungeon list boss portraits each have their own dark circular background with no list-wide dark panel; then re-check the runtime log.

### Artwork-first layout standard + dungeon row refinement (flush cover art, right-aligned boss bar, color-only progressive difficulty pills)

- **Reported requests**: 非图标类图片尽量作为背景并做不透明度渐变，突出名称与维度信息（如资料片补丁代号），并沉淀为设计规则；副本列表的 Boss 列表用暗色背景 + 略亮边框、右对齐、超出隐藏；副本图作为背景不得变形、最好紧贴边框无留白，并用透明度渐变区分装饰区/文字区；难度 `可重复/可击杀/已锁定` 统一用颜色表示，状态文案改为鼠标悬停提示，渐进式而不是把所有状态文字平铺。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-22 14:54:08) showed only `perf:memory` diagnostics; no current-version blocked/forbidden/error entries (the 2026-12-20 auto-shout `[blocked]` is historical and already fixed).
- **Artwork vs icon standard**: codified in `docs/v2/UI_STANDARD.md` / `COMPONENTS.md`: entity icons stay 16–40 px glyph components; wide/scene/banner artwork is never a thumbnail or inline glyph — it must be a flush full-bleed background, cover-cropped with `SetTexCoord` to preserve aspect, edge-faded via alpha masks (high opacity decorative area, low opacity/flat behind text), with border-ring overlay above, minimal name + dimension metadata foreground and graceful text collapse when art is missing. Inline-only contexts (tooltip detail rows) switch to text `名称 · 代号`.
- **Host helpers**: added `UI:SetArtworkTexture` (aspect-preserving cover crop for textures/atlases using `C_Texture.GetAtlasInfo` file/UV metadata), `UI:ApplyTextureMask(..., {sliceMargin})` (fade/circle/9-sliced rounded masks, multi-mask intersection), `UI:ApplySurfaceBorderOverlay` (border ring above flush art), `UI:CreateArtworkCard` (rounded artwork card with full-bleed banner background, fade + rounded clip, shadowed ordinal code above title, selected/hover/dim states), plus `UI.Style.artwork` mask tokens and generated `media/ui_fade_edges.tga` / `media/ui_round_4_border.tga`.
- **Expansion rails**: Dungeon and Collection catalog rails now render `UI:CreateArtworkCard` rows (212×54) — 150×54 expansion banner as flush, cover-cropped, rounded-clipped, right-faded background; foreground highlights the ordinal/patch code (`12`, `11`, `10`…) above the localized name; selected row uses warm selected surface + focus border. Teleport section headers use 160×20 edge-faded cover-cropped banner strips with right-aligned patch code (`section.art`/`section.meta`; home/favorites none); Tooltip expansion detail lines drop the 12 px inline logo and show `名称 · 代号`.
- **Dungeon catalog row**: 680×86 card with 220×86 flush left artwork from `EJ` `buttonImage1`'s official 174×96 art region (2:1 sheet; `baseTexCoord = {0, 0.68359375, 0, 0.7421875}`) cover-cropped to preserve aspect — no deformation and no edge gap; rounded mask + right fade (`ui_fade_right.tga`) with high opacity on decorative left and low-opacity tail under the text start (x=164); border-ring overlay keeps the 1 px border visible. Text block shows shadowed name and compact 18 px difficulty pills; Boss portraits grouped in a right-aligned dark inset bar (`surfaceInset` fill, subtle brighter border, radius 4, height 52) sized to visible slots, max 5 circular 30 px portraits in 34 px ringed slots; extra bosses hidden (no `+N` chip).
- **Progressive difficulty pills**: pills now show only the difficulty name (`普通`/`英雄`/`史诗`/`随机`) with state encoded by color — repeatable = good/green, all killable/ready states share accent/gold, locked = bad/red — with pill-width compaction; hovering a pill shows a structured tooltip with official state wording and remaining lockout time (locked), while hovering the row lists all states; click on a pill/boss avatar forwards to instance detail. `Dungeon:GetBossMedia` keeps journal descriptions for boss hover intros.
- **Tests/docs**: updated `collection`, `dungeon browser`, `dungeon catalog filters`, `teleport compendium` tests for artwork cover-crop UV aspect, rounded/fade masks, flush art + border overlay, right-aligned boss bar dimensions/max-5 hiding, pill label-only state colors + per-pill tooltips; recorded `WOW-095`; updated `UI_STANDARD.md`, `COMPONENTS.md`, `WOW_API_NOTES.md`. `python scripts\check_v2.py` passes; `lua tests\v2\run.lua` passes **95/95**.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261222-152507.zip`). In game `/reload`; verify 副本列表 flush cover-cropped artwork, right-aligned dark boss bar hiding overflow, color-only difficulty pills with hover tooltips, expansion rails with banner backgrounds + ordinal codes, and Teleport section header strips; then re-check the runtime log.

### Dungeon catalog art-card rows: fading instance photo background, difficulty pills and circular boss portraits

- **Reported request**: 副本列表参考截图，把副本照片当成背景（需要不透明度渐变处理），重点显示名称、难度、Boss（Boss 用圆角头像，鼠标悬停可查看介绍）。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-22 00:24:43) showed only `perf:memory` diagnostics; no current-version blocked/forbidden/error entries (the 2026-12-20 auto-shout `[blocked]` is historical and already fixed) — nothing new to fix.
- **Artwork cards**: roomier 92 px row pitch with an 86 px rounded card (`surfacePanel`/`border`, hover swap via `SetBackdropColors`) and the `EJ_GetInstanceInfo` background photo filling the left 380×78 px and fading horizontally to transparent through the new 64×16 alpha mask `media/ui_fade_right.tga` (opaque through 16%, smooth fade to 0 by 82%); photo uses full uncropped scene (`SetIconTexture` `crop=false`). Masking goes through `CreateMaskTexture` + `AddMaskTexture` with `SetMaskTexture`/`SetMask` fallback; `UI:CreateList` gained `rowBackground = false` so the card draws its own surface without the default row tint.
- **Name, difficulty, bosses**: removed the old per-row journal icon, kind label and boss-count columns. Rows now show a large shadowed name (`pageTitle`), rounded difficulty pills (`普通·可重复` good/green, `普通·可击杀` accent/gold, `普通·已锁定` bad/red; width measured, wrapped to a second row when needed) and up to 7 circular 32 px boss portraits in 36 px warm-ringed slots masked with `Interface\CharacterFrame\TempPortraitAlphaMask` plus a `+N` overflow chip for raids with more than 8 bosses.
- **Boss hover introduction**: `Dungeon:GetBossMedia` now caches `EJ_GetCreatureInfo` `name` (`results[3]`) and `description` (`results[4]`) alongside icon/display info; each portrait Frame enables mouse, shows a structured tooltip with boss name + journal description (fallback `WM_DG_BOSS_NO_INTRO` when empty) and forwards clicks to open the instance detail. Parent card highlight tracks row/avatar hover independently.
- **Tests/docs**: stub `EJ_GetCreatureInfo` returns fixture descriptions; updated dungeon browser test assertions for the 92 px pitch / 86 px card, background photo fileID + uncropped texcoords + `ui_fade_right.tga` mask, removed metadata columns, difficulty pill colors, circular portrait masks/tooltips and Molten Core 7 avatars + `+N` overflow. Recorded `WOW-094`; updated `docs/v2/UI_STANDARD.md`, `docs/v2/COMPONENTS.md` and `docs/v2/WOW_API_NOTES.md`. `python scripts\check_v2.py` passes; `lua tests\v2\run.lua` passes **95/95**.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261222-150254.zip`). In game `/reload`; verify 探索 › 地下城与团队副本 › 副本列表 shows photo-fade cards, large names, colored difficulty pills and circular boss portraits; hover a portrait to read its introduction and click it to open the instance detail, then re-check the runtime log.

### Collection catalog redesign: expansion rail, clear collected states, concise meta and wishlist heart button

- **Reported request**: 收藏清单中已收集只靠图片边框区分不明显；最右侧图标是心愿单但图标无语义；名称下方信息太多（如 `宠物 · 未知 · 未知`）；建议左列增加资料片或类型列表，参考副本列表。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables snapshot 2026-12-22 00:24:43) showed only `perf:memory` diagnostics; no current-version blocked/forbidden/error entries (the 2026-12-20 auto-shout `[blocked]` is historical and already fixed) — nothing new to fix.
- **Left rail choice**: chose **expansions** over types to mirror the dungeon catalog (banner artwork, ordinal and name), while the existing top `类型 / All types` dropdown still covers type filtering. The 220 px left panel lists available expansions with 72×40 `Data.ExpansionArt` banner-atlas artwork, ordinal and name, no `全部资料片` row and no counts; clicking a row sets `state.expansion`, clicking the selected row again clears back to all. Removed the redundant top expansion dropdown and widened the virtual list to the remaining 680 px (704 px content column, 24 px gutter) with 46 px rows.
- **Collected states**: collected rows now use a full-bright saturated icon, normal/quality-colored name and a green `✓ 已收集` badge; uncollected rows dim and desaturate the icon (alpha 0.42), use a muted name and a muted `未收集` badge, so the state reads clearly without relying on icon borders.
- **Meta & wishlist button**: `BuildMetaText` now returns only `类型 · 来源/资料片` and drops `未知 / Unknown` and duplicate fields (worst case just the kind). The wishlist toggle is now a `♥` glyph ghost button (`bad` red when pinned, `muted` otherwise) with the same target tooltip and toggle behavior; removed the ambiguous note icon.
- **Tests/docs**: updated catalog tests for the expansion rail (no all row, banner-atlas artwork, select/deselect toggle, filtering), heart button, concise meta without unknown fields, and collected vs uncollected icon/name/badge states; updated `docs/v2/UI_STANDARD.md`, `docs/v2/COMPONENTS.md` and `docs/v2/TERMINOLOGY.md`. `python scripts\check_v2.py` passes; `lua tests\v2\run.lua` passes **95/95**.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261222-144859.zip`). In game `/reload`; verify 收藏图鉴 › 收藏清单 shows the left expansion rail with artwork and toggle selection, clearly different collected/uncollected rows, concise metadata and the ♥ wishlist button, then re-check the runtime log.

### Dungeon catalog list redesign: hide Keystone pseudo dungeon, larger icons and colored difficulty states

- **Reported request (screenshot)**: 隐藏或修复「史诗钥石地下城」；副本图片放大；Boss 数量单独列；难度列表重新设计颜色并把无限刷、CD中、可刷等状态按官方说法定义；最后面的「可刷」列是否不再需要。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables login snapshot 2026-12-22 00:24:43) showed only `perf:memory` diagnostics; no current-version blocked/forbidden/error entries (the 2026-12-20 auto-shout `[blocked]` entry remains historical).
- **Hide Keystone pseudo dungeon**: Encounter Journal JournalInstance `1319` (`史诗钥石地下城 / Keystone Dungeons`, two affix/keystone entries) is now filtered via `HIDDEN_JOURNAL_INSTANCES` in both EJ scanning and imported-data merging. Catalog fixture test injects journalID 1319 and asserts it is absent.
- **Instance rows**: raised row height 46→54 px and instance icon 28→40 px; bold name at top; second line has separate columns: kind (`地下城/团队副本`), boss count (`N 个 Boss`) and colored difficulty statuses. Removed the redundant trailing overall 可刷/CD column.
- **Difficulty states & colors**: each difficulty now shows `难度·状态` using official-style state names: `可重复` (Repeatable, green/good), `可击杀` (Ready, gold/accent), `已锁定` (Locked, red/bad); tooltip still shows remaining lockout time. Toolbar CD wording updated to `CD：可击杀` / `CD：可重复` and open CD text color changed to accent. Updated related zh status strings (`可刷`→`可击杀`, `可重复刷`→`可重复`).
- **Tests/docs**: added pseudo-instance hiding test, row height/icon/boss-column/no-cdLabel assertions, difficulty state text + distinct-color assertions, and updated toolbar CD wording assertions; recorded `WOW-093`; updated `UI_STANDARD.md`. `python scripts\check_v2.py` passes; `lua tests\v2\run.lua` passes **95/95**.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261222-144045.zip`). In game `/reload`; verify 地下城与团队副本 › 副本列表 hides 史诗钥石地下城, shows larger instance icons, separate Boss-count column, colored difficulty states, and no trailing 可刷 column; then re-check the runtime log.

### Dungeon route detail page cleanup

- **Reported request (screenshot)**: 地下城与团队副本 › 副本详情 界面很乱，需要重构。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables login snapshot 2026-12-22 00:24:43) showed only `perf:memory` diagnostics; no current-version blocked/forbidden/error entries (the 2026-12-20 auto-shout `[blocked]` entry remains historical).
- **Duplicate bottom boss list removed**: deleted the clipped `Boss 列表` fallback panel/list below the target action panel (the right-side `Boss 击杀 / 掉落` list already provides the same boss rows/icons/selection); removed its duplicate boss-row binding and refresh data. Historical no-route instances now use the right-side list without overflowing the page.
- **Compact status strips**: replaced the tall 54 px kill/drop cards with 44 px static card panels (no clickable hover state): title left, value right-aligned, thin 4 px full-width progress bar along the bottom.
- **Spacing/layout**: kill/drop cards start at `-(toolbarOffset + 30)`; map and right panel start at `-(toolbarOffset + 82)`; target/action bar sits 10 px below the 242 px map panel at `-(toolbarOffset + 334)` (252 px offset, fits within the 466 px viewport with 20 px bottom margin). Removed the outer map-panel border (transparent wrapper around the inset map) to eliminate double borders.
- **Tests/docs**: updated the historical no-route test to assert no duplicate fallback panel/list, right-side boss rows/icons/count, compact 44 px status cards, 252 px map→target offset, and retained header/target assertions; updated `UI_STANDARD.md`; `python scripts\check_v2.py` passes; `lua tests\v2\run.lua` passes **95/95**.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261222-143520.zip`). In game `/reload`; verify 地下城与团队副本 › 副本详情 has compact kill/drop strips, no duplicate bottom boss list/clipping, borderless map area, and the target/action bar aligned under the map; then re-check the runtime log.

### Dungeon expansion rail: remove all-expansions row, hide counts and fix banner artwork

- **Reported request (screenshot)**: 不显示全部资料片；资料片图片不显示（左侧显示绿色缺图块）；文字可放到图片上面或标题下边；副本数量不用在左侧显示（右侧已有统计）。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables 2026-12-22 00:24:43) showed only `perf:memory` diagnostics; no current-version blocked/forbidden/error entries (the 2026-12-20 auto-shout `[blocked]` entry remains historical).
- **Artwork fix**: `Data.ExpansionArt` now prefers the validated `banner` texture atlas from `GetExpansionDisplayInfo`, then the `logo` fileID, and no longer returns raw `highResBackgroundID` fileIDs (which render as bright green missing-texture blocks in the live client). `ExpansionIcon` likewise uses logo → banner without background fileID fallback; `ExpansionArtSpec` still resolves numeric tier/key (`tier-1`) before localized names.
- **Left rail**: removed the `全部资料片` entry entirely; clicking the already-selected expansion deselects it (`expansionFilter = "all"`) and clears all left-row selection, clicking a row again selects it. Removed the instance-count row from left cards (right side count remains). Each 72×40 artwork row now places the ordinal on top and the expansion name below it (title/ordinal line → name underneath, width 120 px, full names readable).
- **Tests/docs**: updated catalog tests for no-all-row, toggle selection on/off, no `countLabel` on left rows, icon shown, and banner-atlas artwork; added `ExpansionArt` atlas assertion; recorded `WOW-092`; updated `UI_STANDARD.md`, `COMPONENTS.md`. `python scripts\check_v2.py` passes; `lua tests\v2\run.lua` passes **95/95**.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261222-143130.zip`). In game `/reload`; verify 探索 › 地下城与团队副本 left rail has no 全部资料片 row (select/deselect toggles all), no per-expansion counts, and each expansion shows banner artwork with ordinal + name stacked; then re-check the runtime log.

### Vendor restock action buttons overlap fix

- **Reported issue**: screenshot of 物品 › 商人补货 showed the `立即补货` button overlapped/clipped by the summary panel.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables login snapshot 2026-12-22 00:24:43) showed only `perf:memory` diagnostics; no current-version blocked/forbidden/error entries (the 2026-12-20 auto-shout `[blocked]` entry remains historical).
- **Layout fix**: narrowed the restock summary panel from 468 px to 392 px (label from 444 px to 368 px) and vertically centered the action buttons (`y = -11`) in the 44 px summary row. The four right-aligned buttons (添加鼠标物品 132 + 清空清单 96 + 导出到拍卖行 140 + 立即补货 128 + three 8 px gaps = 520 px) now start at x=404, leaving a 12 px gap after the summary panel (x=392) instead of overlapping it by 64 px.
- **Tests**: added layout assertions for the summary panel width, computed buy-button left edge vs summary right edge, buy-button anchor, and action button right inset/vertical centering. `python scripts\check_v2.py` passes; `lua tests\v2\run.lua` passes **95/95**.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261222-142538.zip`). In game `/reload`; verify 物品 › 商人补货 shows the full `立即补货` button beside the summary panel without overlap; then re-check the runtime log.

## Unreleased - 2026-12-21

### Macro workspace: read general macros, common macros list and shared right-side editor

- **Reported request**: 宏列表不能读取当前通用宏吗？宏目录改为常用宏；编辑器直接在通用宏右侧和常用宏右侧的编辑区域进行渲染。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables 2026-12-22 00:16:16) showed only `perf:list`/`perf:memory`/`perf:frame` diagnostics; no current-version blocked/forbidden/error entries (the 2026-12-20 auto-shout `[blocked]` entry remains historical).
- **General macro reading**: the old macro list called `GetMacros` / `C_Macro.GetMacros`, which do not exist in 12.x, so it never showed current game macros. New `Views.CreateWorkspace` enumerates the real general macro slots 1–120 via `GetMacroInfo(slot)` (returns name/icon/body), excludes character-only slots 121–150, and displays current general macros with two-line name + body previews.
- **Unified workspace**: replaced the three separate `宏列表 / 宏目录 / 编辑器` views with one `macros.workspace` view. Left column stacks **通用宏** (count heading, refresh button, live macro list) above **常用宏** (renamed from 宏目录; keeps class filter + 仅当前可用 checkbox and two-line category/description rows). Right column is one shared **编辑宏** panel (name input, 428×196 body text area, source/description/notes lines, Save/New/Delete/Copy buttons) rendered beside both lists.
- **Editor behavior**: selecting a 通用宏 loads name/body into the editor and Save calls `EditMacro(slot, name, icon, body)`; selecting a 常用宏 loads its template name/body/description/notes and Save creates a general macro via `CreateMacro(name, icon, body, false)` (with `GetMacroIndexByName` duplicate check + overwrite confirmation); New clears to a new general macro; Delete only works for selected general macros via `DeleteMacro(slot)` with confirmation; Copy copies the editor body. Added combat/length/name validation and localized messages.
- **Compatibility/docs**: `CatalogView.lua` is now a thin facade delegating to the workspace view; `Manifest.lua` exposes a single view; updated Localization (en/zh), TOC notes, `docs/v2/COMPONENTS.md`; recorded `WOW-091` for macro API slot/count semantics.
- **Tests**: stub now emulates `GetMacroInfo` / `GetNumMacros` / `GetMacroIndexByName` / `CreateMacro` / `EditMacro` / `DeleteMacro`; new workspace test covers reading general slots 1/3 while excluding character slot 121, loading/editing/saving via `EditMacro`, creating via `CreateMacro`, confirmed deletion via `DeleteMacro`, copying, common macro filters/rows, loading a template into the editor, and saving a template as a general macro. `python scripts\check_v2.py` passes; `lua tests\v2\run.lua` passes **95/95**.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261222-002416.zip`). In game `/reload`; verify 通用宏 lists current account-wide macros, 常用宏 keeps filters/templates, clicking either list loads the right-side editor, and saving/creating/deleting updates the actual general macros; then re-check the runtime log.

### Profession hub: single-column nav rail without character counts

- **Reported request**: 专业总览左侧列表直接显示 1 列，角色数量不要显示在左侧专业导航条中。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables 2026-12-22 00:00:04, 14 min old) showed only `perf:list`/`perf:memory`/`perf:frame` diagnostics; no current-version blocked/forbidden/error entries (the 2026-12-20 auto-shout `[blocked]` entry remains historical).
- **Profession rail**: changed the left profession selector from two columns (104×50 px cards) to a single column of 11 compact cards (216×34 px, 4 px gaps, 20 px icons) with no character-count meta line; selecting a card still highlights it and refreshes the skills/recipes/records workspace. The selected profession header keeps its `N 个角色 · N 条配方 · N 条记录` summary.
- **Guide card**: `UI:CreateGuideCard` now hides the meta line and vertically centers the title when neither `meta` nor `subtitle` is passed, keeping existing meta-enabled cards unchanged.
- **Tests/docs**: added profession rail assertions (single column x alignment, 38 px row pitch, 216×34 card size, no visible meta/character counts on any nav card); `python scripts\check_v2.py` passes; `lua tests\v2\run.lua` passes **95/95**; updated `docs/v2/COMPONENTS.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261222-001639.zip`). In game `/reload`; verify the single-column profession nav rail has no character counts and each profession still opens its skills/recipes/records list; then re-check the runtime log.

### Expansion rail fixes, waypoint navigation removal, leveling progress tiles and race table restored

- **Reported requests**: 资料片前面的图片不显示 / 全部资料片不用显示图片 / 点击已选资料片取消选择回到全部; 当前导航作用不大可移除; 继续之前的重构; 种族分布恢复之前的 table 形式。
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables 2026-12-22 00:00:04) showed only `perf:list`/`perf:memory`/`perf:frame` diagnostics; no current-version blocked/forbidden/error entries (the 2026-12-20 auto-shout `[blocked]` entry remains historical).
- **种族分布 restored**: `CharacterData` `matrix` view keeps the module/view title `种族分布 / Race Distribution` but restores the previous race × class heatmap table (floating class-icon header row, race icon + label rows, class-color cells with counts/`·`/blank states, click-to-filter roster cells); removed the race card grid introduced in the previous pass. `overview` remains class-distribution-only.
- **Dungeon expansion rail**: `ExpansionArtSpec` now resolves numeric tier/key first (`tier - 1` → expansion level) before localized names, then tries `Data.ExpansionArt` and falls back to `Data.ExpansionIcon`; `Data.ExpansionDisplay` no longer caches failed lookups and retries with `Enum.ReleaseType.Original` (prevents permanent missing expansion art/logo after an early/transient failure). The `全部资料片` row no longer has an icon and its labels use the full row width; clicking the already-selected expansion now deselects it back to `全部资料片`.
- **Collection expansion filter**: clicking the already-selected expansion in the dropdown now toggles back to `全部资料片` and clears the selected icon; `全部资料片` keeps no icon.
- **Waypoint**: removed the `当前导航 / Current Navigation` view (`waypoint.nav`, `Views.CreateNav`, `Views.RefreshNav`); the module now exposes only the 路径点 list view. `/wm way clear` and tracking behavior remain.
- **Continue refactor**: modernized Leveling › 当前进度 (`leveling.plan`) — removed the redundant inner `CreateHeading`, replaced the plain label column with a 2×4 grid of compact 219×56 px stat tiles and kept the 456×254 px summary card with progress bar; all `panel.values` keys and the XP bar API remain. No view still uses the legacy inner `CreateHeading`.
- **Tests/docs**: restored table assertions plus watermark mask/alignment; added Dungeon all-row no-icon/toggle and Collection dropdown toggle assertions; added Leveling plan tile and Waypoint single-view tests; added transient `GetExpansionDisplayInfo` retry test; recorded `WOW-090`; updated CONTRACT/TERMINOLOGY/COMPONENTS/UI_STANDARD/WOW_API_NOTES/README. `python scripts\check_v2.py` passes; `lua tests\v2\run.lua` passes **95/95**.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261222-001405.zip`). In game `/reload`; verify 种族分布 table is restored, Dungeon expansion art shows with no image on 全部资料片 and clicking a selected expansion returns to all, Collection expansion dropdown toggles back to all, Waypoint has no 当前导航 tab, and 升级 › 当前进度 uses the new stat tiles; then re-check the runtime log.

### Roster pages: 职业分布 / 种族分布 split and corner-fade watermarks

- **Reported request**: the earlier interpretation was wrong — 总览 should be 职业分布 only (remove redundant race distribution tabs/cards), and 组合探索 should become 种族分布.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables 2026-12-21 23:54:33) showed only `perf:list`/`perf:memory`/`perf:frame` diagnostics; no current-version blocked/forbidden/error entries (the 2026-12-20 auto-shout `[blocked]` entry remains historical).
- **职业分布 (`overview`)**: module/view renamed to `职业分布 / Class Distribution`; removed the local `职业分布/种族分布` tabs, race panel, race cards and `selectMode` state. The page now only renders the 4-column × 4-row class cards with class watermark, class count and spec icon+count chips; clicking still opens the roster filtered by class. Summary stays `已记录 N 个角色 · 点击卡片筛选角色`.
- **种族分布 (`matrix`)**: module/view renamed from `组合探索 / Race & Class` to `种族分布 / Race Distribution` (module id `matrix` kept for command/deep-link compatibility); replaced the race × class heatmap/table with the simplified race card grid: 26 races in 5 columns × 6 rows (181×62 px, 8 px gaps), 24 px race icon, white bold race name, right-aligned character count, faint race watermark, empty counts dimmed, tooltip shows faction + count, click filters the roster by race. Removed the old matrix scroll/header/cell state.
- **Corner-fade watermark (earlier request completed)**: added `mask` option to `UI:CreateIcon` (MaskTexture + `AddMaskTexture`, `SetMaskTexture` fallback); integrated the generated `media/ui_corner_fade.tga` (bottom-left alpha 0 → top-right full, rounded top-right cut) so class watermarks (64 px) and race watermarks (52 px) sit flush at the card top-right border (`TOPRIGHT` offset 0,0) with the diagonal opacity fade.
- **Tests**: replaced matrix cell assertions with race card assertions (counts 2/1/0, all race icons, `magharorc` atlas, 5×6 grid pitch, width ≤ 948, click filters roster by race, watermark mask + top-right alignment); overview assertions now require class-only state (`tabs == nil`, `racePanel == nil`, `raceCards == nil`) and class card watermark mask/alignment; preserved WOW-089 by directly asserting clickable `CreateColorCell` is a Button. `python scripts\check_v2.py` passes; `lua tests\v2\run.lua` passes **93/93**; updated CONTRACT, TERMINOLOGY, COMPONENTS, UI_STANDARD, WOW_API_NOTES (WOW-064/088/089 regression references), README/README.zhCN.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261221-235931.zip`). In game `/reload`; verify 战团名册 tabs are `职业分布 / 种族分布 / 战团角色 / 命名建议`, 职业分布 shows only class cards with top-right corner-fade watermarks, 种族分布 shows race cards and clicks filter the roster, then re-check the runtime log.

### Leveling history: character cards for level-up records

- **Reported request**: 升级记录缺少角色卡片，不知道是谁升级了 — add character cards to the leveling history so each level-up shows which character leveled up.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables 2026-12-21 23:50:29) showed only `perf:list`/`perf:memory`/`perf:frame` diagnostics; no current-version blocked/forbidden/error entries (the 2026-12-20 auto-shout `[blocked]` entry remains historical).
- **Level-up capture**: `RecordLevelUp` now stores the character snapshot on every new level-up record (`charKey`, `charName`, `realm`, `classToken`, `classID`, `className`, `raceName`, `raceFile`) using `WarbandMateAPI:GetCurrentCharacterKey()`/`GetCharacters()` plus guarded `UnitName/UnitClass/UnitRace/GetRealmName`; existing legacy records without these fields are kept and rendered with the localized “未知角色 / Unknown character” fallback.
- **History view**: replaced the 5-column `CreateTable` with a virtual `UI:CreateList` of standard `UI:CreateCharacterRow` cards (row pitch 46, card 900×42): class icon, class-colored character name, muted meta line `职业 · 等级 N · 时间 · 区域`, right-aligned duration, and tooltip with class/realm/level/time/duration/zone. Title stays `升级记录（共 N 条）` with a short muted hint `显示触发升级的角色`; newest records remain first.
- **Localization**: added `WM_LVL_HISTORY_CLASS`, `WM_LVL_HISTORY_REALM`, `WM_LVL_HISTORY_HINT`, `WM_LVL_HISTORY_UNKNOWN_CHARACTER`, `WM_LVL_HISTORY_UNKNOWN_CLASS` (en/zh).
- **Tests/docs**: replaced the history column-layout test with `leveling history view renders character cards for level-up records` (character card name/class icon/meta/duration, legacy unknown fallback) and added `level-up records store the leveling character snapshot`; `python scripts\check_v2.py` passes; `lua tests\v2\run.lua` passes **93/93**; updated `docs/v2/COMPONENTS.md`, `docs/v2/CONTRACT.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261221-235408.zip`). In game `/reload`; then `/wm leveling` › 升级记录 shows character cards for new level-ups (older records show 未知角色 until new level-ups are recorded), and re-check the runtime log.

### Overview refactor: class + specialization distribution cards (account overview removed)

- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables 2026-12-21 23:25:28) showed only `perf:memory`/`perf:frame`/`perf:list` diagnostics; no current-version blocked/forbidden/error entries (the 2026-12-20 auto-shout blocked entry is historical).
- **Roster Overview**: removed the low-value Account Overview stat list and replaced the right-side class tiles with a full-width 5-column × 3-row Method-style class card grid (948px): each class card shows class icon, class-colored name and total character count; every class lists all of its specializations as compact rows with 14px spec icon, localized spec name and right-aligned count (0 counts dimmed). Clicking a class/spec row filters the roster to that class; tooltips explain roles and that spec counts use each character's last recorded specialization. Added a one-line summary hint with roster count. No race distribution added because 组合探索 already covers race statistics.
- **Spec data**: added shared `UI.Data` specialization catalog (all 40 Retail specs including Demon Hunter Devourer #1480, `SpecsForClass`, `SpecInfo`, `SpecName`, `SpecRoleName`; optional `GetSpecializationInfoForClassID` enumeration for future specs) and changed `CharacterData` snapshots to capture/persist the current character `specID` (`GetSpecialization`/`GetSpecializationInfo` guarded, `ApplyCharacterInfo`, `PLAYER_SPECIALIZATION_CHANGED` refresh). Existing characters without recorded `specID` show class counts normally and spec counts as 0 until their next login/snapshot.
- **Overview tabs (latest request)**: added a local `职业分布 / 种族分布` tab bar at the top of 战团名册 › 总览: 职业分布 keeps the simplified 4-column class cards with class watermark and icon+count spec chips; 种族分布 renders all 26 races in a 5-column × 6-row grid (181×64px cards) with race icon, white bold name, right-aligned character count, faint race watermark and click-to-filter-roster (zero counts dimmed; tooltip shows faction and count). Summary shortened to `已记录 N 个角色 · 点击卡片筛选角色`.
- **Style simplification after screenshot feedback**: replaced the dense nested full-width spec rows with a calm 4-column × 4-row grid (228×92px cards, 10px gaps) matching the Method-style reference: flat outer cards, subtle class-icon watermark, white bold class name, right-aligned class count, and compact flat icon+count spec chips (`UI:CreateIconValueChip`, 44×28px, 20px icon + value, zero dimmed). Removed double borders/divider clutter; empty class cards stay visually normal (only icon/watermark/counts dim).
- **Fix (screenshot-reported `Cannot assign script handler for 'onclick'`)**: `UI:CreateColorCell` created plain Frames and attached `OnClick`, which real WoW rejects; clickable cells (组合探索) now use `CreateFrame("Button")` + `RegisterForClicks("LeftButtonUp")`. Test stub now rejects `OnClick` on non-Button/Checkbox widgets, with regression assertion that clickable matrix cells are Buttons (`WOW-089`).
- **Tests/docs**: updated overview tests (class counts 2/1/0, spec counts 2/0/1, empty spec dimming, Devourer and 40-spec catalog assertions); added `WOW-088` and `WOW-089`; `python scripts\check_v2.py` passes; `lua tests\v2\run.lua` passes **92/92**.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261221-234547.zip`). In game `/reload`; verify the 职业分布 / 种族分布 tabs, simplified class cards/chips, race cards and click-to-filter, then re-check the runtime log.

### Second pass: dungeon/collection convergence, editable character notes, inventory toolbar actions

- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` showed the fresh SavedVariables from 2026-12-21 23:08:38 with only `perf:memory`/`perf:frame`/`perf:list` diagnostics; no current-version blocked/forbidden entries (the 2026-12-20 auto-shout `[blocked]` remains historical).
- **Dungeon / Collection**: global drop locator moved from `dungeon.loot` tab (now hidden) into Collection as `掉落与幻化 / Drops & Transmog` via optional `dungeon` module lookup + proxy ctx; Dungeon search is now global across expansions when the search box has text and shows "All expansions · X of Y"; Progress reputation mode is labelled "Reputations (Account)" with a scope count and disables the instance selector; World map → instance opens `dungeon.route` (already present in source).
- **Character roster**: notes are now editable inline (`CreateInput` + 保存备注 button, Enter saves to `characters[key].notes`); removed the old unused procedural name generator tables (`NAME_RACES`/`NAME_CLASSES`/`GenerateNameSuggestions`).
- **Inventory**: one-shot transfer/sort buttons moved out of Settings into a compact "容器操作 / Container actions" dropdown on the Search row; `ns.InventoryActions` exposes Transfer/Sort; Search box shares row with scan + actions.
- **Settings slimming**: added `hidden = true` support for feature options in Registry `BuildControls`; hid low-value HUD spacing/padding sliders on Fishing HUD and Stats Panel and advanced waypoint distance/scale sliders (show options, opacity/color/move/drag options remain visible; defaults unchanged).
- **Tests**: updated Map Notes profession link test (opens `professions` and selects the marker's profession), added cross-expansion dungeon search assertion, character notes persistence assertion, collection embedded drops view, inventory action helper checks; `python scripts\check_v2.py` passes; `lua tests\v2\run.lua` passes **92/92**; docs updated (README, TERMINOLOGY, CONTRACT, ARCHITECTURE/UI notes where applicable).
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261221-231856.zip`). In game `/reload`; verify Collection › 掉落与幻化, Dungeon 3 sub-tabs + cross-expansion search, editable character notes, Inventory container actions menu, and slimmed HUD/waypoint settings, then re-check the runtime log.

### Navigation refactor: modern icon-card layout, clearer categories and consolidated workspaces

- **Reported request**: start implementing the layout/interaction refactor; make the design modern and align with the simple icon-card style of Method.gg guides; keep the plugin focused on high-frequency use plus transmog/exploration play.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables 2026-12-21 05:12:55, 1038 min old/stale) showed the current-version `[blocked] UNKNOWN() blocked` entry from the installed build's leveling auto-shout stack (`SendChatMessage` via `Blizzard_DeprecatedChatInfo`), plus perf diagnostics only. Fixed in this update: removed the stale hardcoded Nokhudon Hold area-shout feature and `Shout.lua` TOC load, and hardened leveling `SendYell` to never fall back to the deprecated global `SendChatMessage` (verified at runtime with the existing WOW-074 guard + updated test). `/reload` in game is still required for fresh logs.
- **Category / page groups**:
  - bottom categories are now 角色 · 物品 · 探索 · 界面 · 专业 · 设置 (`adventure` relabelled Explore/探索; new `items` 物品 category);
  - 角色 › 战团名册 merges `overview`/`matrix`/`characters`/`names`; `weekly` legacy snapshot module is registered `hidden = true`;
  - 物品 › 背包与物品 (`inventory` + `gearlv`), 商人补货 (`vendor`), 拾取 (`loot`), 金币与账本 (`gold` + `ledger`);
  - 探索 › 地下城与团队副本、收藏与幻化、地图与传送 (`teleport` + `mapnotes` + `waypoint`);
  - 界面 › 提示信息/动作条/单位与姓名板/小地图与世界地图/聊天/自动化 (`autointeraction` + `quest`) /画面与窗口/宏 (`macros` moved from character);
  - 专业 › 专业总览 replaces 11 separate crafting profession tabs with one icon-card hub; legacy `/wm blacksmithing` etc. still open the hub on that profession;
  - 设置 › 关于/配置方案 (`profiles` moved from character)/WarbandMate 设置.
- **Modern icon-card style**: added `UI:CreateGuideCard` (flat rounded `CreateCard` surface, leading icon, bold title, muted meta line, selection/hover states, clickable) and rebuilt the profession hub around a two-column profession card rail + skills/recipes/records tabbed workspace; overview now shows stats + Method-style class distribution cards (duplicate quick toggles removed); race/class matrix cells are clickable into the roster; names/characters use race + class filters; ledger views renamed to 余额总览/流水总览/商人往来.
- **Tests/docs**: updated navigation/group/module/profession/leveling tests; added guide-card component assertions; `python scripts\check_v2.py` passes (88 Lua files, 11 addon folders); `lua tests\v2\run.lua` passes 92/92; updated README/README.zhCN, CONTRACT, TERMINOLOGY, ARCHITECTURE, UI_STANDARD, COMPONENTS and WOW-074.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261221-224934.zip`). In game use `/reload`, verify the new 角色/物品/探索/界面/专业/设置 navigation, 战团名册 icon cards and race/class filtering, profession icon-card hub + legacy `/wm blacksmithing`, travel/automation/economy groups, then re-check the runtime log with `tools\Get-WarbandMateLog.ps1`.

### Follow-up fixes for Map Notes, trainers, timeline safety and fog removal

- **Reported request**: fix the issues found in the implementation review; narrow profession trainer data scope and make trainer naming accurate.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 6 -Full` still shows the SavedVariables file from 2026-12-21 05:12:55 (625 min old, stale) with only `perf:*` diagnostics and the old fixed auto-shout `[blocked]` entry; `/reload` in game is still required to generate fresh logs.
- **Profession trainer scope/naming**: `tools/import_mapnotes.lua` no longer imports `ProfessionOrders` crafting order benches and only maps explicit profession trainer types (including `ProfessionsMixed`) to `professions/trainer|mixed`; removed gathering-node naming/subtype support. Localized category/feature names are now “专业训练师 / Profession Trainers” with descriptions explicitly excluding gathering nodes and crafting order benches. Regenerated `Data.lua`: 4,556 nodes, professions 450, no `ProfessionOrders`/`orders`/`gather` records.
- **Timeline safety**: expanded conditional keyword detection (different timeline/phase, weekly/monthly schedules, Zidormi, events/festivals, Chinese phase/timeline terms; conditional count 29 → 61), preserved cleaned timeline notes for conditional nodes (`tn` → `node.timeNote`, shown in tooltip/detail warnings), and stripped raw placeholder tokens/legacy banned text from notes; `legacy` nodes remain excluded from pins/search.
- **Class halls**: importer infers class ownership for generic `CH*` nodes from known class hall map IDs and unique explicit `CH<Class>` maps; generic class hall map nodes now resolve their class, current-class filtering applies to them, and class hall pins are tinted with the class color (`Catalog:GetClassColor`). Shared Dalaran map 627/628 remain unclassified where ambiguous.
- **Cluster and teleport actions**: clicking a multi-node map pin now stores the cluster node list and opens the Map Notes view constrained to those markers in the left list (selecting any cluster entry updates the detail pane); typing a search or changing category exits cluster focus. Transport detail now provides “打开传送页面 / Open Teleport Page” linking to the Teleport module.
- **Dungeon/matching/collection**: Dungeon dedupe now only applies to `dungeon`/`raid`/`multi` entrance nodes (not LFR/registrant, delve, passage or exit markers) with a tighter 0.02 normalized distance; multi-entrance Map Notes names list up to three resolved instance names instead of only the first. Exposed `dungeon` service `GetInstanceCollectionStats`; Map Notes and Dungeon tooltips/details now show collection progress (`收藏 x/y`) on demand, while pin color stays cheap (locked grey / class color).
- **Fog removal**: candidate exploration map frames now include `WorldMapFrame`, `BattlefieldMapFrame` and `AreaMapFrame`; weak-table frame hooks react on `OnShow`/`OnUpdate` (0.1s throttle) and `OnMapChanged`/`SetMapID`, with a 0.25s ticker fallback, reducing first-seen fog delay and covering additional map frames without touching exploration data (`WOW-087`).
- **Performance/error handling**: Map Notes pin refresh is debounced/coalesced via `C_Timer.After(0)` so category/filter toggles do not trigger repeated full provider rebuilds; instance resolution in Map Notes uses an instance cache; `MapPins:Refresh` now logs refresh errors instead of silently swallowing them; search view timeline checkbox syncs with persistent `mapnotes.showConditional` changes without discarding local state on every refresh.
- **Tests/docs**: added tests `map notes trainer scope, class hall inference and timeline notes`, `map notes cluster list and teleport link work in the search view`, `clear fog also handles additional map frames`; static check passes (88 Lua files, 11 addon folders); `lua tests\v2\run.lua` passes **92/92**; recorded `WOW-087`; updated `MAP_NOTES_PLAN.md` for narrow trainer scope, timeline notes, collection status and multi-frame fog.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261221-203517.zip`). In game `/reload`, verify narrowed “专业训练师” labels/search, class hall colors/filtering, timeline warnings with notes, cluster list selection, teleport page link, collection status in instance tooltips, and fog removal on world/area maps; then re-check `tools\Get-WarbandMateLog.ps1`.

### Native world map pins, Map Notes integration and one-click fog removal

- **Reported requests**: migrate dungeon entrances to native world map pins and integrate authorized `HandyNotes_MapNotes` Retail data (P0–P2), including professions/class halls/minimap sync; restrict P2 strictly to profession trainers/gathering nodes, class halls, minimap sync and visual-only fog removal; some uncertain timeline markers must be hidden/labelled so wrong markers never appear.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables 2026-12-21 05:12:55, 589 min old) contained only `perf:*` diagnostics and the older `[blocked] UNKNOWN() blocked` auto-shout entry already fixed in code; no new errors from the installed build. Post-deploy check still shows the same stale file (625 min old); `/reload` in game is required to flush SavedVariables and verify the new build.
- **Authorization decision**: MapNotes permission confirmed as **data only, no icons**. `NOTICE.md` now records author BadBoyBarny, source version 3.8.1, transformed-data scope, no BLP/Lua/Options/MapGuessr/FogOfWar copying, and rebuild command. All marker icons use WoW client textures.
- **Host `mapPins` service (`UI/MapPins.lua`, `UI/MapPins.xml`, `WarbandMate.toc`)**:
  - single `MapCanvasDataProviderMixin` provider for `WorldMapFrame` using native `MapCanvasPinMixin` XML virtual template `WarbandMateWorldMapPinTemplate`; global mixin created before XML parsing, lazy attach after `Blizzard_MapWorld`/login, weak-key pin state, guarded `SetPassThroughButtons` compatibility (`WOW-083`);
  - ordered pin sources (`RegisterSource`/`UnregisterSource`/`RefreshSource`/`Refresh`), `OpenMap`, native fallback `SetUserWaypoint`, `mapPins@1` service registration;
  - visual-only fog removal: `worldmap.clearFog` feature in `MapConfig.lua` (default off) enumerates `MapExplorationPinTemplate` pins, hooks `RefreshOverlays` via `hooksecurefunc`, hides `overlayTexturePool` alpha while keeping exploration pins/data untouched, and restores alphas on disable (`WOW-084`);
  - toggle API for the MapNotes view button and `/wm mapnotes fog`.
- **Dungeon migration**: `Catalog.lua` now scans all `GetDungeonEntrancesForMap` entrances per instance (`instance.entrances`), projects every entrance, and exposes markers through the `dungeon` service; `Views.lua` registers native source `dungeon.entrances` with clustering, icons, lockout-aware tooltip/color, left-click open `dungeon.route`, right-click set waypoint via `waypoint` service; custom canvas entrance pin pool removed while route line/trail overlay remains.
- **New companion `WarbandMate_MapNotes` (`mapnotes`, 界面 → 地图与出行 `maps` group, order 75)**:
  - `tools/import_mapnotes.lua` converts authorized Retail node files in a sandboxed Lua pass (Alliance/Horde) into compact `Data.lua`: 4,556 nodes, 661 maps, ~438KB, categories instances 1,334 / services 1,889 / professions 450 / classHalls 149 / transport 656 / other 78; timeline stable 4,474 / conditional 61 / legacy 21; no icons or MapNotes code;
  - `Catalog.lua`: per-map hydration/dedupe, map-layer + minimap flags, faction filter (`UnitFactionGroup`), current/all class hall filter (`UnitClass`), official 14 profession names/classes/localized categories, timeline safety (`legacy` never rendered as pins; `conditional` hidden by default and labelled when `mapnotes.showConditional` is explicitly enabled), cached search index; `mapnotes@1` service;
  - `Pins.lua`: registers `mapnotes` pin source, clusters same-coordinate/category markers, skips entrances already covered by Dungeon pins on the same map, tooltip with category/subtype/map/coords/link map/lockout/timeline warning, left-click opens instance detail (resolvable instance) or Map Notes details, right-click sets waypoint; shared actions for open map/profession page/copy coordinates;
  - `Views.lua`: 948px two-column search view (`mapnotes.search`) with search box, category dropdown, include-timeline checkbox, result count, virtual list with icons, detail card and buttons (world map, waypoint, instance/profession link, copy coordinates), plus “一键去迷雾 / 恢复地图迷雾” button;
  - `Minimap.lua` (`mapnotes.minimap`, default off): world-coordinate-based minimap pins with `GetViewRadius`, `rotateMinimap`/`GetPlayerFacing`, distance sorting, `maxPins` cap, scale/alpha sliders, category/timeline inheritance, tooltip/click/right-click waypoint, zone/CVar events + 0.25s throttled ticker and signature caching (`WOW-085`);
  - Manifest features: `mapnotes.worldMap`, `mapnotes.instances`, `mapnotes.services`, `mapnotes.professions`, `mapnotes.classHalls` (`classFilter` current/all), `mapnotes.transport`, `mapnotes.other` (default off), `mapnotes.showConditional` (default off), `mapnotes.minimap`; command `/wm mapnotes [fog]`; saved variable `WarbandMate_MapNotesDB`.
- **Waypoint integration**: `WarbandMate_Waypoint` exports `Views.Waypoint.Track` and registers `waypoint@1` (`SetWaypoint`, `IsNativePinShown`) so Map Notes pins/details/minimap right-click reuse existing navigation CVar, native user waypoint and world marker logic.
- **Localization/terminology/tests/docs**: all new text localized en/zh using official dungeon/raid/delve/difficulty/profession/class terms; no MapNotes icons copied; added localized gather subtype compatibility. Extended `tests/v2/stub.lua` with MapCanvas provider/pin/canvas APIs, XML skip, multi-entrance fixtures, fog exploration pins; tests added/updated for native pins, multi-entrance Dungeon, Map Notes categories/timeline/faction/class filter/dedupe, search/details/profession link/waypoint/open map/fog button, fog hide/restore, minimap position/rotation/options/filter/right-click, and data header/integrity. Recorded `WOW-083`–`WOW-086`; updated `MAP_NOTES_PLAN.md`, `CONTRACT.md`, `ARCHITECTURE.md`, `TERMINOLOGY.md`, `NOTICE.md`, `README.md`, `README.zhCN.md`, and `scripts/check_v2.py` (10 companion addons).
- **Verification**: `python scripts\check_v2.py` passes (88 Lua files in 11 addon folders); `lua tests\v2\run.lua` passes **92/92**.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261221-153718.zip`, installed `WarbandMate_MapNotes` 2.0.0). In game `/reload`, verify native map pins on zone/continent maps, Map Notes search/categories/profession links/waypoint, timeline markers hidden by default, minimap sync, class hall filter, and one-click fog removal/restore; then re-check runtime log with `tools\Get-WarbandMateLog.ps1`.


### Show dungeon and raid entrances on the world map

- **Reported request**: are the dungeon entrance positions consistent with HandyNotes_DungeonLocations, and can WarbandMate show dungeon/raid entrance markers on the world map like that addon?
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables 2026-12-21 05:12:55, 384 min old) showed only `perf:*` diagnostics and the older `[blocked] UNKNOWN() blocked` auto-shout entry already fixed in code; no new errors. `/reload` is still needed in game to flush and verify current-version logs.
- **Entrance position comparison**: current `instance.entrance` data on the imported 174-instance catalog is zone-map `mapID/x/y`; spot checks match HandyNotes_DungeonLocations zone coordinates closely (Firelands 198: 0.473/0.781 and Vortex Pinnacle 249: 0.7684/0.8459 exact; Stonecore 207: 0.4783/0.519 vs 0.474/0.521) because both use Wowhead-style entrance points; HandyNotes additionally has hand-adjusted continent/minimap overrides and merges crowded points, so a few old-world crowded locations may render slightly differently after projection.
- **Data (`Catalog.lua`)**: added cached `Dungeon:GetEntranceMarkersForMap(mapID)` that returns direct zone entrances and projects child-zone entrances onto their ancestor continent/world map with `C_Map.GetWorldPosFromMapPos` / `GetMapPosFromWorldPos`; markers retain dungeon/raid kind, expansion, source zone coordinates and normalized target coordinates; cache clears on `ResetCatalog` (`WOW-082`).
- **World map overlay (`Views.lua`)**:
  - extended the existing `WorldMapFrame:GetCanvas()` overlay with a reusable pin pool using built-in client marker textures `Interface\MINIMAP\Dungeon` / `Interface\MINIMAP\Raid`, showing entrances on zone maps and projected markers on continent/world maps;
  - nearby markers are clustered (0.022 normalized distance, averaged position) so crowded entrances like Blackrock/Dire Maul render as one marker with a multi-instance tooltip; raid/mixed clusters use the raid marker;
  - hover shows a structured tooltip with instance name(s), dungeon/raid kind and footer hint; left-click selects that instance and opens `dungeon.route` detail in WarbandMate; pins are borderless `link` buttons that do not intercept map drag elsewhere;
  - map ID/size changes update pins incrementally; fewer than one `OnUpdate` rebuild until map/size changes; route lines/animation continue to work independently; `OnShow`/`OnHide` and `ADDON_LOADED`/`PLAYER_LOGIN`/`PLAYER_ENTERING_WORLD` hooks are installed idempotently via a weak-key table.
- **Setting/feature**: added default-on `dungeon.worldMap` feature (“大地图副本入口 / World map dungeon entrances”) with localized description and keywords; activate installs map hooks/refresh, deactivate hides pins immediately.
- **Tests/stub**: added fixture continent map 1400 with zones 50/51; added test `dungeon world map shows entrance markers and click-to-open details` covering zone projection, continent projected markers, dungeon/raid icon textures, normalized pin coordinates, tooltip title/kind/footer, pin click selecting the instance/opening detail, and feature off/on.
- **Docs**: recorded `WOW-082`.
- **Verification**: `python scripts\check_v2.py` passes (80 Lua files in 10 addon folders); `lua tests\v2\run.lua` passes 83/83.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261221-114706.zip`); in game `/reload`, open the world map on a zone and a continent to verify marker position, clustering, tooltips, click-to-open and the feature toggle, then re-check the runtime log with `tools\Get-WarbandMateLog.ps1`.

### Add hover transmog try-on preview with current character model

- **Reported request**: when hovering transmog/loot items (weapons, chest and other slots), show the item icon and worn effect on the left in addition to the item tooltip; the model should use the current character; add a setting toggle.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables 2026-12-21 05:12:55, 236 min old) showed only `perf:*` diagnostics and the older `[blocked] UNKNOWN() blocked` auto-shout entry already fixed in code; no new errors. `/reload` is still needed in game to flush current-version logs and verify after deploy.
- **Item metadata (`Catalog.lua`)**: `Dungeon:GetItemInfo` now preserves `equipLoc`, `classID`, `subClassID`, `transmogAppearanceID` and `transmogSourceID`; `GetTransmogInfo` handles the real 12.1.7 `appearanceID, itemModifiedAppearanceID` return while staying compatible with boolean collection stubs; `GetItemInstantInfo` reads equip loc/class from the real 7-return and structured-table variants (`WOW-081`).
- **Host component (`UI/Components.lua`)**: added `UI:CreateDressUpModel(parent, opts)` wrapper so business code does not create raw frames and model creation stays inside the host UI library.
- **New `Preview.lua` hover card**:
  - uses `CreateFrame("DressUpModel")` through the host helper, `SetUnit("player")` for the current character, `SetAutoDress(true)`, transmog skin/choices/hide flags, unsheathed weapons, and `Dress()` before each `TryOn` to avoid previous preview residue (`WOW-080`);
  - resolves `C_TransmogCollection.GetItemInfo` source ID first and falls back to `"item:<itemID>"`; maps `equipLoc` to slot labels/main-hand/off-hand; weapons use `MAINHANDSLOT`/`SECONDARYHANDSLOT`, armor auto-slots; rings/neck/trinkets show icon + slot and “no visible model change” without calling `TryOn`; mounts/pets/toys show icon + type + “cannot be worn”; `DataPending` shows loading, requests item data, listens for `GET_ITEM_INFO_RECEIVED`, retries, and has a timeout fallback;
  - floating non-interactive card (242×320) on the left of the main window with screen-edge clamp and right-side fallback; header shows the 44 px item icon, name and slot/type, 218 px `DressUpModel` in an inset panel and localized status line; no `OnUpdate`; only one model per view; hides/resets on leave, page hide and row rebind; tracks `PLAYER_EQUIPMENT_CHANGED`/`UNIT_MODEL_CHANGED` to refresh the base character.
  - integrated into Loot & Transmog item rows and detail header hover and instance detail drop rows; existing row virtualization callbacks refresh the preview on rebind.
- **Setting**: added manifest control `dungeon.lootPreview` (“Hover transmog preview / 悬停试穿预览”, default on, localized description/keywords); disabled mode cancels hides preview and hover checks; existing views honor changes on refresh and hover.
- **Localization/tests/stub**: added localized preview status/slot/setting strings; extended test stub with `DressUpModel` call recording (`SetUnit`, `TryOn`, `Dress`, flags); added test `dungeon loot hover preview tries on current character and honors setting` covering icon/name/slot, current-character model, source ID TryOn, main-hand/shield slots, ring no-TryOn, mount fallback, hover delay, leave hide, DataPending→item-data retry, detail header preview and setting off/on.
- **Docs**: recorded `WOW-080` (DressUpModel / TryOn / source ID / DataPending) and `WOW-081` (transmog source ID and equip-slot metadata).
- **Verification**: `python scripts\check_v2.py` passes (80 Lua files in 10 addon folders); `lua tests\v2\run.lua` passes 82/82.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261221-091925.zip`); in game `/reload`, hover loot/transmog items with the preview enabled/disabled, verify icons, current-character try-on for weapons/armor, non-wearable slots and the settings toggle, then re-check the runtime log with `tools\Get-WarbandMateLog.ps1`.

### Fix loot item icons/tooltips and render dungeon, boss and expansion artwork

- **Reported requests**: (1) `掉落与幻化` did not show item icons or hover tooltips — bug or unsupported? (2) Can Dungeon read other resources such as dungeon images and boss images? Also expansion images are unclear and all look the same.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables 2026-12-21 05:12:55) contained only `perf:frame` diagnostics and the older auto-shout `[blocked]` entry that was fixed in the previous update; no new Lua errors. Re-check after in-game `/reload` post-deploy.
- **Loot & Transmog icons/tooltips**:
  - made `Dungeon:GetItemInfo` accept the real 12.1.7 7-return `C_Item.GetItemInfoInstant` signature (icon is return #5 → `results[6]` after `pcall`), keep table fallback, read `C_Item.GetItemInfo` (`itemTexture` at results[11], item name, quality), resolve names via `GetItemNameByID` → `GetItemInfo` and fall back to `GetItemIconByID`/question-mark icon only when all sources fail (`WOW-077`).
  - attached `UI:AttachTooltip` to virtual item rows, the detail item header, and source rows; tooltips resolve live `row.entry` (safe across row reuse) and include item title, collected status, type, item ID, source count and `preview.icon`; detail/list icons use `UI:CreateIcon` fileIDs.
- **Dungeon & boss images**:
  - `Catalog.lua` now caches `EJ_GetInstanceByIndex` image fileIDs (`bgImage`, `buttonImage1`, `loreImage`, `buttonImage2`) and adds `Dungeon:GetInstanceMedia(instance)` (lazy `EJ_GetInstanceInfo` fallback) and `Dungeon:GetBossMedia(boss)` (cached `EJ_GetCreatureInfo(1, journalEncounterID)` `iconImage`/`displayInfo`), with `Interface\EncounterJournal\UI-EJ-BOSS-Default` fallback (`WOW-078`).
  - catalog instance rows show the journal instance crest (28 px) and its tooltip preview; detail header shows the instance icon next to the name; target panel shows the current boss portrait (or instance icon at instance level); detail boss rows and historical `Boss 清单` rows show boss portraits; drop rows and detail tooltips show item icons.
- **Expansion artwork**: `UI.Data.ExpansionDisplay/ExpansionArt` parse `GetExpansionDisplayInfo` and prefer `highResBackgroundID`/`lowResBackgroundID` key art over the transparent `logo`, with logo/banner fallback; catalog expansion cards enlarged from 42×24 to 72×40 non-square, rendered with `crop=false` so each expansion has a clear, distinct wide image (`WOW-079`).
- **Tests**: updated stub to the real 7-return item API, realistic item info, expansion background IDs and `EJ_GetCreatureInfo`; added assertions for item icon resolution/rendering, loot row/detail/source tooltips with item preview, instance and boss media resolution, catalog/detail/boss/fallback row images, distinct 72×40 expansion art (`lua tests\v2\run.lua` 81/81).
- **Verification**: `python scripts\check_v2.py` passes (79 Lua files in 10 addon folders); `lua tests\v2\run.lua` passes 81/81.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261221-062013.zip`); in game `/reload` to flush SavedVariables, verify loot icons/tooltips, dungeon/Boss artwork and expansion cards, then re-check the runtime log with `tools\Get-WarbandMateLog.ps1`.

## Unreleased - 2026-12-20

### Clarify Dungeons & Raids entity hierarchy and add global item-centric loot/transmog browser

- **Reported request**: organize instance / boss / drop / transmog relationships; make Adventure clearer; make observing loot and transmog convenient from both the global view and a single-item view; clearly distinguish instance-level vs boss-level layout and interaction; allow clicking a boss to enter boss level and clicking again to return to instance level.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables 2026-12-21 05:12:55) showed only `perf:frame` diagnostics and the older 2026-12-20 blocked auto-shout entry that was already fixed; no new Lua errors.
- **Data model (`Catalog.lua`)**: added cached `Dungeon:GetGlobalLootCatalog()` / `GetGlobalLootItems()` / `GetGlobalLootItem(itemID)` / `GetItemSources(itemID)` (global unique item -> ordered source list from imported loot), `GetInstanceItemSources(instance, difficultyKey)` (difficulty-aware instance item grouping), and per-character `GetSelectedBossIndex`/`SetSelectedBossIndex` UI selection state; exported through the service.
- **Global item-centric Loot & Transmog view (`dungeon.loot`, `LootView.lua`)**:
  - renamed 掉落搜索 → **掉落与幻化 / Loot & Transmog**; defaults to **all instances** and lists unique items (duplicate bosses merged, source count shown) with virtual list.
  - filters: name/ID search, scope `全部副本/单副本`, kind `全部类型/幻化/坐骑/宠物/玩具`, collection state `全部/未收集/已收集`; item-level count.
  - master-detail layout: left item list (icon, name, kind, source count, collected dot/status); right item detail (icon/name/kind/id, collected state, all sources list). Clicking a source opens that instance at boss level. Added `收藏图鉴` button linking to the warband Collection module.
  - selecting one instance scope shows that instance's selected-difficulty loot grouped by item; item info/name caches raised to cover the global catalog.
- **Instance detail (`Views.lua`)**:
  - true **instance-level** default: no boss target, target panel shows concise `副本级别` hint, boss-only buttons hidden, map shows all route lines, no route marker/animation; world-map button still available and now draws the full floor route overview.
  - click a boss row/pin enters **boss level** (persisted per character/instance), highlights route/pin and shows boss actions; click selected boss/pin again or clear via `SelectBoss(nil)` returns to instance level and clears drop scope. `ToggleBossSelection`, `SelectBoss`, `FocusBoss` APIs separate toggle vs explicit selection; MarkBoss auto-advance follows selected boss.
  - per-boss rows show `collected/total drops` for the current difficulty; drops tab gains `全部 Boss / 当前 Boss` scope selector visible only when a boss is selected, with `当前 Boss` chosen automatically in boss level.
- **Tests/docs**: updated `tests/v2/run.lua` for global catalog/source lookup, item detail selection, instance vs boss level toggle, drop scope switching and per-boss drop stats; documented the hierarchy and interaction rules in `docs/v2/TERMINOLOGY.md`.
- **Verification**: `python scripts\check_v2.py` passes (79 Lua files in 10 addon folders); `lua tests\v2\run.lua` passes 81/81.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261221-060056.zip`); in game `/reload` to verify global Loot & Transmog catalog, item source detail, instance/boss level toggle and boss-scoped drops.

### Refine route progress indicator to hug the route line

- **Reported request**: make the moving route indicator sit closer to the route line instead of floating as a large glow.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables 2026-12-20 21:37:50) showed the prior blocked auto-shout entry and otherwise `perf:*` diagnostics; no new Lua errors.
- **Changes**: route animation marker is now a compact 8 px core dot plus a 16×4 rotated soft trail aligned to the current route leg (offset 4 px behind the dot) on both the embedded dungeon map and the Blizzard world-map overlay; the larger 16–18 px glow blob was removed, trail alpha softly pulses in sync with the dot, and stale trail/marker objects are hidden when no route exists.
- **Verification**: `python scripts\check_v2.py` passes (79 Lua files in 10 addon folders); `lua tests\v2\run.lua` passes 81/81 with the new trail visibility assertion.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261220-220531.zip`).

### Refine Dungeons & Raids layout, expansion cards, world map route and blocked shout fix

- **Reported requests**: expansion logos were forced square and a pseudo `13 本赛 season` appeared above the current expansion 12; ask whether instance list needs the toolbar; simplify detail toolbar (drop difficulty label / previous-next arrows) and merge duplicated CD; remove current-target/map-hint copy and move 清空标记 to the instance header; allow route on the world map; make farm toolbar configurable; show bosses of old instances without route/scenario tasks in a separate panel.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables 2026-12-20 21:37:50) contained a `[blocked]` entry from `WarbandMate_Leveling/Views.lua` auto-shout `SendChatMessage` in 风暴峭壁; fixed in this update (below). Other entries were only `perf:*` diagnostics.
- **Expansion cards**: expansion icon holder is now 42×24 (wide banner aspect, no square stretch); `EJ` tiers above `GetExpansionLevel()+1` (e.g. `本赛 season` tier 13) are folded into the current max expansion and never shown as a fake expansion; imported data tiers are clamped too (`WOW-075`).
- **Catalog**: removed the farm toolbar from the instance list; content moved up to the page top; right rows keep all-difficulty chips/CD summary.
- **Farm toolbar**: removed the `难度` text label and `<` / `>` previous/next difficulty buttons; kept difficulty buttons, CD status, sync checkbox and reset button (wider layout). Added module setting `显示刷本工具条` (`dungeon.showToolbar`, default on, controls/tooltips localized); detail/loot/progress views show or hide and shift layout immediately when toggled; catalog never shows it.
- **Detail layout**: removed the duplicated CD status card; kills/collection cards are now two 462 px cards with progress bars (CD lives only in the toolbar). Removed `当前目标` title, boss meta and status copy; target panel now only shows the current boss name plus step/mark/navigate buttons and a `World Map` button (`大地图`). Removed the long map hint label. Moved `清空标记` into the top instance header next to `入口` (global instance action area).
- **World map route**: `大地图` opens the current floor through `C_Map.OpenWorldMap` (guarded fallback) and draws the current ordered route legs plus moving light on `WorldMapFrame:GetCanvas()` via a transparent overlay; updates/hides by `WorldMapFrame:GetMapID()` (`WOW-076`).
- **Historical instances**: instances with no active routing/scenario steps now show a separate compact `Boss 清单 / Boss List` panel under the target panel (scrollable, clickable to focus, status colored), while keeping map pins and right-side boss/drop lists.
- **Blocked chat fix**: `leveling.autoShout` and Nokhudon area shout check `InCombatLockdown`, `IsInInstance`, `C_ChatInfo.InChatMessagingLockdown` and dead/ghost state before sending, and prefer `C_ChatInfo.SendChatMessage` with fallback to global; recorded `WOW-074`.
- **Tests/verification**: `python scripts\check_v2.py` passes (79 Lua files in 10 addon folders); `lua tests\v2\run.lua` passes 81/81, including season tier clamp, non-square expansion icon, toolbar setting toggle, fallback boss panel, header reset placement, world map route overlay and blocked auto-shout guard.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261220-220349.zip`); in game `/reload` to apply and verify expansion cards, simplified detail/toolbar, world map route and fallback boss panel, then re-check the runtime log (the blocked auto-shout fix requires `/reload` to clear the old log entry).

### Replace dungeon boss pins with boss icons and animate route direction

- **Reported request**: the yellow box on the route map should be represented with a common boss icon if it is a boss; clarify whether route lines are ordered and make them advance dynamically.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables 2026-12-20 21:00:55) showed only `perf:frame` / `perf:memory` / `perf:list` diagnostics; no Lua errors, `blocked` or `forbidden` entries.
- **Boss pins**: the yellow/selected square was the focused boss pin button using the default button frame (`UI:CreateButton` variant default), with its index/✓ label. Pins now use a borderless link button with a small inset plate and the built-in boss skull icon `Interface\TargetingFrame\UI-RaidTargetingIcon_8`; focused pin scales slightly and gets `borderFocus`, killed pins desaturate/dim, and pin tooltips show `1. Boss Name` plus current/pending/defeated status and optional marker. Ordering uses the existing boss index and route order.
- **Route animation**: route data is ordered (`routing` steps → segments → points); current target step stays bright blue while other steps stay dim. Added an 18 px additive glow marker (`waypoint_glow.tga`) that travels forward along the current step's ordered visible route segments on the active floor (falling back to ordered visible boss-to-boss segments when no route data exists), looping at 90 px/s with a soft pulse; `OnUpdate` lives on `mapArea` and stops when the map panel is hidden.
- **Localization/tests**: map hint now explains the bright route/moving light; added assertions for the boss skull icon, animated path creation, visible marker and forward distance advance in `dungeon browser, detail difficulty, lockout, loot and boss navigation`.
- **Verification**: `python scripts\check_v2.py` passes (79 Lua files in 10 addon folders); `lua tests\v2\run.lua` passes 78/78.
- **Deployment**: deployed via `tools\deploy.ps1`.

### Clarify Adventure scope: current character, with explicit warband collection exception

- **Decision**: `冒险` operational scope is the **current character** for character-bound state (instance lockouts/CD, kills, manual marks, reset, difficulty view); WoW lockouts and `ResetInstances` are per-character and cannot be treated as warband totals. `收藏图鉴` remains the explicit **warband-wide** exception (mount/pet/toy/transmog data is account-level). Future cross-character CD is only a read-only `战团CD快照` and must never override live current-character lockouts, reset or difficulty sync.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables 2026-12-20 21:00:55) showed only `perf:frame` / `perf:memory` / `perf:list` diagnostics; no Lua errors, `blocked` or `forbidden` entries.
- **Changes**:
  - `Catalog.lua`: dungeon view state (`selectedInstance`, per-instance difficulty) now persists under `data.viewByCharacter[characterKey]` with one-time migration of legacy account-wide fields; added `Dungeon:GetScope()` / service `GetScope()` returning `"character"`; full progress/lockout paths stay keyed by current character.
  - `Localization.lua` / `Manifest` description and catalog count now say 当前角色 (`Current character`), so CD/list stats cannot be mistaken for warband totals.
  - `Modules/Loot.lua`: recent loot history moved to `data.lootByCharacter[characterKey]` with legacy `data.loot.recent` migration; module description now says current character.
  - Docs: added `Data scope: current character vs warband` rules to `docs/v2/ARCHITECTURE.md` and `docs/v2/TERMINOLOGY.md`.
  - Tests: added character-switch isolation assertions for dungeon selected instance/difficulty, service scope `"character"`, and per-character loot history migration; all existing dungeon tests updated to the scoped view store.
- **Verification**: `python scripts\check_v2.py` passes (79 Lua files in 10 addon folders); `lua tests\v2\run.lua` passes 78/78.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261220-213235.zip`); in game `/reload` to apply and verify character-scoped dungeon state/loot history.

### Polish Dungeons & Raids expansion cards, catalog difficulty status and detail layout

- **Reported request**: expansion list should be icon cards with icon, ordinal + name and count; right instance list should show every difficulty and whether it is on CD with next CD time; remove the instance type filter; detail layout is cluttered and should convey collected/farmable state visually instead of piling up text.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables 2026-12-20 21:00:55) showed only `perf:frame` / `perf:memory` / `perf:list` diagnostics; no Lua errors, `blocked` or `forbidden` entries.
- **Expansion cards**: left list rows are now 46 px cards with expansion logo (`UI.Data.ExpansionIcon`, English-name first and tier - 1 fallback for localized `EJ_GetTierInfo` names), ordinal (`01`, `02` …), name and instance count; `ALL_EXPANSIONS_ICON` covers the 全部资料片 card; left column widened to 220 px with matching right column at 244/704.
- **Instance rows**: removed the instance type dropdown/filter; each row now shows kind + boss count, colored difficulty chips for every supported difficulty (green = open/repeatable, amber = locked), and right-aligned `下个CD：…` for the earliest locked reset (or compact `可刷`/`已锁定`); row tooltip lists per-difficulty lockout. Added `Dungeon:GetInstanceLockoutSnapshot` and exposed it on the service (`WOW-073` recorded).
- **Detail layout**:
  - three flat `CreateCard` status tiles at 0/324/648 × 300×54: compact CD value with a 10 px status dot, kill and collection fractions with 112×6 pill progress bars instead of long sentences;
  - map panel now embeds floor/variant dropdowns and progress label (242 px panel, map area at 12 px top inset); target panel enlarged to 106 px with a separate colored status label; shortened map hint; right list header starts at −122;
  - boss rows use colored status dots and short labels (`已击杀` / `已标记` / `当前` / `待击杀`); drop rows use colored dots, dim/desaturate collected icons and names, and amber uncollected state instead of plain text-only status.
- **Tests/docs**: updated `tests/v2/run.lua` for icon cards, ordinal/count metadata, removed type filter, all-difficulty row snapshots/next CD, localized-name icon fallback and visual status bars/dots; recorded `WOW-073`.
- **Verification**: `python scripts\check_v2.py` passes (79 Lua files in 10 addon folders); `lua tests\v2\run.lua` passes 78/78.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261220-212746.zip`); in game `/reload` to apply, verify expansion cards, catalog difficulty/CD hints and detail layout, then re-check the runtime log.

### Reorder main bottom categories

- **Reported request**: main window category order should be 角色、界面、冒险、专业、设置.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables 2026-12-20 21:00:55) showed only `perf:frame` / `perf:memory` / `perf:list` diagnostics; no Lua errors, `blocked` or `forbidden` entries.
- **Changes**: `ns.CATEGORY_ORDER` in `Core/Runtime.lua` is now `character, interface, adventure, profession, other, settings`; bottom category tab strip and category-sorted module registry follow this order. Updated category priority docs in `TERMINOLOGY.md`, `CONTRACT.md`, `UI_STANDARD.md` and host tables in `README.md` / `README.zhCN.md`.
- **Verification**: `python scripts\check_v2.py` passes (79 Lua files in 10 addon folders); `lua tests\v2\run.lua` passes 78/78 with updated category-order assertion.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261220-211047.zip`); in game `/reload` and verify bottom tabs are 角色 · 界面 · 冒险 · 专业 · 设置, then re-check the runtime log.

### Add persistent Dungeons & Raids farm toolbar, difficulty sync, reset and commands

- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables 2026-12-20 21:00:55) showed only `perf:frame` / `perf:memory` / `perf:list` diagnostics; no Lua errors, `blocked` or `forbidden` entries.
- **Shared toolbar (`Toolbar.lua`)**: added one compact toolbar at the top of all Dungeon module views (副本列表 / 副本详情 / 掉落搜索 / 进度与统计):
  - difficulty buttons (`随机/普通/英雄/史诗`, unsupported hidden) with per-difficulty good/locked status dot and hover description, plus `<` / `>` cycle buttons
  - current CD status label (`CD：可刷` / `CD：可重复刷` / `CD：1天 1小时` etc.)
  - `同步游戏难度` checkbox (default off, persisted in module data); when enabled, changing difficulty also calls `SetDungeonDifficultyID` for dungeons or `SetRaidDifficultyID` for raids after `CanChangePlayerDifficulty` + combat checks; LFR refuses direct sync and explains Group Finder queueing
  - `重置地下城` button calling `ResetInstances` outside instances/out of combat with confirmation dialog; tooltip/messages explain it resets all resettable dungeons for the character and does not affect raid/weekly lockouts
- **Detail de-duplication**: removed the duplicate header difficulty buttons from detail and renamed the local reset to `清空标记` with tooltip clarifying it only clears manual kill marks; `detail.toolbar`/`detail.difficultyButtons` reuse the shared toolbar. All module views now start below the toolbar (catalog, detail map resized to 190px canvas to fit, loot and progress rows shifted).
- **Commands**: `/wm dungeon [diff [next|prev|<key>]|reset]` via manifest command; `diff` updates selected instance difficulty with sync if enabled and prints viewing difficulty, `reset` applies the same guards and feedback; no arg opens the Dungeon tab.
- **Stub/tests/docs**: added `CanChangePlayerDifficulty` / `SetDungeonDifficultyID` / `SetRaidDifficultyID` / `ResetInstances` / saved lockout and difficulty loot fixtures in `tests/v2/stub.lua`; added `dungeon toolbar switches difficulty, syncs game difficulty, resets and exposes commands` covering toolbar on all four views, cycling/selection, sync on/off, LFR refusal, cooldown/disallow/combat guards, reset confirmation/success/inside-instance/combat/failure, and slash commands. Recorded `WOW-071` and `WOW-072`.
- **Verification**: `python scripts\check_v2.py` passes (79 Lua files in 10 addon folders); `lua tests\v2\run.lua` passes 78/78.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261220-210941.zip`); in game `/reload`, open 冒险 › 地下城与团队副本 and check the toolbar, `/wm dungeon diff prev`, `/wm dungeon reset`, then re-check the runtime log.

### Redesign Dungeons & Raids browser and instance detail

- **Reported request**: use official terms 地下城 / 团队副本 / 地下堡; browse by expansion list on the left and instance list on the right; clicking an instance switches to the second tab for instance details with CD, kills, drops and route; make difficulty (随机/普通/英雄/史诗, no LFR for dungeons) easy to switch because difficulty controls both lockout and loot.
- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` (SavedVariables 2026-12-20 19:49:58) showed only `perf:frame` / `perf:memory` diagnostics, no Lua errors, `blocked` or `forbidden`. A later reload log (SavedVariables 20:14:10) showed only `perf:list` (ProgressView virtual list first-bind) and `perf:memory`, still no errors/blocked/forbidden.
- **Official terminology**: renamed module/view to 地下城与团队副本 / Dungeons & Raids, 副本列表, 副本详情; kind filters/labels use 地下城、团队副本、地下堡; difficulty labels use 随机/普通/英雄/史诗; replaced old 5 人副本 wording and updated `.toc`, `TERMINOLOGY.md`, `README.md`, `README.zhCN.md`.
- **Browser (`dungeon.catalog`)**: left expansion list with per-expansion counts, right virtualized instance list with search, type filter (全部/地下城/团队副本/地下堡), selected difficulty and CD badge; clicking a row selects the instance and switches to the second view (`dungeon.route`). Type changes auto-switch to an expansion that has matching instances.
- **Detail (`dungeon.route`)**: header difficulty buttons (`随机/普通/英雄/史诗`, LFR hidden for dungeons), three live cards (锁定与 CD, 击杀进度, 掉落收藏), route map with floor/variant selectors, boss pins, current target panel with 标记击杀/撤销击杀, 标记并导航 and 入口导航, plus a right-side switch between Boss 击杀 and 掉落 lists with collection filter. Difficulty is persisted per instance; changing difficulty updates CD, kills, loot, route variants and card labels together.
- **Difficulty-aware data**:
  - Difficulty IDs map to LFR (`7/17/151`), Normal (`1/14/3/4/9` …), Heroic (`2/15/5/6`), Mythic (`23/8/16`); unsupported types are hidden per instance via `C_EncounterJournal.InstanceHasDifficultyID`.
  - CD/kills use `GetNumSavedInstances` / `GetSavedInstanceInfo` / `GetSavedInstanceEncounterInfo`; only `locked=true` entries count, historic records are ignored, LFR wing/multiple lockout entries are aggregated, and boss kills are matched by normalized name/aliases. `RequestRaidInfo` is throttled and `UPDATE_INSTANCE_INFO` triggers refresh.
  - Manual boss marks are stored per difficulty (legacy key remains a fallback); unticking a legacy mark clears it. Normal dungeons show repeatable/no lockout.
  - Drops come from difficulty-selected EJ queries (`EJ_SetDifficulty` + `EJ_SelectInstance` + `EJ_SelectEncounter` + `EJ_GetNumLoot` + `C_EncounterJournal.GetLootInfoByIndex`) with state save/restore, per-instance/difficulty cache capped at 24, imported-loot fallback, and special/trash additions.
  - Route variants follow difficulty: LFR shows wings, non-LFR shows full/skip; nav target converts non-waypointable floor maps to parent map coordinates before setting the native waypoint.
  - Recorded `WOW-068`, `WOW-069`, `WOW-070`.
- **Verification**: `python scripts\check_v2.py` passes (78 Lua files in 10 addon folders); `lua tests\v2\run.lua` passes 77/77, including new `dungeon browser, detail difficulty, lockout, loot and boss navigation` covering terminology, browser expansion/type/search/OpenSubtab, dungeon LFR hiding, difficulty-specific CD/live kills/loot, manual mark isolation, LFR/skip variant filtering, imported-loot fallback and boss waypoint conversion.
- **Deployment**: deployed via `tools\deploy.ps1` (backup `backups\AddOns-20261220-202917.zip`). In game `/reload`, open 冒险 › 地下城与团队副本 to verify layout/lockout/loot/navigation, then re-check the runtime log.

### Optimize Chat settings and add quick chat mode switching

- **Runtime log check (pre-edit)**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  (SavedVariables 2026-12-20 19:49:58, Interface `120107`) showed only
  `perf:frame` / `perf:memory` diagnostics; no Lua errors, `blocked` or
  `forbidden` entries.
- **Removed low-value / duplicate Chat features**: `chat.restore`
  (duplicate of persisted `chat.copy` + `/wm chatcopy`), `chat.whisper`,
  `chat.shortChannels`, `chat.compactText`, `chat.spamFilter`, `chat.noFade`
  and `chat.arrowKeys`. Kept timestamps (with CVar restore), chat copy/log,
  command input history, keep-edit-box, class colors, item icons, clickable
  URLs and social shield.
- **Fixed repeated setting groups**: reordered Chat features so group headers
  are contiguous and unique (显示 / 消息增强 / 输入与快速频道 / 过滤与防护).
- **Added quick chat mode switching (`chat.quickMode`)**: in the chat edit box
  hold the configured modifier (Alt/Ctrl/Shift) with Up/Down to cycle available
  channels in order Say → Party → Raid → Instance → Guild → Officer → Yell →
  Whisper. Availability checks cover home/instance party state, raid vs party,
  guild + `C_GuildInfo.IsGuildOfficer`, and player target for whisper; skips
  party in raids, respects `InChatMessagingLockdown`, clears `tellTarget` when
  leaving whisper, uses `HookScript("OnKeyDown")` (never replaces Blizzard
  scripts), `ChatFrameEditBox` setters with attribute fallback, and ctx
  cleanup. Recorded `WOW-066` and `WOW-067`.
- **Verification**: `python scripts\check_v2.py` passes (78 Lua files in 10
  addon folders); `lua tests\v2\run.lua` passes 76/76, including group-header
  uniqueness, removed-feature checks, quick mode cycle/option/target/lockdown/
  raid/disabled regression assertions and cleanup of a leaked test modifier.

### Restructure categories and page groups

- **Top-level categories** now follow 冒险 Adventure / 角色 Character /
  专业 Professions / 界面 Interface / 设置 Settings (internal `other` fallback
  retained; legacy `gameplay`/`quests` → `adventure`, `social` → `interface`
  aliases for stale remembered keys).
- **Adventure category**: `dungeon` (order 10), `collection` (30), `quest` (40),
  `loot` (50) with one page per module; `WarbandMate_Delves` remains a planned
  companion slot (`adventure`, order 20) for a later phase.
- **Interface groups**: added `chat` 聊天 and `autointeraction` 自动交互,
  renamed `maps` to 地图与出行 / Maps & Travel and added `teleport`/`waypoint`
  alongside `minimap`/`worldmap`; removed `gameplay`, `quests`, `social`
  categories and `lootvendor`/`navigation` groups.
- **Other moves**: `vendor` → `character`; `chat` title simplified to 聊天 /
  Chat; search paths for grouped interface pages now always include the group
  name (`界面 › 聊天`).
- **Docs/tests**: updated `TERMINOLOGY.md`, `CONTRACT.md`, `ARCHITECTURE.md`,
  `UI_STANDARD.md`, `INTEGRATION_DESIGN.md`, `README.md`, `README.zhCN.md` and
  navigation tests for the new category/group layout and search paths.
- **Deployment**: deployed with `tools\deploy.ps1` (backup
  `backups\AddOns-20261220-201020.zip`). In game, `/reload` to flush
  SavedVariables, then re-run the runtime log check.

### Follow-up on in-game "out of memory" dialog and item cache isolation

- **Reported**: in-game WoW dialog "没有足够的内存" with the Battle.net memory
  support link; fresh runtime log now available (SavedVariables 2026-12-20
  19:01:46).
- **Fresh log evidence**:
  - `WarbandMate_Dungeon` stays flat at **7,170–8,245 KB** across 18:20–18:29
    entries with no growth trend, confirming the module itself is not leaking.
  - Overall Lua heap peaked at `282,258 KB` (baseline `161,093 KB`, project
    diagnostic threshold `262,144 KB`); total addon memory was `118–135 MB`,
    driven mainly by host `WarbandMate` (`48,971–115,955 KB`, with a
    `41,588`-entry transmog collection build logged at 18:19) and
    `WarbandMate_Inventory` (`8–17 MB`). RetroRuns was also loaded at the
    earlier native OOM crash and is not included in the Diagnostics addon
    total.
  - No Lua errors, `blocked` or `forbidden` entries were recorded.
- **Cache isolation fix**: `Dungeon:GetItemInfo` no longer calls host
  `UI.Data.Transmog`/`Data.Mount`/`Data.Pet` caches (unbounded caches counted
  under host `WarbandMate` memory). It resolves mount/toy/pet/transmog state
  directly from client APIs, and the loot view caps its own per-view item/name
  caches (2,000 / 8,000 entries).
- **Data summary**: route `Data.lua` (~742 KB with LFR wings), `DataZh.lua`
  (~467 KB), `LootData.lua` (~96 KB), `ProgressData.lua` (~12 KB).
- **Verification**: `python scripts\check_v2.py` passes; `lua tests\v2\run.lua`
  passes 76/76.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261220-191323.zip`); `/reload` in game, then re-check the
  log. If the dialog recurs, disable RetroRuns while testing (duplicate route
  data); the largest memory contributor in the log is the host Collection
  catalog, not `WarbandMate_Dungeon`.

### Restore Nokhudon Hold nearby-player auto-shout

- **Reported issue**: 欧恩哈拉平原升级点“检测附近超过 70 级或疑似组队玩家并自动喊话”的功能在 v2 中缺失，设置里找不到。
- **Changes**: Ported the legacy `WarbandMate_Leveling` shout detector as a new default-off feature `leveling.areaShout`（设置中显示为“附近高等级/组队玩家自动喊话”）。It scans every 3 seconds only while alive, out of instances and inside Nokhudon Hold in Ohn'ahran Plains (map 2023, center 0.35/0.39, radius 0.08; degrades to the whole zone if coordinates are unavailable). It ignores own party/raid members, detects players strictly above level 70 (highest level named) or two non-party players within 12 yards (approximate grouped rule), uses `UnitGUID` de-duplication, secret-value guards and `pcall` wrappers, triggers only on a fresh edge with a 120-second cooldown, and sends localized `/y` templates in the `YELL` channel. The legacy localized reminder and over-level/grouped templates were restored. Recorded `WOW-065`.
- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 10 -Full` showed only memory/frame diagnostics, no Lua errors, `blocked` or `forbidden` entries.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua` (76/76) pass; added regression test covering zone/spot guards, level-70 boundary, trigger edge/cooldown, template names/fallback, party exclusion, grouped rule, and ticker cleanup on disable. Synced `Shout.lua`, `Manifest.lua`, `Views.lua`, `Localization.lua` and the `.toc` to the live addon directory.

### Fix class matrix race column width and missing race icons

- **Reported issue**: 职业矩阵的种族列太窄，库尔提拉斯人、至高岭牛头人等长名称被截断；部分种族（如玛格汉兽人）图标不显示。
- **Root causes**: 中文种族列宽仅 108px，扣除图标和间距后文字区只有 84px；`Mag'har Orc` 的 atlas 别名错误地写成 `maghar`，而客户端真实 atlas 名是 `magharorc`，校验失败后图标被隐藏。
- **Fix**: 中文种族列宽调整为 148px、英文调整为 176px，职业列相应略微收窄并仍保持在 924px 内容宽度内；种族 atlas 解析同时支持真实 `magharorc` 别名与原始键兜底，并补充 `raceicon64-%s%s` 备选格式。记录 `WOW-064`。
- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 10 -Full` showed only memory/frame diagnostics, no Lua errors, `blocked` or `forbidden` entries.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua` (75/75) pass; matrix test now asserts all 27 race icons, `magharorc` resolution, long race-name width and no horizontal overflow. Synced `UI/Data.lua` and `Modules/CharacterData.lua` to the live addon directory.

### Polish currency icons and warband-shared display

- **Reported request**: 货币列表/详情没有图标，账号共享货币应统一用蓝色“战团共享”表示，对齐魔兽官方术语。
- **Changes**: Currency list rows now show the currency icon (`iconFileID`) before the name; the currency detail heading includes inline icon markup. Account-wide currencies are labeled “战团共享” / “Warband Shared” in blue (`info` semantic color token), aligned with WoW terminology, and no longer list a misleading per-character distribution for the shared total. Non-account-wide currencies keep their character distribution. Currency detail now uses “货币 ID” instead of “物品 ID”. Cross-character currency aggregation fills missing icon/name metadata from other scanned characters. Recorded as `WOW-063`.
- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 10 -Full` showed only memory/frame diagnostics, no Lua errors, `blocked` or `forbidden` entries.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua` (75/75) pass; expanded inventory currency view test covers row/detail icons, blue “战团共享” label, hidden shared-character distribution and currency ID wording. Synced `UI/Style.lua`, `Localization.lua`, `Service.lua` and `Views.lua` to the live addon directories.

### Fix duplicated warband bank counts in inventory search

- **Reported issue**: 物品搜索详情里每个角色都显示相同的战团银行数量（如每个角色 1010），账号总量变成角色数 × 1010（12120），角色分布明显失真。
- **Root cause**: 战团银行是账号共享容器，但旧版 `Scan()` 把读到的战团银行物品写到当前角色的 `char.items[itemID].warband`。多个角色访问过战团银行后都保存了同一份共享快照，`GetAggregated()` 又把每个角色的 `total` 相加，导致战团银行数量按角色数倍增并出现在每个角色分布中。
- **Fix**: 新增账号级 `db.warband.items` 仅保存一份共享战团银行快照；`Scan()` 只在实际扫描 Account 银行页时更新它，角色条目不再保存 `warband`。`GetAggregated()` 汇总时只加一次战团银行，并且不把战团银行放进角色分布。Schema 4 迁移会合并旧数据中每个角色的重复战团快照（取最大单份数量），保留角色自己的背包/银行数量并清理只剩战团计数的角色条目。记录 `WOW-062`。
- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 10 -Full` showed only memory/frame diagnostics, no Lua errors, `blocked` or `forbidden` entries.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua` (75/75) pass; added migration regression test covering duplicate per-character warband snapshots and character distribution, and expanded scan/aggregation assertions. Synced `WarbandMate_Inventory/Service.lua` to the live addon directory.

### Unify profession skill icons

### Unify profession skill icons

- **Reported issue**: 很多专业页面的“熟练度”标题前不显示图标，只有少量已扫描专业有图标，显示不统一。
- **Root cause**: `Professions:GetProfessionIcon` only returned icons stored in `db.professions.icons`, which `GetProfessionInfo` populates only for the current character's learned professions during a scan. Other professions/older data had no icon entry, so the shared profession workspace header rendered without an icon.
- **Fix**: Added `UI.Data.ProfessionIcon(profId)` with client icon texture fallbacks for all 14 professions; `Professions:GetProfessionIcon` now prefers scanned icons (including numeric fileIDs) and falls back to the static profession icon. The shared workspace skill header always renders the icon, and the cooking/archaeology/fishing skill section headers now use the same profession icons. Recorded the finding as `WOW-061`.
- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 10 -Full` showed only memory/frame diagnostics, no Lua errors, `blocked` or `forbidden` entries.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua` (74/74) pass; added regression test `profession pages always show profession icons for skill sections` covering all fallback icons, scanned-icon priority and workspace/companion pages. Synced modified host/companion files to the live addon directory.

### Simplify macro catalog filters

- **Reported request**: remove the category, specialization and race filters from the Macro Catalog; keep only the class filter and rename “仅显示当前角色可用” to “仅当前可用”.
- **Changes**: `CatalogView` now creates only the class dropdown (180 px), the “仅当前可用” checkbox and a right-aligned count label on one compact filter row; the list starts at `-38` instead of `-62`. Filtering uses the catalog with `category="all"`, selected class and no spec/race filter, while “仅当前可用” still checks compatibility with the current character's class/spec/race. Localization updates both English and Chinese wording.
- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 10 -Full` showed only memory/frame diagnostics, no Lua errors, `blocked` or `forbidden` entries.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua` (73/73) pass; expanded macro catalog test asserts one dropdown, class label and new checkbox wording. Synced `CatalogView.lua` and `Localization.lua` to live addon files.

### Rename leveling history to leveling records and fix table columns

- **Reported issue**: 升级“履历”应改名为“升级记录”；升级记录列表的列相互重叠，等级/时间/用时/区域全部挤在最左侧。
- **Root cause**: `UI:CreateTable` computed each column start x with `column._x = x + padding` but never advanced `x` after each column, so every table row rendered all cells at x=8. Renamed all Chinese user-facing “升级履历” wording to “升级记录” in Leveling localization, manifest keywords, `.toc` notes and `CONTRACT.md`.
- **Fix**: advance `x` by each column width in `CreateTable`; added table column-position regression assertions and a Leveling history view test covering wording, title and column offsets. Added `page.historyPanel` exposure for testing.
- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` showed only memory/frame diagnostics, no Lua errors, `blocked` or `forbidden` entries.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua` (73/73) pass; synced `UI/Components.lua` and `WarbandMate_Leveling` files to the live addon directory.

### Fix collection recent transmog placeholders

- **Reported issue**: 收藏图鉴“最近获得”列表出现大量 `幻化 #<ID>` 行和红色问号图标。
- **Root causes**: transmog source traversal relied on contiguous `#`/index walking
  for `GetAllAppearanceSources` (which can be sparse), and metadata hydration only
  read `GetAppearanceSourceInfo` (no item name/itemID unless cached) without
  consulting `GetSourceInfo(sourceID)` / `GetSourceIcon`; `GetRecent` also
  fabricated placeholder entries for keys missing from the current catalog.
- **Fix**: source collection iterates sparse numeric keys via `pairs`/sorted
  keys; hydration combines `GetSourceInfo` (itemID/name/quality/sourceType) with
  `GetAppearanceSourceInfo`/`GetSourceIcon` (cross-class icon/itemLink);
  recent history resolves through the current catalog entry and omits missing
  keys instead of showing placeholder names/icons.
- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  (SavedVariables 2026-12-20 02:06:08) showed only threshold diagnostics, no
  Lua errors, `blocked` or `forbidden` entries.
- **Docs/tests**: recorded `WOW-060`; added sparse-source/recent regression
  test; `python scripts\check_v2.py` and `lua tests\v2\run.lua` (72/72) pass.
- **Deployment**: synced `addons/WarbandMate/Core/Collection.lua` to the live
  addon directory; use `/reload` in game to rebuild the transmog catalog and
  resolve existing recent history entries.

### Complete Dungeons & Routes views: loot locator, progress, achievements and reputation

- **Data import**: added compact `LootData.lua` (~96 KB, 14k loot/special
  entries), `ProgressData.lua` (~12 KB, boss/raid/glory achievement IDs) and
  restored `lfrWings` routing metadata (25 raids) in `Data.lua` (~742 KB) plus
  matching zhCN entries in `DataZh.lua` (~467 KB). All imported from RetroRuns
  3.7.1 with authorization recorded in `NOTICE.md`.
- **New `dungeon.loot` view**: search by item name/ID across all instances or
  browse one instance; filter by collected/uncollected; resolves mounts, pets,
  toys and transmog through `UI.Data`/client APIs; virtualized list; route
  jump sets selected instance and focuses the source boss; entrance navigation.
- **New `dungeon.progress` view**: summary cards for boss progress, drop
  collection, achievements and reputation; virtualized mode list for
  - Boss checklist with per-boss defeat state, optional marker, drop
    collection and achievement stats;
  - Associated achievements with completed/incomplete state and points;
  - All reputations with reaction, standing/next threshold or paragon progress
    and account-wide flag.
- **Route variants**: route view now exposes full route, skip route when
  available and each LFR wing; boss order, pins, route lines, notes and
  previous/next focus follow the selected variant; variant resets when
  switching instances.
- **Data helpers**: `Dungeon:GetLootData`, `GetAchievementData`, `GetItemInfo`,
  `GetBossLootStats`, `GetInstanceCollectionStats`, `GetBossAchievementStats`,
  `GetInstanceAchievements`, `GetReputationList`, `GetRouteVariants`,
  `GetActiveRouting`, `GetVariantBossIndexes`, variant-aware
  `GetStepForBoss`/`GetStepNote`/`IsBossOptional`.
- **Client API notes**: added `WOW-062` (achievement/reputation/item
  classification APIs, headers, account-wide and paragon fields).
- **Tests**: extended stubs with achievement/reputation fixtures and added
  regression test `dungeon loot locator and progress statistics`; extended
  route assertions for Tomb of Sargeras full/skip/LFR variants.
  `python scripts\check_v2.py` passes; `lua tests\v2\run.lua` passes 71/71.
- **Memory**: compact loot/progress data measured ~4.1 MB total raw tables
  after GC locally; lists are virtualized and catalog remains lazy.
- **Runtime log note**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` still read
  the 02:06 SavedVariables snapshot (crash prevented flush); no new log entries
  were available until the next `/reload`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261220-182339.zip`); `/reload` in game then verify
  `/wm dungeon` views and send/re-check the runtime log.

### Reduce Dungeon memory footprint after native out-of-memory crash report

- **Reported**: World of Warcraft reported running out of memory; user asked
  whether the addon leaked memory.
- **Crash evidence**: `Warcraft\_retail_\Errors\2026-12-20_18.10.50_Error_25176.txt`
  shows a native `Out of Memory` exception in `Wow.exe` (`ERROR #8`,
  `new[]` requested 134,217,728 bytes / 128 MB), with `<LuaErrors> 0`; loaded
  addons at crash included RetroRuns 3.7.1 and WarbandMate_Dungeon 2.0.0.
  `tools\Get-WarbandMateLog.ps1 -Last 40 -Full` was still reading SavedVariables
  from 02:06:08 (the game crashed before flushing variables), showing only
  older `perf:*` diagnostics and no Lua errors, `blocked` or `forbidden`.
- **Finding**: no unbounded Lua growth or retained-view leak was found in
  `WarbandMate_Dungeon`; the crash is a native client allocation failure, not
  a Lua exception. The imported RetroRuns data did add a one-time memory cost
  and also duplicates data when RetroRuns itself is loaded, so the footprint
  was reduced.
- **Mitigations**:
  - Trimmed `Data.lua` from ~895 KB to ~627 KB and `DataZh.lua` from ~495 KB
    to ~451 KB by deferring fields not yet used by the current route view
    (boss loot/achievements/special loot, LFR wings, POIs/events/legacy
    extras); local Lua measurement after GC dropped from ~5.4 MB to ~3.2 MB.
    Deferred fields can be re-imported when their views are implemented.
  - Removed the `dungeon.track` 2-second login timer that built the catalog
    automatically; catalog build is now lazy when opening a Dungeon page or
    handling the first encounter event, and world/zone handlers skip work
    until a catalog exists.
  - Virtualized the instance catalog list (`virtual = true`) so only visible
    rows create frames.
- **Verification**: `python scripts\check_v2.py` passes; `lua tests\v2\run.lua`
  passes 70/70.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261220-181501.zip`). If memory pressure persists, disable
  RetroRuns while testing WarbandMate_Dungeon (both carry the same route data),
  then `/reload` so the fresh `perf:memory` breakdown includes
  `WarbandMate_Dungeon`.

### Authorized RetroRuns data import for Dungeons & Routes

- **Permission**: updated on user confirmation that RetroRuns data use was
  authorized; recorded attribution and the permission exception in `NOTICE.md`
  and `docs/v2/RETRORUNS_BREAKDOWN.md`. RetroRuns route/boss data is no longer
  treated as reference-only.
- **Imported data**: added `addons/WarbandMate_Dungeon/Data.lua` (~895 KB) and
  `DataZh.lua` (~495 KB) containing 174 legacy raids/dungeons: route steps and
  polyline coordinates, map/floor IDs and labels, boss order and IDs, route
  notes/mini notes, solo tips, optional/skip data, LFR wings and achievement
  metadata, plus 4,824 zhCN note/label translations (sanitized for project
  terminology). Boss loot tables remain for the loot/progress phase.
- **Catalog integration**: `Catalog.lua` now merges imported route data by
  journal instance ID: authoritative floors from `maps` and route `when.mapID`,
  imported boss order and metadata, aliases/dungeon encounter ID arrays for
  kill matching, and fallback boss pins from the last route point when the
  client boss-pin API has no pin.
- **Route view**: renders imported polyline segments on the map canvas (current
  step highlighted, other steps dimmed; straight pin fallback when no route
  points exist), shows the current step's localized note/solo tip above the
  map, marks optional bosses, and can resolve the focus floor from route steps.
- **Tests/docs**: extended the dungeon regression test to assert imported
  Molten Core route data, fallback boss pin, floor map and localized note;
  `python scripts\check_v2.py` passes and `lua tests\v2\run.lua` passes 70/70.
- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  (SavedVariables 2026-12-20 02:06:08) showed only `perf:*` diagnostics, no Lua
  errors, `blocked` or `forbidden` entries.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261220-165858.zip`); `/reload` in game to load the data,
  then re-check logs.

### RetroRuns breakdown and new Dungeons & Routes companion (phase 1)

- **Analysis**: added `docs/v2/RETRORUNS_BREAKDOWN.md` decomposing the locally
  installed RetroRuns 3.7.1 feature set (catalog, route map, boss checklist,
  loot/transmog, achievements, skips, navigation handoff, run summary) and
  mapping each capability to WarbandMate constraints and client APIs. No
  RetroRuns code, routes, coordinates, notes or guide data were copied
  (All Rights Reserved).
- **New companion**: `WarbandMate_Dungeon` (`dungeon` module, Gameplay /
  Navigation group, order 60) with localized `Localization.lua`, own
  `WarbandMate_DungeonDB`, two views and auto-generated settings subtab:
  - `dungeon.catalog`: all raids and 5-player dungeons built at runtime from
    Encounter Journal tiers, expansion/type/search filters, boss counts,
    per-character defeated progress, route and entrance actions.
  - `dungeon.route`: instance map canvas using `C_Map.GetMapArtLayers` /
    `GetMapArtLayerTextures` tiled art, floor switcher, numbered boss pins
    from `C_EncounterJournal.GetEncountersOnMap`, ordered route line, current
    target card, previous/next, mark/undo, reset confirmation and entrance
    waypoint navigation with `showInGameNavigation` CVar guard.
- **Tracking feature**: `dungeon.track` (default on) matches
  `ENCOUNTER_END` by dungeon/journal encounter ID with localized-name
  fallback, auto-advances to the next undefeated boss, persists progress per
  character and handles the current instance on entering world/zone changes.
  No MDT, pull packs, enemy forces or Mythic+ dependencies were introduced.
- **Client APIs / guards**: added `WOW-060` (Encounter Journal selection and
  difficulty walking must save/restore state) and `WOW-061` (instance floor
  map resolution, boss-pin ID type, map art tile layout and no player
  position in instances) to `docs/v2/WOW_API_NOTES.md`.
- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  (SavedVariables 2026-12-20 02:06:08) contained only `perf:frame` /
  `perf:memory` / `perf:event` diagnostics and no Lua errors, `blocked` or
  `forbidden` entries.
- **Docs/tests**: updated README/README.zhCN, `ARCHITECTURE.md`,
  `TERMINOLOGY.md` and `scripts/check_v2.py` for the 9th companion; added
  stub fixtures/APIs and a regression test covering catalog build, boss pins,
  floor switching, auto-advance, `ENCOUNTER_END`, reset and entrance
  navigation.
- **Verification**: `python scripts\check_v2.py` passes; `lua tests\v2\run.lua`
  passes 70/70.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261220-132747.zip`); run `/reload` in game, then re-check
  the runtime log and verify the new companion in the Navigation group.

### Entity iconography and Method-style cards/charts

- **Requested**: adopt WoW-style icons for professions, factions, races,
  classes and specializations while keeping text for clarity; reference
  Method-style cards/charts without turning the UI into icon-only controls.
- **Shared icon system**: `UI.Data` now resolves/validates class, race,
  faction and spec icons (`RaceIcon` with `Scourge→undead` aliases and
  validated `raceicon128-*` atlases, `FactionIcon` with fallback textures,
  `SpecIcon` via `GetSpecializationInfoByID`, `IsAtlasAvailable` /
  `NormalizeIcon`). Added host `UI:CreateIcon`, `UI:SetIconTexture`,
  `UI:IconMarkup`, icon-aware `CreateDropdown` items/selected state and
  icon-aware `CreateBadge`.
- **Cards/charts**: Overview class distribution is now a 4-column Method-like
  card grid with 22 px class icons, class-colored short names, counts and
  compact share bars (empty classes dimmed); class matrix headers/race labels
  pair 14–16 px class/race icons with text + full-name tooltips while cells
  keep counts and heatmap colors. Character details use a compact hero card
  (36 px class icon, class-colored name, race/faction/class subtitle, level
  badge) above stored-stat rows.
- **Page integrations**: Characters/Names faction and class filters show
  icons; Name Suggestions detail shows faction/race icons and inline class
  icons in the suggested-class list; Macro Catalog class/spec/race filters and
  usable-by tags show icons; profession scan persists `GetProfessionInfo` icon
  and displays it in profession workspace/rows; `CreateRecipeRow` renders
  resolved recipe icons (also improves Cooking); Archaeology race rows render
  the `GetArchaeologyRaceInfo` texture instead of discarding it. Missing icons
  hide while text stays intact.
- **Floating matrix header**: the Class Matrix now pins its header row
  (`种族` + class icons/names with tooltips) in a fixed header panel above the
  scroll viewport with a hairline divider; only race rows/cells scroll, so
  class columns stay identifiable. Reduced dynamic scroll content height to
  the row grid only.
- **Expansion icons**: added official `GetExpansionDisplayInfo`-driven
  `Data.ExpansionIcon` / `ExpansionLevel` (logo fileID, banner atlas fallback,
  classic..midnight keys and numeric 0..12). Collection expansion filter and
  row meta show expansion icons, Teleport grouped-grid section headers render
  expansion logo icons (`section.icon` support), and Tooltip expansion detail
  lines prefix the official logo markup.
- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  (SavedVariables 2026-12-20 02:06:08) showed only threshold diagnostics
  (`perf:frame`/`perf:memory`/`perf:event`), no Lua errors, `blocked` or
  `forbidden` entries.
- **Docs/tests**: updated `docs/v2/COMPONENTS.md`, `UI_STANDARD.md` and
  `WOW_API_NOTES.md` (`WOW-059`); added regression coverage for icon
  resolution/fallback, dropdown/badge/stat-card rendering, overview class
  cards, matrix icons, character/name detail icons, profession/recipe icons,
  archaeology race icons and macro tags/icons.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua`
  (69/69) pass.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261220-132051.zip`); use `/reload` in game, then re-check
  the runtime log.

### Fix unclickable sub-tabs in merged settings groups

- **Reported issue**: after merging tabs into groups, some tab clicks had no
  effect.
- **Root cause**: the merged group's sub-tab callback called nonexistent
  `UI:GetModule(UI.activeTab)` instead of `ns.Registry:GetModule(...)`, so
  clicking any sub-tab inside merged groups (gear views/settings,
  teleport/waypoint views/settings, loot/vendor views/settings) raised an
  error before showing the page.
- **Fix**: resolve the active module through `ns.Registry:GetModule`; added
  regression tests that actually click grouped sub-tab buttons for gear,
  navigation and loot/vendor and assert active module + shown subtab.
- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 8 -Full`
  (SavedVariables 2026-12-20 00:11:49) showed no Lua errors, `blocked` or
  `forbidden` entries.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua`
  (67/67) pass.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261220-001426.zip`); use `/reload` in game.

### Merge Interface/Gameplay tabs into simplified official-style groups

- **Reported issue**: Interface and Gameplay had too many scattered top tabs;
  many pages contained only 3-4 settings yet occupied a whole page. Tabs should
  follow official-style classification with simplified names and grouped
  settings inside one tab, without bringing back page-title sibling tabs.
- **Grouped navigation**: Interface now has 6 simplified tabs (提示信息 /
  动作条 / 单位与姓名板 / 背包与物品 / 地图 / 画面与界面) and Gameplay has 3
  (拾取与商人 / 自动交互 / 导航); sparse categories still use one tab per
  module. Page headers keep only title, description and reset/reload actions.
- **Merged settings pages**: `Settings:RenderModules` combines config-only
  module settings into one scroll with module section headers and existing
  feature-group headers (no per-module sub-tabs). Groups with views (背包与物品,
  拾取与商人, 导航) merge their views into the group page's normal sub-tab bar
  plus one merged `设置` sub-tab. Group reset resets all member modules.
- **Compatibility**: module ids, `/wm <id>` commands, storage slices, view
  modules, search deep links and settings highlighting remain per module;
  `UI:OpenTab(moduleId)` opens its group page and appropriate view/settings
  sub-tab, `UI:OpenSettings(moduleId)` highlights the module's controls.
- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 6 -Full`
  (SavedVariables 2026-12-19 23:45:51) showed no Lua errors, `blocked` or
  `forbidden` entries.
- **Docs/tests**: updated `UI_STANDARD.md`, `CONTRACT.md`, `TERMINOLOGY.md`,
  `ARCHITECTURE.md`; tests verify group tabs, label fit, shared panels/settings
  controllers, merged control indices, view contexts and no header tabs.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua`
  (67/67) pass.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-235903.zip`); use `/reload` in game.

### Trim Vendor module to automation, restock list and settings

- **Reported request**: Loot & Vendor should be automation-focused; remove the
  manual Merchant function (repair gear, sell gray items), remove the Junk
  Items feature/view; keep Restock List, Vendor settings, Recent Loot and Loot
  settings.
- **Vendor cleanup**: removed views `vendor.merchant` and `vendor.junk`,
  features `vendor.repair` and `vendor.sellPoor`, manual repair/sell service
  methods (`RepairAll`, `SellJunk`, `GetJunkCount`, `GetJunkItems`) and their
  commands/helpers. Vendor now exposes only the `补货清单` view plus automatic
  `设置` subtab; `vendor.autoRestock` and `vendor.alerts` settings remain.
  `/wm vendor` now opens the restock list; `/wm vendor restock ...` unchanged.
  Loot module (recent loot + settings) is unchanged.
- **Docs/tests**: updated `ARCHITECTURE.md`; tests now assert removed
  features/views/service methods are gone while restock, auto-restock, alerts,
  Auctionator export and loot views/settings still work.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua`
  (67/67) pass.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-234524.zip`); use `/reload` in game.

### Flatten settings navigation: one top tab per module, no page-title tabs

- **Reported issue**: sibling page tabs/switchers added after the page title
  (`小地图 | 世界地图`, `传送 | 路径点`) felt unfriendly; settings pages should
  be organized directly.
- **Navigation cleanup**: every module now gets one top tab in its category
  (including dense `interface` / `gameplay` categories); removed semantic
  page-group bundling (`CATEGORY_GROUPS`), the page-header sibling switcher
  buttons, group memory and `SelectGroup`. Page headers keep only title,
  description and right-side reset/reload actions.
- **Docs/tests**: updated `UI_STANDARD.md`, `CONTRACT.md`, `TERMINOLOGY.md`,
  `ARCHITECTURE.md` and `WOW_API_NOTES.md` (`WOW-045`); tests verify flat
  module tabs, label fit, no `_groupSwitchButtons`, direct tab switching and
  flat search paths.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua`
  (67/67) pass.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-234300.zip`); use `/reload` in game.

### Brighten beam and restore quest atlas icons

- **Reported issue**: beam should be a bit brighter; user clarified that the
  yellow question mark is the completed-quest icon and must not be changed.
- **Beam**: raised layer alphas to 0.36/0.30/0.18 (128/80/30 px), keeping the
  corrected top-alpha-0 texture and vertex-alpha pulses.
- **Icons (`WOW-058`)**: reverted the forced marker-pin override; valid atlas
  icons render via `SetAtlas` again (including
  `UI-QuestPoi-QuestBangTurnIn` question mark for completed quests,
  `Quest-In-Progress-Icon-yellow`, `Navigation-Tombstone-Icon`, world quests
  and vignettes). Only an invalid/missing atlas (GetAtlasInfo fails or returns
  non-table / non-positive size) falls back to the shipped marker texture.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua`
  (67/67) pass; updated `docs/v2/COMPONENTS.md` and
  `docs/v2/WOW_API_NOTES.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-233452.zip`); use `/reload` in game.

### Fix pulse alpha override and vignette question-mark icon fallback

- **Why the last tuning didn't change the picture (`WOW-055`)**: `OnUpdate`
  called `Texture:SetAlpha(0.88..1.0)` on the flare, halos, wisps and sparks,
  which overrides their `SetVertexColor` alpha in the client; all configured
  low alphas were ignored and those layers stayed near full opacity. Pulses
  now modulate `SetVertexColor(r,g,b, baseAlpha * fade)` directly and never
  call `SetAlpha`. Beam lowered to 128/80/30 px @ 0.26/0.22/0.13, wisps to
  32/18 px @ 0.14/0.09; flare/halo/plate values stay at the toned-down budget.
- **Question-mark center icon (`WOW-056`)**: `vignetteID == 0` was treated as
  a real vignette and `VignetteKill` atlas / failed `GetAtlasInfo` calls could
  render `?`; now vignette only when `>0` and uses the shipped
  `waypoint_marker.tga`, and atlas validation requires a table with positive
  width/height or falls back to the shipped marker texture.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua`
  (67/67) pass; updated `docs/v2/COMPONENTS.md` and
  `docs/v2/WOW_API_NOTES.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-230843.zip`); use `/reload` in game.

### Tone down beam, moving wisps and diamond glow spread

- **Reported issues**: beam became too solid/bright on bright backgrounds,
  the moving wisps were too opaque (large bright blob), and the diamond glow
  spread too far / was too strong.
- **Fixes (`WOW-054`)**: beam layers lowered to 128/80/30 px
  @ 0.32/0.27/0.16 and base flare to 78x36 @ 0.07; moving wisps reduced to
  32/18 px @ 0.08/0.05; `waypoint_plate.tga` regenerated with a shorter outer
  bloom (rim sigma 0.024, outer sigma 0.04, outer alpha 26) and shown at 0.32;
  diamond halos shortened/faded to 52/34 px @ 0.03/0.04.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua`
  (67/67) pass; updated `docs/v2/COMPONENTS.md` and
  `docs/v2/WOW_API_NOTES.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-224213.zip`); use `/reload` in game.

### Blend moving light points into the waypoint beam

- **Reported issue**: moving light points read as two detached bright white
  orbs above the beam instead of being integrated with the pillar.
- **Fix (`WOW-053`)**: swapped the hard-centered `waypoint_glow.tga` dots for
  wide soft `waypoint_flare.tga` warm wisps tinted with the beam color
  (40/24 px @ 0.18/0.12, no white core); travel is limited to the visible
  pillar section (`12..372 px`) over 4.2 s with a `sin^1.6` fade to 0 at both
  ends. Beam, flare, diamond, icon and footer remain unchanged.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua`
  (67/67) pass; updated `docs/v2/COMPONENTS.md` and
  `docs/v2/WOW_API_NOTES.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-222211.zip`); use `/reload` in game.

### Strengthen waypoint beam visibility

- **Reported issue**: after restoring the marker icon and moving light dots,
  the user reported everything else was fine but the beam was still too faint.
- **Beam (`WOW-052`)**: regenerated `waypoint_beam.tga`/`waypoint_core.tga`
  with a gentler vertical falloff (`t^1.15`/`t^1.25`, still alpha 0 at top and
  brightest at bottom); beam layers strengthened to 132/84/32 px
  @ 0.44/0.38/0.24. Flare, diamond, marker icon, moving dots and footer
  unchanged.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua`
  (67/67) pass; updated `docs/v2/COMPONENTS.md` and
  `docs/v2/WOW_API_NOTES.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-220649.zip`); use `/reload` in game.

### Restore waypoint marker icon and moving light points, strengthen beam

- **Reported issues**: latest screenshot showed the diamond marker with no
  center icon, no moving light points, and a beam that was too weak; diamond
  rim/footer were fine.
- **Icon (`WOW-051`)**: `iconImage` had been moved to the `HIGHLIGHT` texture
  layer, which did not render on this plain marker frame; moved it back to the
  last-created `OVERLAY` layer so the shipped `waypoint_marker.tga` / context
  atlas draws above the dark diamond.
- **Moving dots + beam**: restored `beamFX`/`beamPulse` (22 px @ 0.60) and
  `beamSpark` (11 px @ 0.42) using `waypoint_glow.tga` with upward motion and
  beam color tinting; strengthened the corrected soft beam to
  124/76/30 px @ 0.30/0.26/0.16 while retaining top alpha 0 orientation.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua`
  (67/67) pass; updated `docs/v2/COMPONENTS.md` and
  `docs/v2/WOW_API_NOTES.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-215245.zip`); use `/reload` in game.

### Soften waypoint beam and preserve active scenario-task tracking on login

- **Reported issues**: first screenshot showed a hard thin vertical line with
  two isolated bright orbs; the follow-up screenshot showed a wide pink-white
  curtain with a hard rectangular top edge (`WOW-050`). The TGA generator used
  the wrong vertical orientation for bottom-up TGAs, putting bright alpha at
  the top edge, and the widened layers were too strong on bright backgrounds.
  Map scenario tasks could also lose tracking because entering the world
  applied the saved waypoint over the active supertracked scenario task.
- **Beam (`WOW-048`, `WOW-050`)**: fixed bottom-up TGA generation so
  `waypoint_beam.tga`/`waypoint_core.tga` have alpha 0 on the top row and
  brightest at the bottom; layers now use 110/68/24 px @ 0.18/0.16/0.08, base
  flare 90x42 @ 0.10, icon halos 64/40 px @ 0.05/0.06 and plate @ 0.42.
  Removed `beamFX`, `beamPulse` and `beamSpark` orb layers (and tint/update
  code) so the beam is a clean soft column; `OnUpdate` still pulses flare/halo.
- **Scenario tracking (`WOW-049`)**: `ApplyTrackedPin` now checks priority
  supertracking type, supertracked quest ID and `GetSuperTrackedContent`; if
  a scenario task / world quest / map pin is active it skips setting the saved
  waypoint (`false, "supertracked"`) so `PLAYER_ENTERING_WORLD` cannot replace
  the user's map tracking.
- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  (SavedVariables 2026-12-19 21:24:28) showed no Lua errors, `blocked` or
  `forbidden` entries.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua`
  (67/67) pass; updated `docs/v2/COMPONENTS.md` and
  `docs/v2/WOW_API_NOTES.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-214747.zip`); use `/reload` in game.

### Keep waypoint diamond readable at long range and replace missing icon fallback

- **Reported issue**: at 4413 yd the marker base rendered as a saturated white
  bloom that completely hid the diamond, with a `?` icon in the center.
- **Glow budget**: beam layers lowered to 160/96/40 px @ 0.16/0.20/0.28,
  base bloom to 96x46 @ 0.16 at the `+21` anchor, moving dots to
  0.55/0.40, and icon halos to 76/52 px @ 0.10/0.12.
- **Diamond visibility (`WOW-047`)**: icon halos moved to the `BACKGROUND`
  draw layer so the opaque dark diamond fill always renders above them;
  regenerated `waypoint_plate.tga` with alpha 0 across the interior and all
  edges (beveled rim only) and display it at 40 px @ 0.50 on the `OVERLAY`
  layer; icon image moved to `HIGHLIGHT`.
- **Default icon**: added shipped 64x64 `media/waypoint_marker.tga` (map pin)
  and use it as the default context icon and invalid-atlas fallback instead
  of an external icon path that could render as a question mark.
- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  (SavedVariables 2026-12-19 20:18:05) showed no Lua errors, `blocked` or
  `forbidden` entries.
- **Verification**: `python scripts\check_v2.py` and `lua tests\v2\run.lua`
  (67/67) pass, with regression assertions for plate transparency/rim, icon
  draw layers, shipped default texture and new glow sizes/alphas. Updated
  `docs/v2/COMPONENTS.md` and `docs/v2/WOW_API_NOTES.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-202210.zip`); use `/reload` in game.

### Widen waypoint beam and fix diamond halo size/position

- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  (SavedVariables 2026-12-19 18:04:32) showed only `perf:memory` /
  `perf:event` diagnostics threshold entries with no Lua errors, `blocked` or
  `forbidden` entries.
- **Beam width**: widened the layered additive pillar from 104/60/30 px
  @ 0.22/0.16/0.38 to 160/96/40 px @ 0.22/0.26/0.36, keeping the smooth
  upward fade and 500 px height / `-25` bottom offset; the core stays
  translucent so the wider pillar does not bloom back into white.
- **Diamond glow**: regenerated `waypoint_flare.tga` as a 128x128 circular
  soft-glow with alpha falling smoothly to exactly 0 on every edge (the old
  texture had nonzero alpha at the left/right edges, which rendered with
  `ADD` as a hard rectangular patch). The beam bloom is now 104x56 instead of
  118x62 and centered 21 px above the beam bottom (marker y = -4) instead of
  17 px below the diamond into the footer text; the centered diamond halo
  layers are 88/64 px @ 0.18/0.23.
- **Verification**: `python scripts\check_v2.py` passes (67 Lua files) and
  `lua tests\v2\run.lua` reports 67/67 passed, including assertions for the
  new beam/flare/halo dimensions, bloom anchor, and zero-alpha flare edges.
  Recorded as `WOW-046` in `docs/v2/WOW_API_NOTES.md` and updated
  `docs/v2/COMPONENTS.md`.
- **Deployment**: deployed with `tools\deploy.ps1`, backup
  `backups\AddOns-20261219-181809.zip`; use `/reload` in game and verify the
  wider pillar and centered diamond halo.

### Fix remaining memory sawtooth and ADDON_LOADED perf log entries

- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 60 -Full`
  (SavedVariables 2026-12-19 18:04:32) now had only 5 entries: four
  `perf:memory` growth entries (`luaKB=184–196MB`, `deltaKB=49–59MB`,
  `addonKB=20–34MB`) from the GC sawtooth re-lowering `memoryBaselineKB`, and
  `perf:event ADDON_LOADED gearlv.itemOverlay handlerMs=20.45` when
  `Blizzard_AuctionHouseUI` loaded. No Lua errors, `blocked`/`forbidden`
  entries, list/collection/build/slice logs (previous fixes worked; addon
  memory dropped to ~34MB total).
- **Memory diagnostics (`WOW-043`)**: `memoryBaselineKB` is now high-water only
  (not lowered when GC dips), rebased only after a logged growth breach;
  default growth threshold raised to 96MB while absolute 256MB keeps the 8MB
  re-arm.
- **`gearlv.itemOverlay` (`WOW-044`)**: `ADDON_LOADED` no longer synchronously
  runs `SyncItemOverlay`/full `RefreshNativeOverlay`; matching Blizzard addons
  map to scoped categories (`auction`/`bank`/`other`/`flyout`/`bag`) and defer
  through `RequestRefresh(categories)` (0.2s debounce).
- **Verification**: `python scripts\check_v2.py` passes (67 Lua files) and
  `lua tests\v2\run.lua` reports 67/67 passed; updated
  `docs/v2/ARCHITECTURE.md` and `docs/v2/WOW_API_NOTES.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-181607.zip`); use `/reload` and re-check the log.

### Restore grouped page header switchers (Waypoint page access)

- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  (SavedVariables 2026-12-19 18:04:32) showed only `perf:memory` /
  `perf:event` diagnostics threshold entries with no Lua errors, `blocked` or
  `forbidden` entries.
- **Navigation group / Waypoint page hidden**: `UI:AddPageHeader` created the
  right-side header toolbar via a single TOPRIGHT point and `SetHeight(22)`
  without setting width, leaving its width at `0`. In the live client the
  child buttons anchored to the toolbar's RIGHT edge (the grouped page
  sibling switcher `传送`/`路径点`, plus conditional reload/reset actions) did
  not render, so clicking `导航` only showed `传送` and the `路径点` page was
  unreachable. The toolbar now gets an explicit header-sized rect
  (`SetSize(headerWidth, height)`), restoring the sibling switchers in all
  grouped pages and the conditional header actions.
- **Verification**: `python scripts\check_v2.py` passes (67 Lua files) and
  `lua tests\v2\run.lua` reports 67/67 passed, including assertions that the
  header toolbar has non-zero header-sized width and that navigation
  `传送`/`路径点` switcher buttons are shown. Recorded as `WOW-045` in
  `docs/v2/WOW_API_NOTES.md` (also repaired the encoding of `WOW-043`/`WOW-044`).
- **Deployment**: deployed with `tools\deploy.ps1`, backup
  `backups\AddOns-20261219-180938.zip`; use `/reload` in game and verify the
  `导航` page header shows `传送`/`路径点` switcher buttons.

### Fix collection catalog loading, transmog metadata and overview target layout

- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  (SavedVariables 2026-12-19 17:16:31) showed only diagnostics
  `perf:memory`/`perf:frame` entries with no Lua errors, `blocked` or
  `forbidden` entries.
- **Catalog stuck on “Reading collection data…”**: `UI:CreateList` in
  `virtual = true` mode called `scroll:SetScript("OnScroll", ...)`, but
  `ScrollFrame` has no `OnScroll` handler in the retail client (valid handlers
  include `OnVerticalScroll` / `OnHorizontalScroll` / `OnScrollRangeChanged`).
  The client raised `bad argument #2 to 'SetScript' (Usage:
  self:SetScript("scriptType", [function]))` during `CreateCatalog`, leaving
  only the filter bar + default empty label and a hidden red “构建页面失败” error
  behind the controls. Virtual lists now bind `OnVerticalScroll`, so the
  catalog finishes loading and rebinds pooled rows while scrolling.
- **Transmog names/icons/tooltips**: appearance source metadata was read only
  from `GetAppearanceSources` fields; sources without usable
  `itemID`/`name`/`icon` produced `幻化 #<visualID>` rows, question-mark icons
  and a “未知物品” icon tooltip. Representative sources are now hydrated via
  `GetAppearanceSourceInfo(sourceID)` (parsing `itemLink` for item ID/name and
  reading `icon`/`sourceType`/`isCollected`), with `GetSourceItemID` /
  `C_Transmog.GetItemIDForSource` fallbacks; `Data.Item` accepts numeric
  `itemTexture` fileIDs, and `Data.Transmog(0, extra)` keeps the supplied
  name/icon instead of falling back to “未知物品”.
- **Overview target count / catalog clear button**: the “我的目标” count label
  (`x = -108`) overlapped the 100px “随机未收集” button, clipping the count to
  “1 个目…”; moved to `x = -128`. The catalog “×” clear button was only 22px
  wide with 10px label insets, clipping its glyph; widened to 30px.
- **Verification**: `python scripts\check_v2.py` passes (67 Lua files) and
  `lua tests\v2\run.lua` reports 67/67 passed, including strict `SetText`
  string validation, virtual-list `OnVerticalScroll` binding, minimal-source
  transmog hydration, numeric icon fileID and overview target layout checks.
  Updated `docs/v2/WOW_API_NOTES.md` (`WOW-043`, `WOW-044`) and
  `docs/v2/COMPONENTS.md`.
- **Deployment**: deployed with `tools\deploy.ps1`, backup
  `backups\AddOns-20261219-180212.zip`; use `/reload` in game and re-check the
  runtime log after SavedVariables flushes.

### Fix collection/inventory perf log jank, memory and virtualized lists

- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 40 -Full`
  (SavedVariables 17:16:31) captured new perf entries: `perf:list`
  `inventory.search` 1161 rows `virtual=false` taking 66–322 ms,
  `collection.recent` 200 rows `virtual=false` 59 ms, `perf:collection.build`
  20.3 s / `maxSliceMs=1648.6` on 41,587 transmog entries,
  `perf:collection.slice` snapshot 226 ms and addon memory 118 MB
  (`perf:memory addonKB=141084`). No Lua errors or `blocked` entries.
- **Virtual lists**: switched `inventory.search`, `collection.recent` and
  `collection.targets` to `virtual = true` (`overscan` 4/3/3), fixing the
  multi-hundred-ms `SetData` spikes and pooled-row memory.
- **Collection memory/build (`WOW-042`)**: removed retained per-entry
  `searchBlob` strings and derived search labels through cached tables; trimmed
  empty entry fields and duplicate fields (`sourceType`/`expansionOrder`);
  capped item metadata/expansion caches at 4096 and cleared item caches after
  each build; replaced result-table `Pcall`/temporary source tables with
  fixed-return `pcall` helpers; added fast paths in `CleanText`/`ToNumber`;
  transmog entries now check the slice budget every entry and yield every 8.
- **Snapshot slices**: v2 ID encoding uses chunked encounter-order absolute IDs
  (512 per chunk with yields) while still decoding legacy delta strings; both
  snapshot encode/decode and loops check the per-frame slice budget. Background
  full-build total threshold raised to 15 s while the 25 ms slice threshold
  stays strict.
- **Verification**: `python scripts\check_v2.py` passes (67 Lua files) and
  `lua tests\v2\run.lua` reports 67/67 passed; updated
  `docs/v2/ARCHITECTURE.md`, `docs/v2/COMPONENTS.md` and
  `docs/v2/WOW_API_NOTES.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-174850.zip`); use `/reload` in game and re-check the
  log after SavedVariables flush.

### Fix macro catalog row overlap and stacked macro details

- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  (SavedVariables 2026-12-19 16:54:42) showed only diagnostics
  `perf:memory`/`perf:frame` threshold entries, with no Lua errors,
  `blocked` or `forbidden` entries.
- **Macro catalog rows**: two-line list rows used a 30 px pitch with the name
  at -3 and summary at -16, so Chinese name/description glyphs touched and read
  as overlapping. Rows now use `Style.sizes.rowPitchDouble` (46 px) with the
  name at -7 and summary at -25, and the summary shows the localized category +
  macro description instead of a noisy raw command preview.
- **Macro catalog detail panel**: fixed y offsets (-58/-78 body, -148/-168
  usable-by, -206/-226 notes, -270/-290 macro name) assumed a four-line macro
  body; a six-line burst macro overflowed into and overlapped "适用范围",
  "备注" and the macro name. Detail content now scrolls above the pinned
  Copy/Create footer and stacks title, description, body, usable-by, notes and
  macro name using measured label heights (`GetStringHeight` with
  `EstimateTextLines`/explicit newline fallback); the macro body sits in a
  dynamic inset box and long `/run` command lines wrap and expand it.
- **Macro list tab**: two-line rows use the same 46 px pitch and -7/-25 label
  offsets so names and body previews no longer crowd each other.
- **Verification**: `python scripts\check_v2.py` passes (67 Lua files) and
  `lua tests\v2\run.lua` reports 67/67 passed, including a regression test
  covering macro catalog/macro list row spacing, multiline detail stacking
  and long wrapped commands.
- **Deployment**: deployed with `tools\deploy.ps1`, backup
  `backups\AddOns-20261219-172015.zip`; use `/reload` in game.

### Stop diagnostics log spam and clean legacy perf entries

- **Log findings**: latest log showed repeated `perf:memory luaKB=175–196MB
  deltaKB=50–71MB` entries every minute (cooldown 60s, ring filling with
  `suppressed` counts) plus `perf:frame` 121–159ms hitches whose last addon
  handler was only 0.0–2.2ms, and old `perf:*` entries from before `perfLog`
  split still mixed into `errors`.
- **Memory diagnostics**: growth baseline now rebases to current Lua heap after
  a logged growth breach and follows a lower floor; absolute 256MB threshold
  logs once per crossing with an 8MB re-arm margin.
- **Frame diagnostics**: 100–500ms frame hitches only log when a recent addon
  event/timer used >=5ms in the last second; >=500ms frames always log and
  include `workMs`.
- **Legacy cleanup (`WOW-041`)**: `Storage:Init` removes `perf:*` entries from
  `errors` and performs a one-time `diagnosticsLogVersion = 2` migration that
  clears noisy persisted `perfLog` entries from older builds.
- **Verification**: `python scripts\check_v2.py` passes (67 Lua files) and
  `lua tests\v2\run.lua` reports 66/66 passed; updated
  `docs/v2/ARCHITECTURE.md` and `docs/v2/WOW_API_NOTES.md`.
- **Deployment**: deployed via `tools\deploy.ps1` (backup
  `backups\AddOns-20261219-171623.zip`); use `/reload` in game, then re-check
  `tools\Get-WarbandMateLog.ps1` after SavedVariables flush.

### Fix over-bright waypoint beam, marker icon fallback and emblem corners

- **Screenshot fixes**: the previous waypoint beacon layered 132/74/54 px
  additive layers at 0.58/0.42/0.78 plus a full-height non-fading `REPEAT`
  wave at 0.78 and a 156×88 flare at 0.82, which saturated to a white column
  with a hard top edge and visible rectangular boundaries. The marker now
  uses only upward-fading `waypoint_beam.tga`/`waypoint_core.tga` layers:
  104/60 px @ 0.22/0.16 and 30 px core @ 0.38, a 118×62 base flare @ 0.32,
  76/56 px icon halos @ 0.18/0.24 and a 34 px diamond plate @ 0.62; the
  non-fading wave layer and unused `waypoint_wave.tga` were removed.
- **Marker context icon**: default context icon now uses the built-in
  `Interface\Icons\INV_Misc_Map_01` texture at 20 px instead of an atlas that
  can render the missing-icon question mark; atlas paths are validated with
  `C_Texture.GetAtlasInfo` and fall back to the map texture when absent.
- **Emblem corners**: restored the four solid gold right-angle corner tabs on
  `icon_minimap.tga` and `icon_portrait.tga` (64×64 / 128×128 32-bit TGA) so
  the complete medallion renders inside the circular minimap mask and
  portrait mask.
- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  (SavedVariables 2026-12-19 16:54:42) showed only diagnostics
  `perf:memory`/`perf:frame` threshold entries with no Lua errors, `blocked`
  or `forbidden` entries from the installed v2.0.0 build.
- **Verification**: `python scripts\check_v2.py` passes (67 Lua files) and
  `lua tests\v2\run.lua` reports 66/66 passed; updated `docs/v2/COMPONENTS.md`
  and `docs/v2/WOW_API_NOTES.md` (`WOW-040`).
- **Deployment**: deployed via `tools\deploy.ps1` with backup
  `backups\AddOns-20261219-170922.zip`; use `/reload` in game.

### Eliminate bag-open stutter from item-level overlay

- **Root cause**: opening bags triggered `ContainerFrame` `OnShow`,
  `BAG_UPDATE_DELAYED`, and many `SetItemButtonQuality/Texture/Count` hooks;
  `UI/ItemLevel.lua` scheduled a full `RefreshNativeOverlay()` every 50 ms,
  and `BagSkin:Apply()` scanned all bag frames/buttons even while disabled.
- **Fixes**: button hooks enqueue only changed buttons, drained in a
  3 ms/frame queue (`ScheduleButtonQueue`); container hooks schedule
  category-scoped refreshes with a 0.2 s coalesced timer; non-force category
  refreshes only process dirty buttons; `BagSkin:Apply()` returns immediately
  when disabled with no leftover state.
- **Verification**: `python scripts\check_v2.py` passes (67 files) and
  `lua tests\v2\run.lua` reports 66/66 passed; deployed with backup
  `backups\AddOns-20261219-163018.zip`.

### Rebuild waypoint beam from pre-refactor layered beacon effect

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`;
  SavedVariables was `2026-12-19 16:00:15` showing only threshold performance
  entries from the diagnostics build and historical `blocked` records, with no
  Lua errors from the marker.
- **Legacy reference**: inspected `legacy/addons/WarbandMate_Waypoint` (1.0.x,
  before the v2 rewrite): wide feathered `beam_glow` fading strongly upward,
  narrow `beam_core`, seamless vertical-scrolling `beam_wave` streak texture
  (`REPEAT` + moving V texcoord), elliptical `beam_flare` ground bloom and a
  beveled `beacon_plate` diamond rim. Rebuilt equivalent effects with freshly
  generated TGA textures inspired by those profiles (no copied assets).
- **Beam layers (`WOW-039`)**: generated `waypoint_beam.tga` (128×512 wide
  feathered glow, bright base fading upward), `waypoint_core.tga` (64×512
  narrow warm core), `waypoint_wave.tga` (64×512 seamless tileable upward
  shimmer streaks), `waypoint_flare.tga` (128×128 elliptical bloom) and
  `waypoint_plate.tga` (128×128 beveled diamond rim); removed the temporary
  `waypoint_diamond_glow.tga`. Marker uses 132/74 px glow/outer layers
  @ 0.58/0.42 plus 54 px core @ 0.78, vertically scrolling 64 px wave layer
  @ 0.78 with `CLAMP`/`REPEAT`, 156×88 base flare @ 0.82, two 24/12 px round
  moving dots @ 1.0/0.82, 92/70 px flare halos @ 0.36/0.50 and 40 px additive
  beveled diamond plate @ 0.95; `SetBeamColor` recolors every layer.
- **Tests/docs**: updated waypoint visual regression for the five generated
  textures, layer widths/alphas, REPEAT wave and scrolling texcoord, flare,
  plate and color tinting; updated `docs/v2/COMPONENTS.md` and
  `docs/v2/WOW_API_NOTES.md` (`WOW-039`). `python scripts\check_v2.py` passes
  67 Lua files and `lua tests\v2\run.lua` reports 66/66 passed.
- **Deployment**: deployed via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-162716.zip`. Use `/reload` and verify the upward-fading layered beam,
  scrolling shimmer/points and beveled diamond ground glow.

### Fix P0-P3 performance hotspots and harden diagnostics

- **Runtime log check**: read `2026-12-19 16:00:15` log (22 `perf:*`
  entries) and fixed the captured P0–P3 issues.
- **P0 `gearlv.itemOverlay`**: debounce refresh events (0.2 s coalesced flush),
  scope native refresh by category (`bag`/`bank`/`merchant`/`other`/`auction`/
  `flyout`), update only matching buttons on `ITEM_DATA_LOAD_RESULT`, and cache
  normalized button categories in `UI/ItemLevel.lua`.
- **P0 `actionbars.shortHotkeys`**: cache shortened keybind strings and debounce
  `ACTIONBAR_SLOT_CHANGED` / `PLAYER_ENTERING_WORLD` / `PLAYER_REGEN_ENABLED`
  refreshes (0.1 s) while keeping `UPDATE_BINDINGS` immediate.
- **P1 diagnostics**: perf entries now live in a separate
  `WandbandMateDB.perfLog` ring (50 entries) so `errors` is not evicted;
  `tools\Get-WarbandMateLog.ps1` merges both logs; `/wm perf log|clear` added;
  frame spikes get a 10 s login/enter-world grace period; memory thresholds use
  Lua heap 256 MB / growth 48 MB and add per-addon memory breakdown.
- **P2 collection**: auto-build delayed 2 s → 15 s; loops check a 3.5 ms slice
  budget; snapshot encoding/decoding moved into the build coroutine in chunks
  (no single 51 ms frame), drops the entryByID map and decodes old known IDs
  only on version change; `EncodeIDs` fast-paths sorted IDs.
- **P2 transmog fix**: `GetCategoryAppearances` returns info objects
  (`visualID`/`isCollected`), `GetAllAppearanceSources` returns
  `itemModifiedAppearanceIDs`; handle both via `GetAppearanceSources` /
  `GetAppearanceSourceInfo` and support `Enum.TransmogSource` too.
- **P3 tests/docs**: updated collection stub fixtures to retail transmog shape,
  added debounced slot-change coverage and diagnostics separate-log assertions;
  documented `WOW-036` and `WOW-037`.

### Remove extra square frame from pinpoint mode

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`;
  SavedVariables was `2026-12-19 15:55:54` with only the previously triaged
  historical `blocked` entries (WindowMove handle guard and window/scroll
  combat deferral); no new v2 Lua errors.
- **Pinpoint mode cleanup**: removed the 60×60 square focus border from the
  waypoint marker's pinpoint mode; below `pinpointDistance` the beam still
  hides and the diamond icon with name/distance/detail line remains, but no
  extra square frame is drawn. Removed the obsolete `pinpointStyle` option
  and `SetPinpointStyle`/`SetPinpointShown` component APIs.
- **Tests/docs**: removed square-frame assertions/style switching tests and
  added regression checks that no extra pinpoint frame is created; updated
  `docs/v2/COMPONENTS.md`. `python scripts\check_v2.py` passes 67 Lua files and
  `lua tests\v2\run.lua` reports 66/66 passed.
- **Deployment**: deployed via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-155930.zip`. Use `/reload` and verify close-range marker shows only the
  diamond icon and text without the square border.

### Soften waypoint beam column and fix collection catalog startup

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 30 -Full`;
  SavedVariables was `2026-12-19 15:47:16` and only contained the historical
  `blocked` entries (WindowMove handle guard and window/scroll combat deferral);
  no new logged v2 Lua errors. The catalog page's red `SetText` message is
  surfaced by the host page `pcall` error label rather than the error log.
- **Collection catalog fix (`WOW-038`)**: wrapped dynamic text writes in
  `Modules/Collection.lua` with a safe `TextValue` string coercion helper and
  hardened the shared dropdown/badge `SetText` wrappers, so building-state
  progress text and saved/API values cannot trigger
  `bad argument #2 to 'SetText' (Usage: self:SetText([string]))` and abort page
  creation.
- **Collection settings hint removed**: deleted the `数据` info hint block
  (`Collection data is read directly...`) from the collection settings
  controls; refresh/clear buttons remain.
- **Waypoint beam redesign (`WOW-037`)**: replaced the tapered spire texture
  with a full-width soft light-column TGA (feathered sides, smooth dissolving
  top, slight base fade) so it reads as a glowing pillar instead of a sharp
  horn. Widened/brightened layers to 150/86/34 px @ 0.22/0.42/0.78; icon halos
  to 96/72 px @ 0.28/0.40; reduced diamond border/fill to 26/24 px and context
  icon to 28 px.
- **Tests/docs**: updated waypoint visual assertions and collection view
  checks; updated `docs/v2/COMPONENTS.md` and `docs/v2/WOW_API_NOTES.md`
  (`WOW-037`, `WOW-038`). `python scripts\check_v2.py` passes 67 Lua files and
  `lua tests\v2\run.lua` reports 66/66 passed.
- **Deployment**: deployed mirrored addon files via `tools\deploy.ps1`;
  backup saved as `backups\AddOns-20261219-155703.zip`. Use `/reload` and verify the soft pillar
  beam/halo plus collection catalog filters and settings hint removal.

### Strengthen waypoint glow, add custom glow color and fix distance modes

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`;
  SavedVariables was `2026-12-19 15:25:33` with only the previously triaged
  historical `blocked` entries (WindowMove handle guard, window hide/scroll
  combat deferral) and no new v2 Lua errors.
- **Beam and glow**: widened and brightened the generated spire layers from
  84/52/18 px @ 0.14/0.30/0.55 to 120/72/28 px @ 0.18/0.38/0.68 while keeping
  the 500 px height and `-25` bottom offset; moving points grew to 24/12 px
  @ 0.92/0.68 and icon halos to 76/58 px @ 0.20/0.30.
- **Custom glow color**: added `beamColor` hex input option (default
  `#FFF1B4`, validated `#RRGGBB`/`RRGGBB`) plus `frame:SetBeamColor(value)`,
  recoloring beam layers, moving points and icon halos live.
- **Footer text**: reduced name and distance to 10 px and detail to 9 px
  (compact 32/44 px footer heights, y `0/-12/-24`), matching host small UI text
  instead of the oversized 12 px look.
- **Distance modes (`WOW-036`)**: aligned with WaypointUI thresholds —
  `pinpointDistance` now defaults to 325 yd (range 50-500, old saved 30 yd
  default migrates once to 325) and new `hideDistance` defaults to 25 yd
  (range 1-100). `> pinpointDistance` uses beam waypoint mode; between the
  thresholds uses pinpoint mode (beam hidden, target frame + detail line
  shown); `<= hideDistance` hides the custom marker and restores Blizzard's
  native arrow. `showPinpoint=false` keeps beam mode outside the hide range.
- **Localization**: added English/Chinese labels for the new options and
  repaired the previously corrupted Chinese option and `/way` command strings.
- **Tests/docs**: expanded waypoint regression for beam sizes/alphas, glow
  color apply/invalid fallback, footer font sizes/heights, waypoint/pinpoint/
  hidden transitions, live threshold changes, native arrow restore and legacy
  `30 -> 325` migration; updated `docs/v2/COMPONENTS.md` and
  `docs/v2/WOW_API_NOTES.md` (`WOW-036`). Clean HEAD+changes check passes 64
  Lua static checks and 62/62 runtime tests.
- **Deployment**: mirrored from the clean HEAD+changes worktree via
  `tools\deploy.ps1` (excluding unrelated working-tree edits); backup saved as
  `backups\AddOns-20261219-153603.zip`. Use `/reload` and verify the wider glow, custom color,
  smaller footer, mid-range pinpoint mode (no beam) and <=25 yd hide behavior.

### Add threshold-based in-game performance diagnostics

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 4 -Full`;
  SavedVariables was `2026-12-19 15:25:33` with only the previously triaged
  historical `blocked` entries (old loaded line numbers); no new Lua errors.
  Use `/reload` after deployment and re-check the log for new `perf:*` or
  error entries.
- **New service**: `Core/Diagnostics.lua` (`diagnostics` v1) hooks the host
  event frame `OnUpdate`, `Runtime:DispatchEvent`, feature timer/ticker
  callbacks, `CreateList:SetData` and collection build/query/snapshot paths.
- **Threshold logging**: breaches are written to the existing runtime log as
  `perf:frame`, `perf:event`, `perf:timer`, `perf:list`,
  `perf:collection.slice`, `perf:collection.build`,
  `perf:collection.query`, `perf:snapshot` or `perf:memory` entries; per-key
  60 s cooldown and 30 logs/session cap prevent flooding, with suppressed
  counts appended to the next entry. `ErrorLog` now records `time`,
  `interface` and `inCombat` so `tools\Get-WarbandMateLog.ps1` prints useful
  context for both errors and performance logs.
- **Thresholds**: frame 100 ms (ignore >2 s loading/suspend stalls), event and
  timer 12 ms, list SetData 20 ms or non-virtual list >=300 entries,
  collection slice 25 ms, query 30 ms, snapshot 50 ms, build 5000 ms, Lua heap
  64 MB / growth 24 MB, addon memory 64 MB; `/wm perf [status|reset]` shows or
  resets counters. Logging uses `debugprofilestop`, `collectgarbage("count")`
  and guarded addon memory APIs.
- **Tests/docs**: added `diagnostics logs threshold breaches with cooldown and
  reset`; static checks pass and all 66 runtime tests pass; documented in
  `WOW_API_NOTES.md` (`WOW-035`) and `ARCHITECTURE.md`.

### Show complete emblem inside portrait and minimap circles

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 5 -Full`;
  SavedVariables was `2026-12-19 15:00:43` with only the previously triaged
  historical `blocked` entries and no new Lua errors.
- **Complete emblem in circular contexts**: replaced the cropped portrait view
  and circle-only minimap icon with dedicated pre-composed assets so the full
  emblem (gold circle plus four square corner tabs) is visible inside both
  circles.
  - `addons/WarbandMate/media/icon_portrait.tga` (128?128 32-bit TGA): complete
    emblem scaled to 0.88 and centered at y=59.871 to compensate for the native
    58 px `CircleMask` sitting 2 px above the 62 px portrait texture center;
    leaves ~3.7 px margin inside the portrait circle. `UI/Window.lua` switches
    to this asset with full `0..1` sampling instead of cropping `icon.tga`.
  - `addons/WarbandMate/media/icon_minimap.tga` (64?64 32-bit TGA): rebuilt with
    the complete emblem (27 px gold circle rim, 22 px warm-charcoal interior,
    42.7 px square block exposing four corner tabs at radius 30.2 px, bold 37?23
    px `WM`). `SuiteSetup` raises minimap `iconSize` from 18 to 22 with full
    `0..1` texture coordinates so the complete badge fits inside the circular
    mask and stays legible.
- **Tests/docs**: updated portrait/minimap regressions, `COMPONENTS.md` and
  `WOW_API_NOTES.md` (`WOW-034`). Clean HEAD check passes 64 Lua static checks
  and 62/62 runtime tests.
- **Deployment**: mirrored from clean HEAD+changes staging via
  `tools\deploy.ps1` (excluding unrelated working-tree edits); backup saved as
  `backups\AddOns-20261219-150900.zip`. Use `/reload` to verify the full emblem
  appears centered inside both circles.

### Add Collection catalog module and client API collection service

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 6 -Full`
  before edits and again before finishing; SavedVariables is `2026-12-19
  14:47:52` with only the previously triaged historical `blocked` entries
  (stacks reference line numbers from an older loaded chunk). Current source
  already defers move-handle creation, window hide and scroll mutations during
  combat (`window and scroll mutations defer during combat`, `window move
  creation defers while in combat` tests pass). No new errors are logged; after
  deployment run `/reload` in game and re-check the log.
- **New module**: added `collection` in the `character` category with
  `collection.overview` (overall/category progress, recent acquisitions,
  pinned targets, random missing suggestion) and `collection.catalog` (unified
  mount/pet/toy/transmog list with search, type/expansion/source/status/sort
  filters, target buttons, native preview tooltips), plus automatic settings
  page. Settings feature `collection.history` tracks compact snapshots with
  `includeTransmog` and opt-in `notify`; controls refresh data and clear recent
  history with confirmation.
- **Data service**: added `Core/Collection.lua` (`collection` service v1).
  Reads mounts, pets, toys and transmog appearances directly from client APIs
  with chunked coroutine building (~4ms budget), debounced collection events,
  source-type normalization, appearance-level transmog aggregation, bounded
  pet species probing, delta-encoded known/collected snapshots and up to 200
  recent entries under `WarbandMateDB.data.collection`; first run establishes
  a silent baseline and interface/build changes derive “new this build” IDs.
- **API fixes**: corrected `Data.Toy` to use `C_ToyBox.IsToyOwned` and the real
  `GetToyInfo` signature (`itemQuality` is the 6th return), corrected
  `Data.Mount` and tooltip collection status to read the retail 13-value
  `GetMountInfoByID` result (`isCollected` at field 11 instead of the trailing
  `isSteadyFlight`).
- **Tests/docs**: added collection fixtures/APIs to `tests/v2/stub.lua` and
  catalog/filter/snapshot/target/UI/feature tests to `tests/v2/run.lua`;
  updated `docs/v2/TERMINOLOGY.md`, `docs/v2/ARCHITECTURE.md` and
  `docs/v2/WOW_API_NOTES.md` (`WOW-030`..`WOW-033`). Static checks pass and
  all 64 runtime tests pass.
- **Performance fix (catalog freeze)**: the first catalog build used the
  regular `CreateList`, which creates one row frame per entry; a full
  mount/pet/toy/transmog catalog (thousands of rows) caused a client freeze.
  Added a virtualized mode to `CreateList` (`virtual = true`, pooled visible
  rows + overscan rebound on scroll) and switched `collection.catalog` to it;
  also lowered builder yield intervals for mounts/toys/transmog, precomputed
  name/expansion sort keys, and added the virtual list regression test.
- **Deployment**: mirrored host files to `Interface/AddOns` with
  `tools\deploy.ps1`; use `/reload` in game to load the new module and verify
  the log.

### Center portrait medallion in native mask and minimap button on rim line

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 6 -Full`;
  SavedVariables was `2026-12-19 14:47:52` with only the previously triaged
  historical `blocked` entries and no new Lua errors.
- **Root cause**: the icon textures themselves are pixel-centered, but the
  native 58 px `CircleMask` in `PortraitFrameTemplate` is shifted 2 px upward
  inside the 62 px portrait texture (`0..58` vs `0..62`), so a symmetric crop
  showed the medallion 2 px low; `SuiteSetup` still used a 2 px outward
  `MINIMAP_EDGE_OFFSET`, so the minimap button center sat 2 px outside the rim
  instead of directly on the border line.
- **Fixes**: portrait texture coordinates now use `0.08..0.92` horizontally
  and `0.1071..0.9471` vertically (shifted by `2/62*0.84 = 0.0271` in texture
  space) to align the gold ring concentrically with the circular mask;
  `MINIMAP_EDGE_OFFSET` changed from `2` to `0` so the minimap button center
  sits exactly on the minimap rim. Updated tests and docs
  (`COMPONENTS.md`, `WOW_API_NOTES.md` `WOW-029`).
- **Verification**: clean HEAD tests pass 64 Lua static checks and 62/62
  runtime tests; deployment mirrored from clean staging via `tools\deploy.ps1`
  (excluding unrelated working-tree edits); backup saved as
  `backups\AddOns-20261219-145558.zip`. Use `/reload` to verify both icons are
  centered.

### Replace star-shaped waypoint effects with smooth spire/glow textures

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 8 -Full`
  before edits; SavedVariables was `2026-12-19 14:47:52` with only the
  previously triaged historical `blocked` entries and no new Lua errors.
- **Root cause**: `Interface\Cooldown\star4` is a four-point sparkle texture,
  not a smooth radial glow. Using it for the whole icon halo produced four rays
  around the diamond, cropping its top half for the beam caused a split top, and
  using it for the travelling points created star sparkles instead of light
  dots.
- **Generated textures**: added procedural white-alpha assets
  `addons/WarbandMate/media/waypoint_beam.tga` (64×256, wide feathered base
  tapering continuously to one pointed top) and
  `addons/WarbandMate/media/waypoint_glow.tga` (64×64, round radial soft glow).
- **Beam and light points**: beam now uses full `0..1` texture sampling on
  `waypoint_beam.tga` in three ADD layers (84 px glow @ 0.14, 52 px outer
  @ 0.30, 18 px core @ 0.55; height 500, bottom `-25`), removing half-crop
  forking and reducing close-range overexposure. `beamPulse` (18 px) and
  `beamSpark` (9 px) travel bottom-to-top over 2.8 s using round
  `waypoint_glow.tga`.
- **Icon halo and close-range frame**: icon glow layers (58/46 px) now use the
  round radial texture instead of `star4`; close-range pinpoint frame tightened
  from 72×72/2 px edges to 60×60 with 1 px edges, 12 px corner brackets and 5%
  fill, with gentler alpha pulse (0.72 ± 0.20).
- **Docs/tests**: updated `docs/v2/COMPONENTS.md` and `WOW_API_NOTES.md`
  (`WOW-028`); updated waypoint regressions for new texture paths, full
  sampling, nested beam widths, round moving points, 60 px pinpoint size and
  1 px frame. `python scripts\check_v2.py` passes (64 Lua files) and clean-check
  `lua tests\v2\run.lua` reports 62/62 passed.
- **Deployment**: mirrored from a clean HEAD+changes staging tree via
  `tools\deploy.ps1` (excluding unrelated working-tree edits); backup saved as
  `backups\AddOns-20261219-145241.zip`. Use `/reload` and verify the beam,
  moving light dots and close-range marker.

### Fix portrait scaling and add dedicated 64px minimap icon asset

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 6 -Full`
  before edits; SavedVariables was `2026-12-19 14:37:24` with only the
  previously triaged historical `blocked` entries and no new Lua errors.
- **Window portrait scaling**: after `SetPortraitToAsset` the portrait texture
  now uses `SetTexCoord(0.08, 0.92, 0.08, 0.92)` so the circular gold medallion
  fills the native 62 px `PortraitFrameTemplate` circle instead of floating
  small inside it with a transparent rim (square corner tabs are clipped by the
  circular portrait mask).
- **Dedicated minimap icon**: added `addons/WarbandMate/media/icon_minimap.tga`
  (64×64 32-bit TGA) with a full-bleed gold circle, warm-charcoal interior and
  larger bolder 46×28 px `WM`. `SuiteSetup` passes it to
  `UI:CreateMinimapButton` with `iconTexCoord = { 0, 1, 0, 1 }`; the button
  component now supports `iconTexCoord` / `cropIcon = false` while retaining
  the legacy `0.08..0.92` crop default. This avoids downscaling the detailed
  128 px icon into the 18 px masked minimap button where it looked compressed
  and garbled.
- **Tests/docs**: stub `PortraitFrameTemplate` now exposes a portrait texture;
  added regressions for portrait texcoord, dedicated minimap asset path and
  full `0..1` minimap texcoords. Updated `docs/v2/COMPONENTS.md` and
  `WOW_API_NOTES.md` (`WOW-027`). `python scripts\check_v2.py` passes (64 Lua
  files) and `lua tests\v2\run.lua` reports 62/62 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-144526.zip`. Use `/reload` and verify the window
  portrait and minimap button icon.

### Flat warm-charcoal medallion add-on icon with four corner right angles

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 10 -Full`
  before updating the asset; SavedVariables was `2026-12-19 14:05:57` with only
  the previously triaged historical `blocked` entries and no new Lua errors.
- **Icon redesign**: replaced `addons/WarbandMate/media/icon.tga` with the
  approved 128×128 32-bit BGRA TGA (transparent background, bottom-up rows,
  descriptor `0x08`). Design: flat warm-charcoal `#1A1410` interior circle
  (radius 43.5), solid gold `#E8B85B` medallion circle (radius 50, 6.5 px rim)
  and 84×84 square block behind it so only four small right-angle corners peek
  out with no divider line at the merge; Georgia Bold `WM` monogram in flat
  warm gold `#F3CA78` with `#2B1908` outline fitted to 78×36 px inside the
  inner circle. Same asset feeds TOC `IconTexture`, window portrait and the
  18 px circular-masked minimap button.
- **Docs/tests**: documented the icon geometry in `docs/v2/COMPONENTS.md`;
  `python scripts\check_v2.py` passes (64 Lua files) and `lua tests\v2\run.lua`
  reports 62/62 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-143501.zip`. Use `/reload` to see the new icon in
  the add-on list, main window portrait and minimap button.

### Minimap button moved inward to overlap the minimap border

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 10 -Full`
  before edits; SavedVariables was `2026-12-19 13:11:52` with only the
  previously triaged historical `blocked` entries and no new Lua errors.
- **Position**: reduced `MINIMAP_EDGE_OFFSET` in `SuiteSetup` from `10` to `2`
  so the circular minimap button center sits close to the rim (radius = minimap
  half-size + 2) instead of well outside it. At the default 45° upper-right
  position on the 140 px minimap, the 32 px button now overlaps the rim by about
  14 px (visible 24 px disc by about 10 px) rather than barely touching it.
  Drag angle, square-minimap handling and display/scale updates are unchanged.
- **Tests/docs**: added regression checking button-to-rim distance and
  substantial border overlap; updated `docs/v2/COMPONENTS.md`.
  `python scripts\check_v2.py` passes (64 Lua files) and `lua tests\v2\run.lua`
  reports 62/62 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-134542.zip`. Use `/reload` to verify the upper-right
  minimap button now sits more inward across the minimap border.

### Conditional settings header actions, global reset and top-layer confirm dialogs

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 10 -Full`
  before edits; SavedVariables was `2026-12-19 13:11:52` and only showed the
  previously triaged historical `blocked` entries, with no new Lua errors.
- **Header actions**: moved reload/reset out of the settings scroll footer onto
  the active module page header's right toolbar, alongside any group sibling
  switcher. `重载界面` (`Reload UI`) appears only when `ns.Reload:IsPending()`;
  `恢复默认` (`Reset to Defaults`) appears only when effective module/suite
  settings differ from defaults. Header description width reserves the visible
  toolbar controls and restores space as buttons hide. On views + settings
  modules, these actions are shown only on the `设置` subtab.
- **Default-state detection**: added `Storage:GetControlCurrentValue`,
  `IsPersistentControl`, `IsControlAtDefault`, `IsModuleDefault`,
  `HasNonDefaultModuleSettings` and `HasAnyNonDefaultSettings` covering feature
  toggles, feature options and custom `get`/`set` controls (including Profiles
  and Suite Settings external storage) with numeric tolerance.
- **Reset engine**: added `Settings:ResetModuleToDefaults(module)` (clears
  settings slice/defaults, resets custom get/set controls, re-applies feature
  lifecycle, calls `OnSettingsChanged`, evaluates reload and syncs controller)
  and `Settings:ResetAllToDefaults()` for the main `WarbandMate 设置` page's
  `恢复全部默认` button to restore every module and suite setting item while
  preserving collected data. Removed the old footer reset button from
  `Settings/Renderer.lua`.
- **Dialog layering (`WOW-026`)**: `UI:CreatePopupWindow` now creates top-level
  `FULLSCREEN_DIALOG` frames at frame level 100, and `ShowConfirmDialog` calls
  `Raise()` after showing, so reset/reload/copy/search popups stay above the
  `DIALOG` main window instead of sliding behind it.
- **Docs/tests**: documented conditional header actions, global reset and popup
  layering in `UI_STANDARD.md`, `CONTRACT.md`, `ARCHITECTURE.md`,
  `COMPONENTS.md` and `WOW_API_NOTES.md` (`WOW-026`); expanded regressions for
  conditional button visibility, header layout, module reset confirmation,
  views+settings subtab behavior, global reset of module + suite + custom
  external settings and popup strata/level. `python scripts\check_v2.py` passes
  (64 Lua files) and `lua tests\v2\run.lua` reports 62/62 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-134137.zip`. Use `/reload` and verify header
  buttons, global reset and confirm dialog stacking.

### Semantic grouped navigation for Interface and Gameplay

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 10 -Full`
  before edits; SavedVariables was `2026-12-19 13:11:52` and only showed the
  previously triaged historical `blocked` entries, with no new Lua errors.
- **Design**: kept the official-aligned bottom categories as broad domains,
  but stopped promoting every sparse config module to a primary tab in dense
  categories. `Interface` now presents six short semantic groups (`提示信息`,
  `动作条`, `单位与面板`, `背包与装备`, `地图`, `画面与界面`) instead of 13
  crowded tabs; `Gameplay` presents three (`拾取与商人`, `自动交互`, `导航`)
  instead of five. No module, feature, setting, view, command or saved slice
  was removed.
- **Grouped router**: added host `CATEGORY_GROUPS` metadata and normalized
  manifest `group`; `Registry:GetModuleGroup`, `GetCategoryGroups` and
  `GetCategoryGroup` build group order and keep a one-module-per-tab fallback
  for ungrouped categories (`profession`, `character`, etc.). Search page and
  control paths now include group context (e.g. `界面 › 地图`).
- **Navigation UI**: top strip tabs are semantic groups; clicking a group
  restores its last visited module (or first module). Multi-module groups show
  compact 22 px tab-style sibling switcher buttons (same three-state surfaces)
  in the active module header's right toolbar, with description width reserved
  so text never collides; switcher buttons stay in sync with `/wm <module-id>`
  and search deep links. Group labels are measured and fitted on a single row
  (interface group row occupies about 446 px of 948 px).
- **Manifest/docs**: assigned `group` to Interface/Gameplay host modules and
  Inventory/Teleport/Waypoint companions; updated `TERMINOLOGY.md`,
  `CONTRACT.md`, `ARCHITECTURE.md`, `UI_STANDARD.md` and `AGENTS.md` with the
  approved group table and navigation rules.
- **Tests**: added regression coverage for the 6/3 group tables, fallback
  groups, label-fit tab widths, no grouped module promotion to top tabs,
  header sibling switching, per-group last-page memory and grouped search
  paths. `python scripts\check_v2.py` passes (64 Lua files) and
  `lua tests\v2\run.lua` reports 61/61 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-133117.zip`. Use `/reload` and inspect the Interface
  and Gameplay top strips plus page-header sibling switchers.

## Unreleased - 2026-12-18

### Smooth soft-glow spire, moving light point and compact dark diamond

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 10 -Full`
  before edits; SavedVariables was `2026-12-19 13:11:52` and only showed
  historical `blocked` entries from earlier builds with no new Lua errors.
- **Smooth spire beam**: replaced the discrete `WHITE8X8` vertical strips
  (which showed visible grid/stair-step artifacts) with built-in
  `Interface\Cooldown\star4` soft radial glow textures cropped to their top
  half via `SetTexCoord(0, 1, 0, 0.5)` and stretched to 500 px: 72 px glow,
  46 px outer pillar and 18 px bright core additive layers. The radial falloff
  gives continuous feathered sides and a smooth single point at the top.
- **Restored moving light point**: `beamFX` now contains two full radial
  `star4` glow dots (26 px pulse + 12 px spark) travelling bottom-to-top over
  2.8 s with fade-in/out; `ClearAllPoints` is called before each `SetPoint` so
  anchors never accumulate.
- **Compact, darker diamond**: reduced the rotated fill from 34 px to 28 px
  and border from 36 px to 30 px; fill uses deep opaque `surfaceInset` dark
  colour (98% alpha) and the 1 px border is 45% of fill brightness. Replaced
  rotated solid glow squares with two smooth `star4` radial halos (58/46 px)
  that blend into the beam.
- **Tests**: updated waypoint regression for `star4` spire texture/crop,
  moving light point position change via OnUpdate, smooth glow layers, compact
  dark diamond size/border contrast and native 32 px icon. `python
  scripts\check_v2.py` passes (64 Lua files) and `lua tests\v2\run.lua` reports
  59/59 passed. Added `WOW-025` documentation.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-131824.zip`. Use `/reload` and verify smooth spire
  gradient, bottom-to-top moving light dots and compact diamond styling.

### Add /way workflow, close-range pinpoint details and map click placement

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 10 -Full`
  before edits; SavedVariables was `2026-12-19 13:11:52` and only showed
  historical `blocked` entries from prior builds, with no new Lua errors.
- **Pinpoint enhancement**:
  - added manifest options `showPinpoint` (default true),
    `pinpointDistance` (slider 5-100 yd, default 30) and `pinpointStyle`
    (`frame` / `corners`, default `frame`);
  - `UI:CreateWorldMarker` now supports a third self-drawn `detail` footer line
    (11 px, hidden until populated, footer grows to 56 px), `SetDetail(text)`
    and `SetPinpointStyle(style)` with full thin-frame vs four corner-bracket
    textures;
  - near targets show map/coordinates/note detail for saved waypoints or native
    tracked description/next-waypoint coordinates for quests; detail is hidden
    far away or when `showInfo` is off. `RefreshWorldMarker` caches pinpoint
    style/show/detail state.
- **`/way` workflow (`WOW-024`)**:
  - registered global `/way` and `/wmway` plus manifest `/wm way` command;
  - supports `/way x y [name]`, `/way map:<id> x y [name]`,
    `/way #<id> x y [name]`, `/way clear`, `/way export`,
    `/way import <data>` and `/way help`;
  - parses 0-100 percentages, 0-1 normalized values, comma decimals and trailing
    `%`; creates and tracks saved waypoints using the current map;
  - export produces single-line `WMWP1|mapID|x|y|title|note|createdAt` records
    joined by `;` with percent-escaped title/note fields and opens the host copy
    dialog; import accepts both `WMWP1` records and `/way x y name` lines,
    preserving notes/timestamps and tracking the last imported waypoint.
- **Clickable map/minimap placement (`WOW-023`)**:
  - Ctrl+Left-click on the world map canvas uses
    `WorldMapFrame:AddCanvasClickHandler` with `GetMapID()` and
    `GetNormalizedCursorPosition()` to create/track a waypoint at the cursor;
  - Ctrl+Left-click on the minimap chains the previous `OnMouseUp` script,
    converts cursor offset using minimap scale/radius and
    `C_Map.GetWorldPosFromMapPos` / `GetMapPosFromWorldPos` (including
    `rotateMinimap`/`GetPlayerFacing`) to a map waypoint;
  - non-Ctrl/other-button clicks return false and preserve native map/minimap
    behavior; hooks are installed once and respect feature active state.
- **Tests**: expanded waypoint regression for near detail line
  (map/coordinates/note), `showPinpoint`/distance threshold, pinpoint style
  switching, `/way x y name`/percent/map syntax, export/import round-trip with
  note preservation, `/way clear`, Ctrl+click world map and minimap placement.
  Updated stub C_Map world-position conversion, C_Minimap, WorldMapFrame canvas
  API and Minimap center/scale. `python scripts\check_v2.py` passes (64 Lua
  files) and `lua tests\v2\run.lua` reports 59/59 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-131513.zip`. Use `/reload` then test `/way`, map and
  minimap Ctrl+click placement and close-range detail/pinpoint styles.

### Spire beam, dark-outline glowing diamond and remove redundant marker toggle

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-19 12:22:00` with only historical
  `blocked` entries from `2026-12-18 23:43` and no new Lua errors.
- **Spire beam**: replaced uniform pillar bars with a self-drawn tapered spire
  built from additive `WHITE8X8` column strips: center column reaches 500 px,
  columns shorten linearly toward the base edges and vanish at the top to form a
  single glowing point; horizontal bell weighting feathers the sides and each
  column fades vertically to transparent at its own tip. Layers: 21 outer
  strips, 13 brighter core strips, and a 9-strip breathing core in `beamFX`.
- **Diamond icon**:
  - simplified to a dark rotated fill with a 1 px rotated outline slightly
    darker than the fill/background (computed at ~52% fill brightness) for a
    crisp contrast against the bright beam;
  - added three low-alpha additive rotated glow layers (62/52/44 px) around the
    diamond so its outer glow blends into the spire beam;
  - icon now preserves native target size by using `SetAtlas(path, true)` plus
    `C_Texture.GetAtlasInfo` width/height (falling back to 32 x 32) and keeps
    original atlas colors.
- **Removed duplicate setting**: dropped the nested `showWorldMarker`
  ("In-world marker" / "世界内导航标记") option and localization strings.
  Enabling the `waypoint.nativePin` feature now always drives the custom marker
  when active; turning the feature off disables both the native pin automation
  and custom marker. `RefreshWorldMarker` no longer checks the removed option.
- **Tests**: updated waypoint assertions for spire column heights tapering to
  the center apex, `WHITE8X8` gradients, native 32 px icon size, darker border
  than fill, layered outer glow, and removed `showWorldMarker` manifest/logic.
  `python scripts\check_v2.py` passes (64 Lua files) and
  `lua tests\v2\run.lua` reports 59/59 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-130318.zip`. Use `/reload` and check the spire point,
  feathered glow, dark 1 px diamond outline and diamond outer glow.

### Self-draw waypoint marker visuals and remove copied static media

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-19 12:22:00` and only contained
  historical `blocked` entries from `2026-12-18 23:43`, with no new Lua errors.
- **Removed static asset dependency (`WOW-022`)**: deleted all 35 copied
  WaypointUI BLP files (4.2 MB `waypoint_atlas.blp`, beam/FX masks, map pin and
  31 context-icon files) from both host and companion folders. The waypoint
  companion now carries only `Localization.lua`, `Views.lua`, `Manifest.lua`
  and its TOC; host `media/` no longer carries any waypoint-only asset.
- **Self-drawn visuals**:
  - Beam uses built-in `Interface\Buttons\WHITE8X8` with additive vertical
    gradients: 50x500 outer glow, 12x500 bright core, and a 26x160 rising pulse
    band animated over 5 s; geometry remains bottom `-25`, height 500.
  - Icon frame uses rotated (45 deg) solid `WHITE8X8` textures for the additive
    glow diamond, accent diamond frame and dark diamond fill, surrounding a
    17 px built-in WoW atlas icon in its original colors.
  - Close-range target rectangle is a self-drawn 72x72 frame (faint fill + thin
    accent border), shown by `RefreshWorldMarker` when distance is <= 30 yards
    in custom marker mode and hidden in native-arrow mode.
- **Native original-color icons (`WOW-020`)**: context icon resolution now uses
  only game atlases without recoloring: `Waypoint-MapPin-Tracked`,
  `Navigation-Tracked-Icon`, `Quest-In-Progress-Icon-yellow`,
  `UI-QuestPoi-QuestBangTurnIn`, `worldquest-icon`, `Navigation-Tombstone-Icon`,
  `Crosshair_Taxi_128`, `ArchBlob`, `VignetteKill`, or POI `atlasName`.
- **Architecture**: `UI:CreateWorldMarker` remains in host `UI/Components.lua`
  because project static checks allow raw `CreateFrame` calls only in the host
  UI library; it now contains no waypoint media paths or copied assets. The
  temporary companion `Marker.lua` wrapper and parameterized media paths were
  removed.
- **Tests**: expanded waypoint regression assertions for `WHITE8X8` gradient
  draws, rotated diamond frame, built-in atlas original-color icon switching,
  and close-range target rectangle show/hide. `python scripts\check_v2.py`
  passes (64 Lua files) and `lua tests\v2\run.lua` reports 59/59 passed.
- **Deployment**: mirrored via `tools\deploy.ps1` (robocopy `/MIR` also removes
  stale installed BLP files); backup saved as
  `backups\AddOns-20261219-124716.zip`. Use `/reload` or restart the client and
  check the self-drawn beam, diamond icon frame and close-range target frame.

### Show world marker for supertracked quests, world quests and map pins

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 40 -Full`
  before edits; SavedVariables was `2026-12-19 12:22:00`, newest stored entries
  are historical `blocked` logs from `2026-12-18 23:43`, and no Lua errors were
  recorded for the latest build.
- **Root cause**: `RefreshWorldMarker` required this addon's own tracked saved
  waypoint (`data.trackedId`) plus a matching native user waypoint; clicking a
  world quest on the map or a quest icon in the quest tracker supertracks a
  native quest/content target instead, so the custom world marker never ran.
- **Fix (`WOW-021`)**: the world marker now supports native supertracking
  independently of saved waypoints. Saved waypoint mode is used only when the
  native priority is `UserWaypoint` and the saved waypoint matches the native
  user waypoint; otherwise any active `C_SuperTrack` target with a
  `C_Navigation.GetFrame()` drives the marker. Target titles resolve from
  `GetSuperTrackedItemName`, quest title, or area-POI name; path-type icons
  resolve through the `WOW-020` context resolver. Feature/option descriptions
  updated in en/zh.
- **Tests**: extended `waypoint world marker follows navigation frame and
  settings` to clear `trackedId`, simulate a supertracked world quest, and
  assert the marker appears with title `World Quest Target` and the
  `IncompleteImportantQuest` icon without any saved waypoint; existing
  save-waypoint, icon, clamped and footer assertions still pass.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-123714.zip`. For the previously added context-icon
  BLP resources, fully restart the client if `/reload` still shows missing
  textures, since new files added while WoW is running may not be mapped until
  restart. Then click a world quest or quest tracker icon in game.

### Resolve remaining waypoint marker and item level badge issues

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 30 -Full`
  before edits; SavedVariables was `2026-12-19 11:57:03` and only contained
  historical `blocked` entries plus older `StatsPanel` secret errors whose
  stacks do not match the current guarded source (latest stored timestamps are
  from previous sessions; `StatsPanel.lua` already checks `issecretvalue`
  before comparisons). No new errors were stored for build `0675ada`.
  Re-check after `/reload` on this build.
- **Waypoint path-type icons (`WOW-020`)**: copied the authorized WaypointUI
  context-icon BLPs into `addons/WarbandMate/media/waypoint_context/` and added
  context resolution using `C_SuperTrack`, `C_QuestInfoSystem`, `C_QuestLog`,
  `C_AreaPOIInfo` and `Enum` (quest classification/active/ready/repeatable,
  world-quest guard, corpse/taxi/POI/dig-site/quest-offer/vignette, MapPin
  fallback). `UI:CreateWorldMarker:SetContextIcon` switches texture/atlas,
  tints only recolorable map-pin/nav/vignette icons, keeps quest colors native,
  and caches the last spec.
- **Off-screen / clamped targets (`WOW-018`)**: `RefreshWorldMarker` now reads
  `C_Navigation.HasValidScreenPosition()` and `WasClampedToScreen()`. Invalid
  or clamped targets hide the custom marker and restore Blizzard's native edge
  arrow (including when hide-native is enabled), so off-screen targets remain
  visible; returning on-screen restores the custom marker.
- **Footer scaling and long names (`WOW-019`)**: marker footer/labels call
  `SetIgnoreParentScale(true)` so `markerScale` no longer shrinks the 12 px
  text; footer width expands dynamically from 100 to 360 px based on measured
  title/distance width, and `SetTitle`/`SetDistance` skip unchanged text.
- **Refresh caching**: `RefreshWorldMarker` caches applied scale/alpha, native
  mode/native frame, beam/icon/info visibility and anchor so the 0.25 s ticker
  no longer repeatedly mutates frame levels or anchors; `HideWorldMarker`
  clears the cache.
- **Item level badges**: `UpdateCustomButton` recomputes compact/tiny tier on
  every refresh when button width changes instead of only at first label
  creation; `Style.itemLevelBadge.minFontSize` lowered from 8 to 6 so compact
  badges still scale down at the 8 px base option while default sizes remain
  13/11/10.
- **Tests**: expanded waypoint regression with context icon (MapPin re-tint,
  Important in-progress quest texture, corpse atlas), footer
  ignore-parent-scale/dynamic width, clamped/invalid screen fallback and cache
  behavior; expanded item badge regression with low-base compact scaling and
  width-change tier recalculation. `python scripts\check_v2.py` passes (64 Lua
  files) and `lua tests\v2\run.lua` reports 59/59 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-120729.zip`. Use `/reload` in game and verify path
  icons, off-screen edge arrow, readable footer text at different marker scales,
  and badge font size changes.

### Keep waypoint beam height consistent and restore readable marker text

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-19 02:10:47` and only showed the
  historical pre-fix `blocked` entries, with no new waypoint marker errors.
- **Beam height/layering (`WOW-017`)**: removed the native-visible `+24` beam
  offset. The custom beam now always keeps WaypointUI's `50 x 500` geometry and
  `-25` bottom offset in both modes. When the native `SuperTrackedFrame` arrow is
  visible (`hideNativeArrow` off), duplicate custom icon/text are hidden and
  `SetNativeArrowMode(true, SuperTrackedFrame)` drops the marker/beam frames to
  level 0 (below the native arrow's level 1 in `BACKGROUND`) so the native
  path-type icon renders in front without shortening the beam. Turning native
  arrow off restores the normal frame levels for the full custom marker.
- **Readable marker text**: custom marker name and distance font size increased
  from 8 px to 12 px with adjusted footer spacing (distance line at y -15, footer
  height 40) so text no longer looks shrunken. Option description updated in
  en/zh to match the native-arrow overlay behavior.
- **Tests**: waypoint regression asserts 12 px title/distance fonts, beam Y=-25
  and height 500 in both modes, native-visible marker/beam frame levels below
  `SuperTrackedFrame`, hidden custom icon/info beside the native arrow, and
  restored levels when native arrow is hidden. Stub `SuperTrackedFrame` now
  exposes `GetFrameLevel()`. `python scripts\check_v2.py` passes (64 Lua files)
  and `lua tests\v2\run.lua` reports 59/59 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-021828.zip`. Use `/reload` in game and check both
  beam height while toggling the native arrow option and marker text size.

### Configurable item level badge font size and waypoint beam/icon layering fix

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-19 02:04:42` and still contained only
  historical pre-fix `blocked` entries from older builds, with no new badge or
  waypoint errors. Re-check after `/reload`.
- **Item level badge font size**: added a `fontSize` slider (range 8–20, step 1,
  default 13 — a medium-small size instead of the old 11) to both
  `gearlv.slotOverlay` and `gearlv.itemOverlay`. Defaults in `UI/Style.lua`
  changed to normal 13, compact 11, tiny 10 with a minimum of 8; compact/tiny
  host item badges scale with the base option and all badges update live via
  `UpdateBadge` / `ApplyBadgeStyle`.
- **Waypoint icon occlusion (`WOW-017`)**: when `hideNativeArrow` is off and a
  visible native `SuperTrackedFrame` arrow is used, only the beam remains; the
  beam is now re-anchored with bottom at center `+24` so it emerges above the
  native path-type icon instead of covering it. Custom marker mode (native
  hidden/invisible or custom icon shown) restores WaypointUI's `-25` beam
  anchor. Also ensured setup is current: item level colors follow item quality
  and waypoint marker uses the ported WaypointUI visuals.
- **Tests**: extended the badge regression with option defaults, slider range,
  live native/compact/slot font size updates; extended waypoint regression with
  native-visible beam Y=24 and custom-marker beam Y=-25 assertions.
  `python scripts\check_v2.py` passes (64 Lua files) and
  `lua tests\v2\run.lua` reports 59/59 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-020953.zip`. Use `/reload` in game and check both
  badge font size and waypoint icon/beam layering.

### Item level badges match item quality colors

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-19 02:01:09` and still contained
  only historical pre-fix `blocked` entries from older builds, with no new item
  level or badge errors. Re-check after `/reload`.
- **Root cause**: `ItemLevel.GetColor` preferred the upgrade-track color from
  `C_Item.GetItemUpgradeInfo` over the item's quality color, so a blue Rare item
  with a green Adventurer track showed a green badge. `GetItemQuality` also
  trusted a cached/fallback quality before reading the actual item link, which
  could keep stale colors on reused native buttons.
- **Fix (`WOW-016`)**: `ItemLevel.GetColor` now always uses the item's quality
  color (`Data.QualityColor`) for item level text/badges; `GetItemQuality` now
  resolves the link via `C_Item.GetItemInfo`/`|cnIQ` first and only falls back to
  cached/button quality when link quality is unavailable. Gear preview item
  level text also follows item quality now.
- **Tests & docs**: updated badge/preview regressions to expect purple/blue
  quality colors and added assertions for blue Rare + green Adventurer track
  and stale fallback quality overriding. Added `WOW-016` to
  `docs/v2/WOW_API_NOTES.md`. `python scripts\check_v2.py` passes (64 Lua
  files) and `lua tests\v2\run.lua` reports 59/59 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-020356.zip`. Use `/reload` in game and verify blue
  items show blue badges again.

### Port WaypointUI waypoint marker visuals with authorization

- **Runtime log check**: latest SavedVariables `2026-12-19 01:47:55` still
  contained only historical pre-fix `blocked` entries from older builds, with
  no new waypoint errors; re-check after `/reload`.
- **Authorized visual port**: with the user's confirmation that WaypointUI usage
  is authorized, replaced the generated placeholder TGA beam/glow with a direct
  port of WaypointUI's waypoint frame structure and assets copied into
  `addons/WarbandMate/media/` (`waypoint_atlas.blp`, `waypoint_mask_beam.blp`,
  `waypoint_mask_beamfx.blp`, `waypoint_mappin.blp`):
  - 46 px root frame, 32 px additive diamond atlas background and 13 px map-pin
    image using WaypointUI's warm `waypoint` color token (`1, 241/255, 180/255`).
  - 50×500 additive beam anchored `BOTTOM` at center `-25`, background masked
    by the scaled 100×100 beam mask (`scale=50`), plus 50×250 FX mask sweeping
    from `-250` to `500` over 5 s behind the FX beam texture.
  - 100 px footer directly under the icon with 8 px shadowed text (`1, -1`
    shadow), title + distance lines with 3 px rhythm, no opaque panel.
  - On-show intro animation: 0.175 s fade, beam mask scale 1→50 after 0.175 s,
    icon pop 2.25→1; `showBeam`/`showInfo`/`showIcon` and adaptive native-arrow
    duplicate suppression still work on the ported fields.
- **Assets cleanup**: removed the previous generated `waypoint_beam*.tga`,
  `waypoint_pulse.tga` and `waypoint_glow.tga` placeholder files; added
  `waypoint` color token in `UI/Style.lua` and updated `docs/v2/COMPONENTS.md`.
- **Tests & checks**: `python scripts\check_v2.py` passes (64 Lua files) and
  `lua tests\v2\run.lua` reports 59/59 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-015844.zip`. Use `/reload` in game and verify the
  ported beam/icon/footer.

### Waypoint marker visual redesign and native-arrow duplicate avoidance

- **Runtime log check**: re-ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before the visual edits; SavedVariables was `2026-12-19 01:47:55` (user
  reloaded after the previous comparison/screenshot) and still held only
  historical `blocked` entries from older builds, with no new waypoint errors.
- **Visual redesign**: replaced the flat solid beam and opaque black label box
  with a layered additive light pillar: generated `media/waypoint_beam.tga`,
  `waypoint_beam_core.tga`, `waypoint_pulse.tga` and `waypoint_glow.tga`
  gradients, added an animated travelling pulse plus subtle icon glow, and
  changed the name/distance to outlined world text without a panel background.
  Icon size is 40 px, beam 56×320 px, text width 240 px.
- **No duplicate native text/icon**: when `hideNativeArrow` is off and
  `SuperTrackedFrame` is actually visible (`IsShown()` and alpha > 0.05), the
  custom icon/glow/name/distance now hide and only the soft beam stays behind
  the native arrow; if the native arrow is hidden or visually invisible
  (alpha ≤ 0.05), the full custom marker is shown as fallback. When
  `hideNativeArrow` is on (default), the native arrow stays hidden and the full
  restyled custom marker is used.
- **Tests & docs**: extended the waypoint marker regression to cover adaptive
  icon/beam visibility and native alpha fallback; updated
  `docs/v2/COMPONENTS.md` and `WOW-015`. `python scripts\check_v2.py` passes
  (64 Lua files) and `lua tests\v2\run.lua` reports 59/59 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-014911.zip`. Use `/reload` in game and verify both
  `隐藏原生导航箭头` on and off.

### Quest automation: hold Shift to pause instead of requiring Shift

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was still `2026-12-19 01:31:33` with only
  historical pre-fix `blocked` entries from older builds; no new quest/automation
  errors were recorded. Re-check after `/reload`.
- **Shift behavior fixed**: `quest.autoAccept` and `quest.autoTurnIn` previously
  exposed `requireShift` ("Hold Shift for Automation", default off), so holding
  Shift while talking to an NPC did not suppress auto interaction. Replaced it
  with `pauseWithShift` ("Hold Shift to Pause Automation / 按住 Shift 暂停自动交互",
  default on): quest auto-accept, auto turn-in, gossip selection and quest
  greeting selection now skip while Shift is held and run normally when Shift
  is released. Turning the option off restores unconditional automation.
- **Latent auto-select bug fixed**: the local `SelectAvailableQuest` helper
  shadowed the Blizzard global `SelectAvailableQuest` API, so selecting an
  available quest from `QUEST_GREETING`/gossip recursively called itself instead
  of the game API. Renamed the helper to `AutoSelectAvailableQuest`; NPC quest
  auto-accept now correctly selects available quests. Also made
  `IsShiftKeyDown` reads `pcall`-safe.
- **Tests**: added regression
  `quest automation pauses while Shift is held and resumes when released`
  covering auto accept, quest greeting selection, auto turn-in, Shift pause and
  disabling `pauseWithShift`. `python scripts\check_v2.py` passes (64 Lua files)
  and `lua tests\v2\run.lua` reports 59/59 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-014503.zip`. Use `/reload` in game, then talk to a
  quest NPC with Shift held/not held and re-check the runtime log.

### Waypoint in-world marker, native navigation fallback and settings expansion

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 15 -Full`
  before edits; SavedVariables had just been flushed at `2026-12-19 01:31:33`
  and still contained only historical pre-fix `blocked` entries from older
  builds, with no waypoint error entries. `WarbandMate_WaypointDB` showed saved
  waypoint #1 (map 56, tracked) and `waypoint.nativePin = true`; the native pin
  call was succeeding without a visible in-world marker. Re-check after
  `/reload` and tracking.
- **Reference inspection**: reviewed the local `Interface/AddOns/WaypointUI`
  implementation. It sets `showInGameNavigation` through the legacy CVar
  wrapper, creates the user waypoint with `UiMapPoint.CreateFromVector2D`,
  anchors its visible waypoint frame to `C_Navigation.GetFrame()` and reads
  `C_Navigation.GetDistance()`, hiding Blizzard's `SuperTrackedFrame` to avoid
  duplicate native arrows.
- **Native pin fallback**: `SetNativePin` now uses
  `UiMapPoint.CreateFromVector2D` (falling back to
  `UiMapPoint.CreateFromCoordinates`), resolves non-waypointable submaps to a
  waypointable parent via `C_Map.GetWorldPosFromMapPos`, and writes the
  `showInGameNavigation` CVar with `SetCVar(..., true)` / string / `C_CVar`
  fallbacks plus read-back verification.
- **Custom world marker (`WOW-015`)**: added host-owned
  `UI:CreateWorldMarker` and a waypoint companion world marker anchored to
  `C_Navigation.GetFrame()`, so the tracked waypoint (icon, vertical beam,
  name, live distance) is visible even when the native arrow remains hidden or
  invalid. It updates on navigation events and a 0.25 s ticker, hides the
  native arrow through `hooksecurefunc` while active, and restores it and
  clears the custom marker on tracking clear/deactivation.
- **Settings expansion**: the existing `waypoint.nativePin` feature now exposes
  options with defaults: `showWorldMarker` (on), `showBeam` (on), `showInfo`
  (on), `hideNativeArrow` (on), `markerScale` (0.5–2.0, default 1.0) and
  `markerAlpha` (0.2–1.0, default 1.0), all applied live via `applyOption`.
  Added EN/ZH localization and documented the component in
  `docs/v2/COMPONENTS.md` and pitfall `WOW-015` in `docs/v2/WOW_API_NOTES.md`.
- **Tests & stub**: added `UiMapPoint.CreateFromVector2D`,
  `CreateVector2D`, `C_Navigation.GetFrame` and `SuperTrackedFrame` visibility
  simulation to the stub; added regression
  `waypoint world marker follows navigation frame and settings` covering
  marker anchoring/title/distance, native arrow hiding, live option changes and
  clearing. `python scripts\check_v2.py` passes (64 Lua files) and
  `lua tests\v2\run.lua` reports 58/58 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-014107.zip`. Use `/reload` in game, open 路径点 →
  当前导航 / track the saved waypoint, verify the world marker, and re-check
  the runtime log.

### Window movement no longer blocks Adventure Guide / recommended content mouse wheel

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-19 01:17:14` and only contained
  historical pre-fix `blocked` entries (`CreateMoveHandle`,
  `WarbandMateFrame:Hide`, `Frame:Hide`, `ScrollFrame:SetVerticalScroll`) from
  older loaded builds, with no new error types. Re-check after `/reload`.
- **Root cause**: with `windowmove.drag` + `movePanels` enabled (saved
  profile had both on), `WindowMove` created a full-size
  `PanelDragBarTemplate` overlay on `EncounterJournal`. That overlay sat above
  `EncounterJournal.suggestFrame` (`useParentLevel="true"`) and swallowed mouse
  wheel input; `SetPropagateMouseClicks` / `SetPropagateMouseMotion` only
  forward clicks and motion, not wheel events. Blizzard's native
  `EJSuggestFrame_OnMouseWheel` / `JourneyProgressFrameMixin:OnMouseWheel`
  (recommended content, activities and journey wheel switching) therefore
  stopped receiving wheel input.
- **Fix (`WOW-014`)**: unprotected Blizzard windows now receive direct
  `OnMouseDown` / `OnMouseUp` / `OnMouseWheel` hooks on the original frame
  (frame mouse enabled while attached and original `EnableMouse` /
  `EnableMouseWheel` states restored on detach) instead of a full-window child
  overlay. Only protected windows keep the isolated overlay handle path. Ctrl+
  wheel scaling and drag/position/scale memory remain unchanged.
- **Docs & tests**: added `WOW-014` to `docs/v2/WOW_API_NOTES.md`; extended the
  test stub with mouse enable state getters and added regressions
  `window move preserves Adventure Guide suggested content wheel` and
  `window move keeps isolated overlay for protected frames`.
  `python scripts\check_v2.py` passes (64 Lua files) and
  `lua tests\v2\run.lua` reports 57/57 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-013011.zip`. Use `/reload` in game, then verify
  mouse-wheel switching in the Adventure Guide recommended content / journeys
  tabs and re-check the runtime log.

### Fishing stats panel appearance settings and transparent default backgrounds

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-19 01:17:14` and only held
  historical pre-fix blocked entries from older builds; no new errors. Re-check
  after `/reload` in game.
- **Fishing HUD settings**: added fishing panel settings modeled on the
  character stats panel: panel width (default 180, min 120, max 280), overall
  opacity (default 1, min 0.3), background opacity (default 0), row spacing
  (default 16), horizontal padding (default 10) and vertical padding
  (default 8). The panel now resizes its width/label/value columns
  responsively, applies spacing/padding on refresh, updates background/border/
  highlight opacity separately from text, and hides border/highlight at 0%
  background opacity.
- **Stats panel defaults/layout**: character stats panel now also uses a
  120 px minimum width and a 0% default background opacity, with responsive
  label/value column widths so the minimum-width panel does not overlap.
  Added localized EN/ZH labels and descriptions for the new fishing settings.
- **Tests**: extended stats/fishing panel tests for default transparent
  backgrounds, minimum width 120 with non-overlapping columns, opacity,
  width, spacing and padding behavior; `python scripts\check_v2.py` passes
  (64 Lua files) and `lua tests\v2\run.lua` reports 55/55 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-011936.zip`. Use `/reload` in game to apply.

### Waypoint native navigation marker visibility and CVar write fallback

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; newer save `2026-12-19 00:54:56` still contained only
  historical pre-fix `blocked` entries from older builds, with no waypoint
  errors recorded. Checked `WarbandMate_WaypointDB` saved data and found
  `waypoint.nativePin = true` but `data.waypoints = {}` (no saved/tracked
  waypoints yet). Re-check log after `/reload` and testing.
- **CVar write verification**: `WriteNavigationCVar` now verifies the value by
  reading it back after `C_CVar.SetCVar`; if it did not change, it retries with
  the legacy `SetCVar` wrapper. `EnsureNavigationCVar` no longer aborts when the
  initial read returns nil and restores only a real saved original value.
- **Native marker fallback (`WOW-013`)**: Blizzard's `SuperTrackedFrame` maps
  `Enum.NavigationState.Invalid` and `.Disabled` to alpha 0, which leaves the
  in-world navigation marker invisible on clients that keep returning those
  states for a valid tracked target. While the feature is active and any
  supertrack target exists (system quests, world quests, events/content, map
  pins, or our user waypoint), temporarily raise `Invalid`/`Disabled` alpha to 1
  when `SuperTrackedFrame:SetTargetAlphaForState` is available; restore original
  alpha when tracking stops/clears or the feature deactivates and refresh on
  `SUPER_TRACKING_CHANGED` / `NAVIGATION_FRAME_CREATED`. Added/updated `WOW-013`
  in `docs/v2/WOW_API_NOTES.md`.
- **Tests & stub**: added `C_Navigation` / `SuperTrackedFrame` simulation plus
  regression assertions for custom waypoint and system supertrack marker
  alpha override/restore and `C_CVar.SetCVar` failure fallback;
  `python scripts\check_v2.py` passes (64 Lua files) and
  `lua tests\v2\run.lua` reports 55/55 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-011332.zip`. Use `/reload` in game, then track a
  system world quest/event or add/track a waypoint, and re-check the runtime log
  and in-world navigation marker.

### Gear preview header: remove duplicate level and item-level prefix

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was still `2026-12-18 23:51:00` and only held
  historical pre-fix blocked entries from older loaded builds (already fixed;
  no new installed-version error types). Re-check the log after `/reload`.
- **Header subtitle**: `GetGearUnitSubtitle` still resolves the character level
  for the avatar badge, but no longer prepends `等级 N` / `Level N` to the
  spec/class subtitle (`守护 德鲁伊` / `Guardian Druid`); the level appears only
  in the badge under the portrait.
- **Average item level**: `BuildGearPreviewData` now passes only the numeric
  value (for example `143.4`) to `header.itemLevelText`; the header no longer
  renders the `平均物品等级:` / `Average Item Level:` prefix. Updated the
  feature/option descriptions and gear preview docs accordingly.
- **Tests & docs**: gear preview test asserts the subtitle omits the level and
  the header item level equals the numeric string only; `python scripts\check_v2.py`
  passes (64 Lua files) and `lua tests\v2\run.lua` reports 55/55 passed;
  updated `docs/v2/COMPONENTS.md` and `docs/v2/LESSONS.md`.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-004630.zip`. Use `/reload` in game to apply, then
  re-check the runtime log.

### WoW API lookup workflow and one-finding-one-entry pitfall registry

- **Pre-flight reference**: added `docs/v2/WOW_API_NOTES.md` documenting the
  authoritative lookup order (client-generated
  `Blizzard_APIDocumentationGenerated` + `/api` in-game, Blizzard UI/FrameXML
  source and mirrors, Warcraft Wiki for background, official patch notes,
  client verification with `/etrace` and runtime logs) and a planning checklist
  for new WoW mechanics/APIs/events/CVars/hooks.
- **Registry**: recorded existing findings as individual entries `WOW-001`
  through `WOW-012` (combat-locked UI mutations, load-time frame anchoring in
  combat, secret values, `ActionButtonUseKeyDown`/secure click registration,
  `showInGameNavigation`, native tooltip ownership, Blizzard frame hooks/weak
  state, CVar save/restore, optional API drift, chat lockdown/secret text,
  `C_Map` vector/secret positions, TOC interface/load order), each with the
  required guard rule and regression test reference.
- **Workflow rule**: `AGENTS.md` and `docs/v2/LESSONS.md` now require checking
  the new document before implementing new WoW mechanics/APIs and adding a new
  `WOW-xxx` row plus regression test for every newly discovered pitfall.
- **Runtime log check**: docs-only change; latest SavedVariables remains
  `2026-12-18 23:51:00` with only historical pre-fix blocked entries. No addon
  code was changed or deployed in this docs update.

### Data-list row breathing room, enlarged dropdown arrows and component spacing audit

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was still `2026-12-18 23:51:00` and only held
  earlier pre-fix blocked entries (`CreateMoveHandle`, `WarbandMateFrame:Hide`,
  `Frame:Hide`, `ScrollFrame:SetVerticalScroll`) from older loaded builds that
  were already fixed in prior updates; no new installed-version error types
  appeared. Re-check the log after `/reload` in game.
- **Bordered data rows**: increased the shared card radius to 4 px via
  `Style.radii.card = 4` (using the existing `ui_round_4.tga` mask) and raised
  bordered row defaults to 32 px single-line / 42 px two-line with 36/46 px list
  pitch. Updated `CreateCollectionRow`, `CreateCharacterRow`,
  `CreateProfessionRow` and `CreateRecipeRow` defaults/two-line alignment, and
  aligned embedded rows in Cooking recipes, Professions columns, CharacterData
  character/weekly/gold lists and Ledger character summary with 2 px top/bottom
  insets inside the roomier list rows.
- **Dropdowns**: enlarged the down/up triangle texture from 7×4 to 10×7 px,
  moved the value label to a 10 px inset with a safe right-side gap, and made
  menu rows 28 px high with 4 px inner menu padding, 10 px label insets and a
  3 px dropdown-to-menu gap.
- **Other component audit**: setting rows now use 30 px feature/header rows,
  28 px option rows and 34 px slider rows (header title re-centered at y -9);
  buttons use 10 px label padding; checkbox labels sit 6 px from the box; input
  text/hints use aligned 8/9 px insets; grouped action grids default to 32 px
  rows, 6 px row gaps, 28 px section headers and 12 px section gaps; tables use
  a 26 px header and 8 px column padding.
- **Tests & docs**: added assertions for the 4 px row/card mask, new business
  row defaults, enlarged dropdown arrow token and 28 px menu rows;
  `python scripts\check_v2.py` passes (64 Lua files) and
  `lua tests\v2\run.lua` reports 55/55 passed; updated
  `docs/v2/UI_STANDARD.md` and `docs/v2/COMPONENTS.md`.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-002648.zip`. Use `/reload` in game to apply, then
  re-check the runtime log.

### Waypoint in-world navigation cursor effect + `showInGameNavigation` CVar fix

- **Root cause**: the client account config
  (`WTF/Account/<account>/config-gm13-cache.wtf`) had
  `SET showInGameNavigation "0"`. WoW's native in-world navigation
  arrow/3D waypoint marker is hidden when this CVar is off, so setting and
  super-tracking the native user waypoint from `waypoint.nativePin` produced
  no visible in-world cursor/arrow effect.
- **Fix**: `WarbandMate_Waypoint/Views.lua` now reads the original
  `showInGameNavigation` value and forces it to `1` while the native
  navigation-pin feature is active/tracking (including re-asserting it when
  tracking), then restores the original value on feature deactivate/cleanup.
  Uses `C_CVar.GetCVar/SetCVar` with `GetCVar/SetCVar` fallback and weak-keyed
  per-context restore state.
- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was still `2026-12-18 23:51:00` and only held
  earlier pre-fix blocked entries from the previous loaded build (no new
  error types). Re-check the log after `/reload` with this build.
- **Tests & docs**: extended the waypoint companion migration test to verify
  enabling `waypoint.nativePin` sets `showInGameNavigation` to `1` and
  disabling restores `0`; `python scripts\check_v2.py` passes (64 Lua files)
  and `lua tests\v2\run.lua` reports 55/55 passed; added the CVar lesson to
  `docs/v2/LESSONS.md`.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-001953.zip`. Use `/reload` in game to apply, then
  re-check the runtime log.

### Item level badges for items + slot overlay position and tier colors

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits (SavedVariables `2026-12-18 23:29:58`) and again mid-update
  (`2026-12-18 23:51:00`). The newer log contained the previously fixed
  `Window.lua`/`Components.lua` entries from the prior loaded build plus a new
  `ADDON_ACTION_BLOCKED` pair (`UNKNOWN() blocked`) from `CreateMoveHandle`
  called by `WindowMove` during `ADDON_LOADED` while in combat. Fixed in this
  update: `CreateMoveHandle` now returns `nil` during combat and `WindowMove`
  defers all frame attach/handle creation, drag, scale, restore and reset frame
  mutations until `PLAYER_REGEN_ENABLED`; added a combat-deferral regression
  test. Re-check the log after `/reload` with this build.
- **New item overlay**: added `gearlv.itemOverlay` ("物品图标显示物品等级") for
  equippable item icons in bags/warband/character/guild banks, merchants,
  auction house, mail, vault/other windows, equipment flyouts and WarbandMate
  item lists (`UI:CreateItemButton`). Excludes paper doll slots (owned by
  `gearlv.slotOverlay`), cosmetic/decor and non-equippable items.
- **Colors**: shared `UI/ItemLevel.lua` resolver applies upgrade-track tier
  colors detected from `C_Item.GetItemUpgradeInfo` (Explorer → Myth colors),
  season threshold fallback, then item quality color. Gear preview row item
  levels use the same color helper.
- **Position & sizing**: both `gearlv.itemOverlay` and `gearlv.slotOverlay`
  expose a position dropdown limited to top-left / top-center / top-right
  (default top-center), keeping bottom stack counts clear. Badges use 11 px
  outlined text inset 3 px from the border (compact host icons use 9/8 px with
  1–2 px insets) so digits do not press the frame border.
- **Slot overlays**: character and inspect slot frames are supported (including
  secondary-hand and ranged fallbacks), use tier colors, configurable top
  position and hide cleanly when disabled; combat updates wait for
  `PLAYER_REGEN_ENABLED`.
- **Native safety**: native Blizzard overlay uses weak tables (no fields on
  Blizzard frames), hooks `SetItemButton*`/equipment flyout functions behind an
  active-feature guard and schedules refreshes without mutating protected UI in
  combat.
- **Tests & docs**: added regression coverage for position choices, native
  container item button badges, custom `CreateItemButton` badges, color
  fallback/tier color, slot overlay position/color/font, feature cleanup and
  combat-time move-handle deferral; `python scripts\check_v2.py` passes (64 Lua
  files) and `lua tests\v2\run.lua` reports 55/55 passed; updated
  `docs/v2/COMPONENTS.md`, `docs/v2/UI_STANDARD.md` and `docs/v2/LESSONS.md`.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261219-000026.zip`. Use `/reload` in game to apply, then
  re-check the runtime log.

### Gear preview avatar level / header item level + combat-safe UI mutations

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-18 23:29:58` and contained new
  installed-version `ADDON_ACTION_BLOCKED` entries from combat UI actions
  (`WarbandMateFrame:Hide()`, tab `Frame:Hide()`,
  `ScrollFrame:SetVerticalScroll()`). Fixed in this update by deferring
  visibility/tab/subtab/refresh mutations until `PLAYER_REGEN_ENABLED` and
  wrapping scroll offset writes with a combat guard; added regression test.
- **Gear preview header**: avatar badge now shows the character level number
  (`83`) instead of item level; average item level is restored to the header
  top-right (`平均物品等级: 131.2`) aligned with the character name, with
  dynamic width measurement and panel-width reservation so it never clips;
  level/spec/class subtitle continues without the dot separator.
- **Tests & docs**: updated gear preview tests for avatar level/header item
  level and item-level option hide/show; added combat deferral test for close
  button, tab switch, and scroll wheel. `python scripts\check_v2.py` passes (63
  Lua files) and `lua tests\v2\run.lua` reports 53/53 passed; updated
  `docs/v2/COMPONENTS.md` and `docs/v2/LESSONS.md`.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261218-233629.zip`. Use `/reload` in game to apply, then
  re-check the runtime log to confirm blocked entries are gone.

### Leveling HUD ETA wording and overlap protection

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-18 23:16:13` and still contained
  historical old-build StatsPanel/Chat/Teleport/`list:bind` entries. No new
  error types were introduced; headless suite records zero runtime errors.
- **HUD wording**: Chinese ETA text shortened to `预计12小时46分 (13,944经验/时)`
  / `预计-- (14,000经验/时)` (`预计升级` → `预计`, `/小时` → `/时`); English
  updated to `ETA ... XP/h`. Added short ETA keys for constrained widths.
- **Overlap protection**: `CreateLevelingBar` now measures the right-side
  completed/rested groups, computes available width for the left ETA text,
  clamps `etaText` width with no wrapping, and falls back to the time-only
  short ETA string (`etaShortText`) if the full text would still overflow.
- **Tests & docs**: added ETA format/fallback/width-clamp assertions in the
  leveling tests; `check_v2.py` passes (63 Lua files) and
  `lua tests\v2\run.lua` reports 52/52 passed; updated `docs/v2/LESSONS.md`.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261218-232721.zip`. Use `/reload` in game to apply.

### Teleport compendium card subtitle and default filter polish

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-18 23:16:13` and still contained
  historical old-build StatsPanel/Chat/Teleport/`list:bind` entries. No new
  error types were introduced; headless suite records zero runtime errors.
- **Card subtitles**: removed the broken `kind ? status` subtitle text (the
  screenshot `玩具？可用` was caused by concatenating `kindLabel .. " ? " ..
  statusText`). Card subtitles now show only the type label (`物品` / `玩具` /
  `法术`); availability remains recognizable through existing color/visual
  styling (green `good` subtitle + full-color icon + stronger border when
  available; muted subtitle + desaturated dimmed icon + dim border when
  unavailable).
- **Default filter**: Teleport view now defaults `availableOnly = true` and
  checks the `仅可用` checkbox on creation; toggling it off restores the full
  catalog and search/count behavior.
- **Tests & docs**: updated Teleport regression test for default
  available-only state/filtered sections, kind-only subtitles and
  available/unavailable color styles; updated `docs/v2/COMPONENTS.md` and
  `docs/v2/LESSONS.md`. `python scripts\check_v2.py` passes (63 Lua files) and
  `lua tests\v2\run.lua` reports 52/52 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261218-232340.zip`. Use `/reload` in game to apply.

### v2 public download site tooling

- Added v2-compatible `scripts/build_site.sh` and `scripts/deploy-site.sh`
  (version/interface from `addons/WarbandMate/WarbandMate.toc`, package via
  `scripts/package.sh`, v2 module listing and install/migration notes, UTF-8
  generated `site/index.html`, `manifest.json`, `README.txt`, SHA-256 and
  zip/latest aliases, optional `WM_DEPLOY_DIR`, macOS launchd kickstart in
  deploy script) plus `docs/v2/DEPLOY_SITE.md`.
- Verified local build from Git Bash: `dist/WarbandMate-2.0.0.zip` (87 entries,
  9 addons), `site/` generated with valid UTF-8 HTML/JSON/text files.
- Public origin mirror (`https://wm.titans.network`) requires the macOS
  Application Support site directory / Cloudflare tunnel host; current Windows
  workspace has no `cloudflared`/tunnel config or Mac origin access.

### Gear preview panel detail polish

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-18 21:45:50` and still contained
  historical old-build StatsPanel/Chat/Teleport/`list:bind` entries. No new
  error types were introduced; the headless suite records zero runtime errors.
- **Slot labels**: updated Chinese equipment slot names to full official-style
  labels (`脚部`, `腕部`, `手部`, `手指`, `手指`, `饰品`, `饰品`) and centered
  the slot text horizontally/vertically inside its badge; label width now
  measures the `label` font and fills the badge.
- **Item level spacing**: widened the row item-level-to-item-name gap from 3 px
  to 8 px (`ROW_LEVEL_GAP`), updating name layout, status icon position and
  panel width calculations.
- **Circular avatar with direct item level**: replaced the square framed
  portrait with a circular masked avatar using `TempPortraitAlphaMask`
  (class-colored ring, inset dark backdrop, circular portrait texture) and
  moved the numeric average item level into a badge overlaid directly on the
  circular portrait; removed the clipped `平均物品等级: ...` header text. The
  badge hides when the item-level option is disabled.
- **Subtitle**: removed the middle dot after the level (`等级 83 惩戒 圣骑士`).
- **Tests**: updated the gear preview regression test for slot names/centering,
  8 px item-name spacing, circular portrait masks, avatar item-level badge and
  hidden badge when item level is off, and dot-free subtitle. Also extended
  `tests/v2/stub.lua` with mask texture and justification getter/setter
  support. `python scripts\check_v2.py` passes (63 Lua files) and
  `lua tests\v2\run.lua` reports 52/52 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261218-215312.zip`. Use `/reload` in game to apply.

### Leveling HUD bottom-row spacing and font consistency

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-18 21:40:58` and still contained
  historical old-build StatsPanel/Chat/Teleport/`list:bind` entries. No new
  error types were introduced; the headless suite records zero runtime errors.
- **Bottom row label spacing**: Chinese ETA formats now render `预计升级33分钟`
  / `预计升级--` with no space after `预计升级`; the Host leveling bar uses a
  zero label gap for Chinese (`labelGap = 0`) so `已完成4%` and `双倍98.1%`
  render without gaps, while English keeps its normal 5 px word spacing
  (overridable via `opts.labelGap`).
- **Uniform bottom font**: all five bottom HUD texts (`etaText`,
  `completedLabel`, `completedValue`, `restedLabel`, `restedValue`) explicitly
  use the same `levelingText` (`GameFontNormal` + `OUTLINE`) style as the top
  XP/percent row; tests assert matching font object, size, outline, and zero
  label gap.
- **Tests**: `python scripts\check_v2.py` passes (63 Lua files) and
  `lua tests\v2\run.lua` reports 52/52 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261218-214819.zip`. Use `/reload` in game to apply.

### Native GameTooltip previews for items, toys, mounts, pets, spells and recipes

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-18 21:24:37` from the previously
  loaded build and still contained historical old-build StatsPanel/Chat/
  Teleport/`list:bind` entries. Current source guards those paths and the
  headless suite records zero runtime errors.
- **Host tooltip dispatch (`UI/Components.lua`)**: extended `UI:AttachTooltip`
  to accept native GameTooltip specs (`{ native = { kind, id, ... } }` or direct
  `kind` + ID fields) in addition to structured settings/status specs. Native
  previews show immediately on hover (explicit `delay` overrides) and dispatch
  native setters through `GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")`:
  - items/transmog -> `SetItemByID` then `SetHyperlink`;
  - toys -> `SetToyByItemID` then item/link fallback;
  - spells -> `SetSpellByID` then spell link fallback;
  - mounts -> `SetMountBySpellID` (resolving `spellID` via descriptor,
    `C_MountJournal.GetMountInfoByID`, or `UI.Data.Mount`) then spell/item
    fallback;
  - pets -> `SetCompanionPet(petGUID)` (supplied GUID or resolved owned species
    GUID from `C_PetJournal.GetPetInfoByIndex`) then item/link fallback, with a
    guarded native `SetText`/`AddLine` journal source/description fallback;
  - recipes -> `SetRecipeResultItem` then spell/item fallback.
  All setters are `pcall`-guarded, check line/return success, and fall back to a
  native `GameTooltip:SetText` title (plus pet description/source) if no entity
  setter succeeds. Added `UI:ShowNativeTooltip`/`UI:HideNativeTooltip` with
  owner-aware cleanup so stale `OnLeave` never hides a newer hover's tooltip;
  structured settings tooltips remain unchanged.
- **Business components (`UI/Business.lua`, `UI/Data.lua`)**: `CreateItemButton`,
  `CreateSpellButton`, `CreateToyButton`, `CreateMountButton`,
  `CreatePetButton`, `CreateTransmogButton`, `CreateCollectionRow` and
  `CreateRecipeRow` now attach native preview metadata (`_nativeTooltip`) from
  their resolved data while keeping getters, `_tooltipText` and explicit
  `opts.tooltip` overrides. Row reuse clears stale native previews when no ID is
  bound. `Data.Pet` now caches journal `sourceText`/`description` for the native
  pet fallback.
- **Teleport companion (`WarbandMate_Teleport/Views.lua`)**: card tooltips now
  use direct native preview specs `{ kind = entry.kind, id = entry.id, name =
  entry.name }` instead of the custom structured title/preview/status panel, so
  hovering a teleport card behaves like hovering the real item/toy/spell.
- **Cooking (`WarbandMate_Cooking/Views.lua`)**: recipe rows pass their recipe
  ID through to `SetRecipe` so recipe result previews can use native
  `SetRecipeResultItem` dispatch.
- **Tests & docs**: extended `tests/v2/stub.lua` GameTooltip methods
  (`SetOwner`/`GetOwner`/`IsOwned`, `SetItemByID`, `SetHyperlink`,
  `SetToyByItemID`, `SetMountBySpellID`, `SetSpellByID`, `SetCompanionPet`,
  `SetRecipeResultItem`, call logging and hide cleanup); updated Teleport tests
  for native hover dispatch and added a regression covering all business button
  kinds, collection row delegation, stale-row clearing, setter fallback,
  adjacent-hover ownership, explicit custom tooltip override and native text
  fallback. Updated `docs/v2/COMPONENTS.md`, `docs/v2/CONTRACT.md` and
  `docs/v2/UI_STANDARD.md`. `python scripts\check_v2.py` passes (63 Lua files)
  and `lua tests\v2\run.lua` reports 52/52 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261218-214450.zip`. Use `/reload` in game to apply.

### Stats panel detail appearance settings

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-18 21:24:37` from the previously
  loaded build and still contained historical old-build StatsPanel/Teleport/
  Chat/`list:bind` entries. Current `StatsPanel` secret-number reads remain
  guarded and the headless suite records zero runtime errors.
- **New `statspanel.show` options** (all live via `applyOption` refresh):
  - `backgroundOpacity` (`背景不透明度`, 0–100%, default 100% = current look):
    scales only the panel background fill, border and top highlight alpha;
    text stays solid and unaffected. At 0% the background and border fully
    hide while labels/values remain readable.
  - `rowSpacing` (`行距`, 10–32 px, default 16): vertical spacing between
    attribute rows.
  - `groupSpacing` (`分组间距`, 0–16 px, default 2): extra gap between the
    item-level, primary and secondary groups.
  - `horizontalPadding` (`水平内边距`, 4–20 px, default 10): left/right edge
    padding for labels and values.
  - `verticalPadding` (`垂直内边距`, 2–20 px, default 8): top/bottom panel
    padding; panel height recalculates automatically.
  - Renamed the existing whole-panel `opacity` label/description to
    `整体不透明度 / Overall opacity` to distinguish it from background-only
    opacity.
- **Tests**: added `stats panel appearance settings control background opacity
  and spacing` covering option schema/defaults, fill/border alpha scaling,
  text-color preservation, interaction with overall opacity, 0% background
  hiding/restoring border, geometry changes from spacing/padding, and reset to
  defaults. `python scripts\check_v2.py` passes (63 Lua files) and
  `lua tests/v2/run.lua` reports 51/51 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261218-213028.zip`. Use `/reload` in game to apply.

### Teleport compendium redesigned as full-width icon card grid

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was `2026-12-18 21:07:57` from the previously
  loaded build. It still lists historical old-build StatsPanel/Teleport/Chat/
  `list:bind` entries from before the deployed fixes; no new error types were
  introduced by this change (headless runtime records zero errors).
- **Host component (`UI:CreateGroupedActionGrid`)**: added the `variant =
  "card"` icon-card mode while preserving the existing row mode/defaults.
  Card buttons now provide a 42 px framed icon, wrapping name label, subtitle/
  status line, favorite star, hover/pressed visual states and full availability
  styling (desaturated/dimmed icon, muted text and subdued border when
  unavailable; full-color icon, warm name, semantic status subtitle and stronger
  border when available). Unavailable entries clear secure `type1`/`spell1`/
  `macrotext1` attributes and invoke `onUnavailableClick` for localized
  feedback; right-click remains reserved for favorite toggles.
- **Teleport view (`WarbandMate_Teleport`)**:
  - Switched to a full-width 3-column card grid (`924` px grid = three `300` px
    cards with `12` px gutters, `58` px card height, grouped headers) replacing
    the cramped two-column text rows.
  - Icon resolution now reads live APIs (`C_Item.GetItemIconByID`,
    `GetItemInfoInstant`, `GetSpellTexture`, spell info, item info) and accepts
    both numeric file IDs and path strings, so real icons render instead of
    question marks; name resolution also falls back to item names/toy info.
  - Added availability detection and status per kind: items via owned count
    (account inventory service + item count APIs), toys via `PlayerHasToy`/
    toy-box probes, spells via `IsPlayerSpell`/`IsSpellKnown`/spellbook probes.
    Cards show `可用 / 未拥有 / 未收集 / 未学会` labels, unavailable items are
    dimmed, and clicking an unavailable card prints the reason. Available
    entries sort before unavailable ones within each expansion section.
  - Added top-bar controls: taller search (`搜索名称、类型或资料片…`), kind
    filter dropdown (`全部类型 / 物品 / 玩具 / 法术`), `仅可用` checkbox,
    dynamic count (`共 %d 项 · 可用 %d 项`) and `刷新状态` button that
    re-evaluates availability.
  - Rich structured tooltip with item/spell/skill preview icon, title, kind+ID
    badges, availability status, unavailable explanation and left/right-click
    usage/favorite hints; tooltip updates after favoriting.
- **Localization**: added bilingual keys for kind filters, availability
  statuses/reasons, counts and refreshed messages; updated module description
  and view keywords.
- **Tests & docs**: expanded the teleport regression test to cover card layout
  geometry (300×58 cards, 3 columns, 924 px fill), live icon textures,
  availability states and cleared attributes, available-only/kind/search
  filters, unavailable click feedback, rich tooltip metadata and favorite
  toggling; updated `docs/v2/COMPONENTS.md` and `docs/v2/UI_STANDARD.md`.
  `python scripts\check_v2.py` passes (63 Lua files) and
  `lua tests/v2/run.lua` reports 50/50 passed.
- **Deployment**: mirrored via `tools\deploy.ps1`; backup saved as
  `backups\AddOns-20261218-212711.zip`. Use `/reload` in game to apply.

### Restored bag, bank, merchant and Auction House feature set (v2 architecture)

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables was still `2026-12-18 20:41:24` from the older
  loaded build and contained only historical StatsPanel secret-number,
  Teleport/`ctx`, Chat and `list:bind` entries. No new runtime errors were added
  by this change; all fixes use the current v2 contracts and are covered by
  headless tests.
- **Host `prices` service (`Core/Prices.lua`, `WarbandMate.toc`,
  `Core/Storage.lua`)**: added persisted read-only market cache under
  `WarbandMateDB.prices` (`schemaVersion = 1`, 5000-entry cap, 6 h TTL, miss
  cache), optional Auctionator API v1 provider (`auctionator`), manual prices,
  diagnostics/clear, `/wm price [itemID | scan <itemID> | clear | status]`, and
  user-triggered single-item `C_AuctionHouse` scans via
  `COMMODITY_SEARCH_RESULTS_UPDATED` / `ITEM_SEARCH_RESULTS_UPDATED`.
- **Inventory companion restored from the full legacy data model**:
  - `Service.lua`: per-character `chars`, bags/reagent bag/character bank/
    warband bank/equipped gear, offline mail/owned auctions/multi-guild bank/
    void storage caches, schema/key migrations, account-wide totals and
    per-character `chars`/`guilds` distributions, structured `Query` filters
    (`id:`, `cat:`, `quality:`, `where:`, `count:`, `ilvl:`, `sell:`, `slot:`,
    negations), `GetLocations`/`GetTotalAt`, multi-guild summaries, account-wide
    currency aggregation (sum for personal currencies, max for account-wide),
    shopping list with `prices` estimates, and Auctionator `CreateShoppingList`
    export with graceful fallback.
  - `Transfer.lua` and `BagSkin.lua`: native `C_Container`/`C_Bank` bag ↔
    character/warband/guild bank transfers with combat/cursor/restriction
    guards, native sort actions, and opt-in simplified native bag/bank skin
    (weak-key state, `hooksecurefunc` refresh hooks, combat deferral and
    restoration on disable).
  - `Localization.lua` extracted the full bilingual legacy key set plus v2 view
    keys; `Manifest.lua` now exposes the `inventory` module with search,
    currency, guild-bank and shopping-list views, auto-scan/bank options,
    bag-skin options, transfer/sort action controls and `/wm inv`
    subcommands (`scan`, `find`, `cur`, `guilds`, `shop …`, transfers, sorts).
  - `Views.lua`: richer item search (category/sort filters, detailed location/
    market/character/guild breakdown), currency and guild master-detail views,
    and shopping list with price/cost estimates and Auctionator export.
- **Host `vendor` module restored features**: added `vendor.autoRestock`
  (opt-in), `vendor.alerts` (low durability ≤ 20% / ≤ 2 free bag slots,
  warning once per threshold crossing, silently primed), a Junk Items view,
  enhanced Merchant view (status, junk vendor value, repair cost) and Restock
  view (target/have/need, add cursor, clear, manual buy, Auctionator export),
  plus `/wm vendor` commands and a `vendor` service. Auto repair/junk selling
  stay opt-in.
- **Tooltip inventory/Auction House additions**: `tooltip.inventory` gained
  `showChars` / `showGuilds` options (up to 4 character or guild lines), and a
  new off-by-default `tooltip.market` feature appends cached auction reference
  price + source + optional data age from the `prices` service.
- **Tests**: added four regression tests covering inventory containers/offline
  scans/currencies/guilds/shopping/Auctionator/commands/views, native transfer
  and bag-skin lifecycle, vendor restock/junk/alerts/commands/export, and
  prices provider/cache/AH scan/tooltip market lines. `python
  scripts\check_v2.py` passes (63 Lua files) and `lua tests/v2/run.lua` reports
  50/50 passed.
- **Deployment**: mirrored to the installed AddOns via `tools\deploy.ps1`;
  backup saved as `backups\AddOns-20261218-211749.zip`. Run `/reload` in game
  to flush SavedVariables, then re-check the runtime log.

### Character preview panel reimplementation (Gear & Item Level)

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits (SavedVariables still saved 20:23:48 from the older loaded
  build; historical StatsPanel/Teleport/Chat/`list:bind` entries unchanged).
- **Cause**: the old `gearlv.panel` rendered every gear line into one
  non-wrapping `FontString` via `body:SetText(table.concat(lines, "\n"))`, so
  `/reload` collapsed the panel to an empty dark box with only its title and
  average item level (the screenshot bug). It was also parented to `UIParent`
  at a fixed center offset, so it could never follow or hide with the character
  panel.
- **Reimplementation**: restored the previous character preview panel as a
  host-owned business component `UI:CreateGearPreviewPanel` (documented in
  `docs/v2/COMPONENTS.md`, `UI_STANDARD.md` and `CONTRACT.md`) following v2
  component/style rules with no raw frames in module code:
  - Header: class-colored portrait card with live portrait/class-icon fallback,
    class-colored character name, localized level/spec/class subtitle and
    average equipped item level on the right.
  - Rows: pooled 16 modern equipment slots (head, neck, shoulder, back, chest,
    waist, legs, feet, wrist, hands, two rings, two trinkets, main/off hand)
    with slot badge, right-aligned rounded item level, quality-colored item
    name, enchant and gem-socket status icons (active/inactive atlases with
    token fallbacks and localized hover tooltips), hover row highlight and
    native `GameTooltip:SetInventoryItem` item detail hover.
  - Panel matches the anchored paper doll height (rows scale 10–28 px with
    16 px bottom padding, adaptive width 200–520 px), and is anchored flush to
    `PaperDollFrame`'s top-right; when inspecting another player it switches to
    `InspectPaperDollFrame` and follows whichever of the character/inspect
    panels was opened last. `OnShow`/`OnHide`/`OnSizeChanged` hooks and
    `ADDON_LOADED` re-hooking keep it following, showing and hiding with the
    character panel; repositioning/dragging the character panel moves it too.
  - Options `showItemLevel` (default true; header + per-row item levels),
    `showStatusIcons` (default true; enchant/socket icons) and
    `showOwnComparison` (default false; inspect target slots show `自身 <ilvl>`
    comparison colored by better/worse), with live `applyOption` refresh.
    Feature renamed to `角色预览面板 / Character preview panel`; module and
    Overview Quick Actions descriptions/keywords updated. All unit/API reads
    are `pcall` + secret-value guarded and nullable.
- **Tests**: added `character preview panel follows character frame with gear
  enchant and socket details` covering anchors/height, header/portrait, 16
  rows, quality colors, enchant/socket statuses and tooltips, empty rows,
  item hover tooltip ownership, all three options, inspect anchor/header/own
  comparison fallback, show/hide following and cleanup. `check_v2.py` passes
  and `tests/v2/run.lua` reports 46/46 passed.

### Minimap redundant information features removed

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits (SavedVariables still saved 20:23:48 from the older loaded build;
  historical StatsPanel/Teleport/Chat/`list:bind` entries unchanged).
- Removed `minimap.coords` (`显示坐标 / Show coordinates`) and
  `minimap.clock` (`显示时钟 / Show clock`) from `MapConfig.lua`, along with
  their `信息 / Information` group, overlay tracking tables/helpers and
  coords/clock keywords, because the upper-right minimap area already provides
  this information. Minimap description/keywords now only cover mouse-wheel
  zoom and chrome hiding; the two remaining features (`minimap.zoom`,
  `minimap.hideChrome`) are unchanged.
- **Tests**: added `minimap settings omit redundant coordinates and clock
  features` verifying both features/controls are gone while zoom and chrome
  hiding remain.

### Class Matrix page + overview quick actions

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits (SavedVariables 2026-12-18 20:23:48; loaded build predates the
  20:26 deploy). It still contains historical old-build StatsPanel
  secret-number compares plus old Teleport/`ctx`/`list:bind` entries; no new
  error types from this change.
- **Classification & docs**: added `matrix` module page (`职业矩阵 / Class Matrix`)
  in `character`, order 15 (between `overview` and `characters`), approved in
  TERMINOLOGY/CONTRACT and README; overview description/keywords updated for
  the quick switches.
- **Class Matrix page**:
  - Extracted the race/class matrix out of the Overview right column into its
    own 948 px view with a scrolling content frame and persistent scroll state.
    Row pitch increased from 15 px to 24 px (20 px cells + 4 px vertical gaps),
    with header/race-label geometry aligned; class header labels use class
    colors; grid sits inside an inset panel with an 8 px inner gutter.
  - Added host component `UI:CreateColorCell` (flat colored background +
    centered label; `SetColor`/`SetText`/`SetTextColor`; `background`, `label`
    fields) and documented it in COMPONENTS/CONTRACT/UI_STANDARD. Occupied
    race/class cells use class-color fills whose alpha increases with character
    count (bright class colors switch to dark text for contrast), valid empty
    combinations get a subtle class tint plus `·`, and invalid combinations use
    neutral inset cells. A summary line reports character count and covered
    combinations; Overview and Matrix share the extracted
    `CollectOverviewData` helper.
- **Overview Quick Actions**: replaced the old right-column matrix with
  `快捷功能 / Quick Actions`, an inset panel grouping `面板 / Panels`
  (`statspanel.show`, `gearlv.panel`, `leveling.hud`, `fishing.hud`) and
  `组件 / Components` (`gearlv.slotOverlay`, `resourcebars.percent`,
  `loot.toast`). Each row uses a host checkbox with the manifest feature name,
  full feature tooltip and concise localized description; changing it calls
  `Lifecycle:SetFeatureEnabled`, reverts on failure, and refresh syncs checkbox
  state from module settings. Missing modules/features are skipped safely.
- **Tests**: added `class matrix page uses colored cells and overview quick
  actions toggle panels` covering page metadata, colored fill/alpha, valid-empty
  and invalid cells, expanded 24 px row pitch, summary, overview quick panel,
  host + companion feature toggling and refresh sync; updated expected module
  list and character view loop. `check_v2.py` passes and `tests/v2/run.lua`
  reports 44/44 passed.

### Stats panel combat display fix (secret values)

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits. Log still lists the earlier StatsPanel secret-number compare
  entries from a previously loaded build (current `ReadNumber` already guards
  secret numbers) plus old Teleport/`list:bind` entries.
- **Cause**: in combat Midnight APIs (`UnitStat`, `UnitArmor`, `GetCritChance`,
  `GetHaste`, `GetMasteryEffect`, `GetVersatilityBonus`, `GetUnitSpeed`) return
  secret values. `CollectRawStats` converted those to `nil`, so every row except
  the safe item level row was considered missing and hidden.
- **Fix**: added a persistent last-known-stat cache stored on
  `WarbandMateDB.modules.statspanel.lastStats`. Secret combat reads reuse the
  last safe value for that row instead of clearing it, so the panel keeps all
  configured rows visible during combat; non-secret reads update or clear the
  cache normally. `PLAYER_REGEN_ENABLED` now triggers a post-combat refresh.
  Item level also participates in the cache while keeping live updates when
  readable. All secret checks stay guarded (no arithmetic/comparison on secret
  values).
- **Tests**: expanded `stats panel ignores secret numbers safely` to assert all
  rows/values remain visible with cached values when every stat API returns a
  secret marker, cached stats persist to the host SavedVariables, and no errors
  are recorded.

### Global reload monitor + top-right reload icon

- **Settings requiring UI reload** (declarative `reload = true` metadata):
  - `uielements.talkingHead`, `uielements.zoneText` and
    `uielements.bossBanner`: hide native Blizzard frames through hooks; a UI
    reload guarantees complete restoration of already hidden native frames.
  - `windowmove.resetPositions` / `windowmove.resetScales` actions mark a manual
    pending reload so saved layout cleanup completes for every frame after
    reload.
  - Framework supports `reload = true` on any future feature, option (watching
    the option value and all sibling options when the feature is marked) or
    persistent custom control. All other live-applied settings do not trigger
    the icon.
- **Global monitor (`Core/Reload.lua`)**:
  - Snapshots watched values at `PLAYER_LOGIN` after lifecycle/migrations and
    compares current values whenever settings change (lifecycle setters,
    settings renderer controls/buttons/reset, storage reset/import, profile
    apply, and `UI:RequestRefresh`/`Refresh`). Reverting a setting to its loaded
    value clears pending automatically; manual pending entries persist until
    reload; newly loaded modules baseline their first observed value.
- **Top-right icon in main panel**: added `WarbandMateReloadButton` next to the
  close button using the native `UI-RefreshButton` icon. Disabled/dimmed when
  no reload is needed; enabled with accent tint when reload is pending, with a
  dynamic tooltip showing the changed setting count. Clicking opens the host
  confirmation dialog listing changed settings; cancel keeps state, confirm
  calls `C_UI.Reload()`/`ReloadUI()` (with `/reload` chat fallback).
- **Tests**: added `global reload monitor drives top-right reload icon`
  covering baseline, enable/disable icon, changed key names, revert clears,
  confirmation cancel/confirm, reload callback and manual pending action;
  `check_v2.py` passes and `tests/v2/run.lua` reports 43/43 passed.

### Window Movement module (BlizzMove-inspired)

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 8 -Full`
  before edits (SavedVariables 19:54:40). Only the previously recorded older
  StatsPanel secret-value/`list:bind`/Teleport entries remain; no live
  window-move errors.
- **Classification**: added config-only host module `windowmove`
  (`窗口移动 / Window Movement`) in the `interface` (界面) category, order 105,
  between `uielements` and gameplay modules. It owns its own global interaction
  options, lifecycle and maintenance actions, so it is a dedicated page rather
  than being embedded in the `uielements` hide/show page. Updated approved page
  terminology in `docs/v2/TERMINOLOGY.md` and `docs/v2/CONTRACT.md`.
- **Settings implemented (referenced from local BlizzMove)**:
  - Feature `windowmove.drag` (default off) with grouped options:
    `requireShift` (BlizzMove `requireMoveModifier`), `savePosStrategy`
    (`off`/`session`/`permanent`), `allowScale` (Ctrl+wheel),
    `saveScaleStrategy` (`session`/`permanent`), `scaleStep` slider
    (`0.05–0.25`, default `0.10`), `rightClickReset` (Shift+right-click resets
    position, Ctrl+right-click resets scale), and scope options `movePanels`,
    `moveDialogs`, `moveBags` replacing BlizzMove's huge frame list with
    practical grouped toggles.
  - Maintenance controls (rendered after feature rows): remembered window
    positions reset, remembered window scales reset (both with confirmation and
    localized feedback), plus gesture/help info rows.
- **Behavior**: added host `UI:CreateMoveHandle` / `UI:ReleaseMoveHandle`
  transparent drag overlays (no raw frame creation in module code) for a
  curated list of common Blizzard panels, interaction windows and bag frames.
  Dragging uses the overlay with `SetPropagateMouseClicks`/Motion, optional Shift
  gating, Ctrl+wheel scaling clamped to `0.3–2.5`, right-click resets, session
  and permanent storage in `WarbandMateDB.windowMove`, saved position/scale
  reapply on `OnShow`, `ADDON_LOADED`/`PLAYER_ENTERING_WORLD` resync, protected
  frame/combat guards with deferred restore, and full cleanup of movable/clamped
  state and handles on deactivate. `SetMovable`/`SetClampedToScreen` originals
  are restored; Blizzard frames are never written with custom fields.
- **Settings ordering**: fixed `Registry:BuildControls` to render generated
  feature/option rows before custom `controls`, matching the documented settings
  schema order and placing maintenance buttons after behavior settings.
- **Tests**: added `window move settings and live movement work` covering
  classification/defaults/controls, drag + Shift gating, saved session position
  reapply on show, permanent position/scale storage, Ctrl+wheel scaling,
  scope detach, reset buttons, and full disable cleanup; `check_v2.py` passes
  and `tests/v2/run.lua` reports 42/42 passed.

### Waypoint display + companion SavedVariables load-order fix

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 12 -Full`
  before edits (SavedVariables 19:54:40). No live Waypoint/view errors; the ring
  buffer still contains the older StatsPanel secret-number and `list:bind`
  entries from previously loaded builds (both guarded in current source).
- **Root cause (SavedVariables timing)**: WoW loads an addon's SavedVariables
  *after* its Lua files execute, before `ADDON_LOADED`. Companion `Manifest.lua`
  files call `DefineModule` while their SavedVariables global is still nil, so
  `Storage:EnsureModuleDB` created a temporary table and `module.db` pointed to
  it; WoW then overwrote the global with the persisted table. This orphaned all
  legacy companion DBs (Waypoint, Leveling, Inventory, Fishing, Cooking,
  Archaeology, Macros), so data displayed only in-memory and was lost on
  `/reload` (Waypoint appeared empty / couldn't show saved waypoints). Teleport
  was unaffected only because its DB was newly created in v2.
  - Added `## LoadSavedVariablesFirst: 1` to all 8 companion TOCs so their
    SavedVariables are ready before `DefineModule` prepares them.
  - Added host `Registry:OnAddonLoaded(loaded)` called from the host
    `ADDON_LOADED` handler to rebind `module.db` / `module.settings` (and view
    context) to the real persisted SavedVariables table and seed defaults once
    the companion's `ADDON_LOADED` fires, independent of the TOC directive.
- **Waypoint fixes**:
  - Added one-time legacy `pins`/`activePinID` → `data.waypoints`/`trackedId`
    migration, normalizing title/map/coordinates/created time so old saved
    waypoints display in the v2 list.
  - Robust secret-safe player position/map reads (vector `GetXY`, `.x/.y`,
    fallback API, no secret arithmetic); native map pin now requires a valid
    `UiMapPoint`, checks `CanSetUserWaypointOnMap`, verifies
    `SetUserWaypoint` result, super-tracks the pin, and reports localized
    failure reasons instead of failing silently. Native pin re-applies on
    feature activation and `PLAYER_ENTERING_WORLD`; Nav status reflects the
    actual Blizzard user waypoint instead of always claiming pinned.
  - Adding a waypoint now also tracks it immediately (legacy auto-track
    behavior) so it displays in the navigation view and on the map; list rows
    use the full 924 px content width with adjusted columns.
- **Tests**: added `waypoint companion rebinds SavedVariables and migrates legacy
  pins` covering the TOC directive, late DB rebind, legacy pin migration +
  active tracking, native `UiMapPoint`/super-track calls and pin status;
  `check_v2.py` passes and `tests/v2/run.lua` reports 41/41 passed.

### Recent loot full width + money/currency display fix

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 10 -Full` before
  edits. SavedVariables (19:24, previously loaded build) still lists the earlier
  StatsPanel/Teleport/`list:bind` entries; no loot view errors.
- **Full-width list**: the recent loot list row width now matches the content
  width minus the 24 px scrollbar gutter (`rowWidth = 924` instead of 880), and
  columns are right-anchored (time at `-8` from row right, quality/count to its
  left) with the name width derived from remaining space; row labels disable
  word wrap so every record stays on one 28 px row.
- **Money/currency display**: `ScanLootSlots` now captures the full retail
  `GetLootSlotInfo` tuple (`currencyID`, `quality`, ..., `isCoin`), records coin
  rows as `kind = "money"` with parsed copper value, currency rows as
  `kind = "currency"` (currencyID/icon/count) and items as `kind = "item"`.
  Money rows display a single-line formatted amount in gold accent with blank
  count/quality columns (no more `x0`/`普通` or multi-line overlap), currency rows
  keep their icon/count/quality, and the summary excludes money from the item
  total. Legacy saved money entries are normalized on refresh (multi-line coin
  names parsed and reformatted via `UI:FormatMoney`; zh/en coin text, commas
  and non-breaking spaces tolerated).
- **Tests**: added `recent loot fills width and formats money cleanly` covering
  width/layout, legacy normalization, money/currency/item rows, summary counts
  and the full loot scan API tuple; `check_v2.py` passes and
  `tests/v2/run.lua` reports 40/40 passed.

### Action bar settings expansion + effectiveness fixes

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 10 -Full` before
  edits. SavedVariables (19:15, prior loaded build) still contains the old
  `StatsPanel.lua:45` secret-number errors, Teleport `[blocked]` line 252 and
  `list:bind` entries; no action bar errors.
- **Expanded settings (EnhanceQoL/SKTools-inspired, defaults on)**: Action Bars
  now exposes 8 features with 9 sub-options:
  - Appearance: `hideArt` (hide background / end caps / page number sub-options,
    default on; targets retail `MainMenuBarArtFrame` fields including
    `PageNumber`, `ActionBarUpButton`/`ActionBarDownButton`), `hideBorders`
    (default on), `cropIcons` (default on; live `cropInset` slider 0.02–0.20,
    default 0.10) and `hideAssistedRotation` (default on).
  - Text: `hideText` (default on; separate `hideKeybinds` and `hideMacroNames`
    options, default on), `shortHotkeys` (default on; EQOL-style SM3/S1/MWU
    abbreviations using localized key tokens) and `textStyle` (default on;
    keybind/macro font size sliders and outline select with NONE option).
  - Gameplay: `redRange` (default on; SKTools-style out-of-range red tint driven
    by `ACTION_RANGE_CHECK_UPDATE`, re-applied after `UpdateUsable`, with secret
    value guards and out-of-combat slot mapping).
- **Why the old settings did not take effect**: `ForEachActionButton` only
  handled `ActionButton` and a non-existent `MultiActionButton` prefix, missing
  every extra/pet/stance bar; `hideArt` missed retail `PageNumber`/child fields
  and never re-applied after Blizzard showed art again; `hideText` hid regions
  once with no `OnShow`/update hooks; `cropIcons` could fall back to
  `NormalTexture` (the border) instead of the icon texture. Now all retail bar
  prefixes (`MultiBarBottomLeft/Right`, `Right`, `Left`, `5`–`8`, `Pet`,
  `Stance`, `ExtraAction`) are covered, Show callbacks and
  `UpdateButtonArt`/`UpdateHotkeys`/`UpdateUsable` mixin listeners re-apply live,
  and cleanup restores art, borders, text, fonts, texcoords and tints.
- **Tests/docs**: added action bar fixtures plus assertions for defaults,
  generated controls, every feature/option live apply, hooks, secret safety and
  disable cleanup; `check_v2.py` passes and `tests/v2/run.lua` reports 39/39
  passed.

### Teleport compendium grouping + secure casting fix

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 10 -Full` before
  edits. Latest SavedVariables (18:48) contains six `StatsPanel.lua:45` secret
  number comparison errors from the previously installed build (pending source
  now guards every numeric read with `IsSecretValue`/`ReadNumber`), three old
  `list:bind` `SetVertexColor` entries, and a live teleport `[blocked]` entry at
  `WarbandMate_Teleport/Views.lua:252` (`UseItemByName` protected call).
- **Teleport casting fix**: removed insecure `UseItemByName` / container calls
  and the insecure row `onSelect` cast. All teleport rows now use pooled
  `SecureActionButtonTemplate` buttons: spells set `type1 = "spell"` +
  `spell1 = id` (+ `unit = "player"`/`checkselfcast`), items/toys set
  `type1 = "macro"` + `macrotext1 = "/use item:<id>"`. Buttons register both
  `AnyUp` and `AnyDown` so casting works under either `ActionButtonUseKeyDown`
  CVar state, and right-click attributes stay unset. Also extended
  `UI:CreateSecureActionRow` with the same click registration plus
  `SetItem`/`SetToy`/`ClearAction`.
- **Grouping & layout (EnhanceQoL compendium logic)**: added host
  `UI:CreateGroupedActionGrid` (section headers + 2-column pooled secure action
  rows, 28 px pitch, 8 px icon inset and 34 px label inset, scroll-restoring,
  empty state) and
  rebuilt the Teleport view around it. Sections follow the compendium order:
  `收藏` (favorites, when any), `常用` (hearthstones + class teleports), then
  expansions newest to oldest (`至暗之夜` → `地心之战` → `巨龙时代` →
  `暗影国度` → `争霸艾泽拉斯` → `军团再临` → `德拉诺之王` → `熊猫人之谜` →
  `大地的裂变` → `巫妖王之怒` → `燃烧的远征` → `经典旧世`). Each section is sorted
  by localized name; search matches names, kind labels, section titles and IDs.
  Right-click toggles a persistent favorite (stored in
  `WarbandMate_TeleportDB.teleportFavorites`) with star overlay and moves the row
  into/out of the top `收藏` section.
- **Catalog cleanup**: replaced invalid IDs `23486/23489` with the intended
  classic engineering teleports (`18986/18984`), `36954/36955` with TBC
  `30544`, and corrected icon/kind resolution for hearthstone toys.
- **Tests/docs**: added grouped-grid, secure attribute, search, favorite and
  catalog assertions in `tests/v2/run.lua`; updated UI_STANDARD/COMPONENTS.
  `check_v2.py` passes and `tests/v2/run.lua` reports 38/38 passed.

### Panel movement controls + titleless Stats/Fishing panels

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 10 -Full`
  before edits; SavedVariables (saved 18:48) still lists only the historical old
  StatsPanel line-45/Teleport/`list:bind` ring-buffer entries; no new live error.
- **Shared movement controls**: added `UI:EnablePanelDrag` and
  `UI:IsMoveModifierDown` helpers with lock switch (`allowMove`, default true)
  and configurable modifier (`moveModifier`: Shift default / Ctrl / Alt).
  Wired into Leveling HUD, Stats Panel and Fishing HUD options; callbacks read
  live option values and only call `StartMoving` when allowed, preserving
  dragged positions and clamped screen bounds.
- **Stats Panel redesign**: removed the title label; dropped obsolete Health,
  Power and Gold rows/options; concentrated on `装等` (item level),
  primary `属性` (only the active main attribute, plus stamina and armor; unused
  primary stats hidden) and `强化属性` (crit, haste, mastery, versatility,
  movement speed) with all two-character row labels, left-aligned labels at
  `x=10`, right-aligned values at `x=-10`, compact row pitch and dynamic height.
- **Fishing HUD redesign**: removed the title label; shortened labels to
  `抛竿/渔获/上钩/用时/最佳/区域`; hides unavailable placeholder rows (`--` rate,
  time, best) and reflows compactly with aligned left labels/right values and
  dynamic panel height. Added allowMove/moveModifier feature options.
- **Tests/docs**: added shared drag/modifier assertions, stats/fishing layout
  and option tests; updated UI_STANDARD/COMPONENTS; `check_v2.py` passes and
  `tests/v2/run.lua` reports 37/37 passed.

### Slider arrow buttons + settings group header dividers

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 8 -Full`
  before edits; SavedVariables (saved 18:11) still carries only obsolete
  StatsPanel/Teleport/`list:bind` ring-buffer entries; no new live error.
- **Slider step buttons**: replaced the tiny `-` / `+` glyphs with dedicated
  antialiased arrow textures (`media\ui_arrow_left.tga`,
  `media\ui_arrow_right.tga`, 5×8 display size) on the 20×20 buttons, with
  matching hover tint and 1 px press travel. Tightened slider spacing:
  `sliderGap=4` (was 6) and `sliderValueWidth=30` (was 44) so the right arrow
  and numeric readout sit close together.
- **Settings group headers**: `Renderer` now places a bottom hairline using the
  new `UI:CreateSettingDivider` helper (same border/alpha formula as
  `CreateSettingRow`) under every group header; `settingHeaderHeight` raised to
  28 with symmetric 7 px top/bottom padding around the gold header text. The
  first row below a header is now visually bracketed by dividers above and
  below.
- **Tests/docs**: added assertions for arrow textures/sizes, tightened slider
  tokens, group header divider height/color parity and header spacing;
  `check_v2.py` passes and `tests/v2/run.lua` reports 36/36 passed.

### Leveling HUD spacing/copy refinement

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 10 -Full`
  before edits; SavedVariables (saved 17:40) still shows only historical old
  StatsPanel/Teleport/`list:bind` entries; no new live error.
- **Top reserved space**: `levelingBarTop` increased `13 → 24` (frame
  `450 × 64`) so the level/XP row sits comfortably inside the component with
  breathing room above it.
- **Progress bar / text lift**: `levelingBarHeight` increased `10 → 12`;
  bar text now overlaps only the top `3px` of the bar (`levelingTopTextOverlap
  = 3`, previously 8px) so the row appears lifted; bar/overlay micro-gradients
  remain.
- **Second row lift**: `levelingBottomGap` reduced `12 → 8` to bring the
  ETA/completed/rested row closer to the bar; label-to-value gap tuned to `5`.
- **Copy simplified**: removed colons from `预计升级`, `已完成`, `双倍`
  (English `Time to level`, `Completed`, `Rested`) and kept the concise
  one-line ETA/percentage format.
- **Tests**: updated geometry/copy assertions; `check_v2.py` passes and
  `tests/v2/run.lua` reports 36/36 passed.

### Global game constants, character summary and auto HUD

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 10 -Full`
  before edits; SavedVariables (saved 17:40) still lists the historical old
  StatsPanel/Teleport/`list:bind` entries (installed StatsPanel line 45 is a
  comment; old entries persist in the ring buffer); no new live error.
- **Official APIs evaluation**: WoW exposes `GetMaxPlayerLevel()`,
  `GetMaxLevelForPlayerExpansion()`, `GetMaxLevelForLatestExpansion()`,
  `GetMaxLevelForExpansionLevel(level)`, `GetExpansionLevel()`,
  `GetMaximumExpansionLevel()`, `GetBuildInfo()` (patch/build/interface) and
  `WOW_PROJECT_ID`; `MAX_PLAYER_LEVEL` is only a fallback. Level changes can
  fire `PLAYER_MAX_LEVEL_UPDATE`, `UPDATE_EXPANSION_LEVEL` and
  `MAX_EXPANSION_LEVEL_UPDATED`. The previous overview used the non-standard
  `GetMaxLevelForPlayer` first, so max-level counts could fall back to stale
  data.
- **Host `Core/GameInfo.lua`**: added persisted global parameters in
  `WarbandMateDB.global.game` (`addonVersion`, `schemaVersion`, `clientVersion`,
  `buildNumber`, `buildDate`, `interfaceVersion`, `projectID`, `project`,
  `expansionLevel`, `maxExpansionLevel`, `maxLevel`, `latestMaxLevel`,
  `playerExpansionMaxLevel`, source, timestamps) and
  `WarbandMateDB.global.characterSummary` (`totalCharacters`, `maxLevel`,
  `maxLevelCount`, `highestLevel`, `currentLevel`, `currentAtMaxLevel`).
  Refreshes on login, entering world, level-up, zone changes and cap/expansion
  events; exposed via `WarbandMateAPI:GetGameInfo()`, `GetMaxPlayerLevel()`,
  `IsMaxLevel()`, `GetCharacterSummary()` and the versioned `game` service.
- **Roster integration**: `CharacterData` uses the centralized cap, refreshes
  the summary after character/gold snapshots and character removal, and records
  a snapshot on `PLAYER_LEVEL_UP`. About diagnostics and `/wm version` now show
  client version, max level and max-level character count.
- **Auto leveling HUD**: `leveling.hud` is now enabled by default so it loads
  automatically while the current character is below the current max level;
  it hides at max level and reappears if the cap increases or the character is
  below cap again. One-time migration turns the old opt-in default on once and
  preserves explicit disables afterward; at max level the frame is not created
  until needed, and the timer skips work while hidden.
- **Tests**: added global constants/API/summary/dynamic-cap tests plus HUD
  auto-enable, auto-hide at cap and auto-show below cap assertions;
  `check_v2.py` passes and `tests/v2/run.lua` reports 36/36 passed.

### Leveling HUD centered top + visual polish

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 8 -Full`
  before edits; SavedVariables (saved 17:40) still lists historical
  `StatsPanel.lua:45` (installed line 45 is now a comment; old error entries
  persist in the ring buffer) and older Teleport/`list:bind` entries; no new
  HUD error appeared.
- **Placement**: the leveling HUD default moved from top-left `x=24, y=-150`
  to horizontally centered at the top with a `24` px inset (`TOPLEFT` UIParent
  `x=(uiWidth-width)/2, y=-24`); legacy saved `{24,-150}` positions are cleared
  and migrated to the new default. Drag-save now normalizes any anchor/relative
  point to clamped top-left offsets, so dragging from the centered anchor still
  persists correctly. `ApplyHudPosition` clamps within `UIParent`.
- **Design polish (UI/UX analysis)**:
  - **Height/legibility**: elevated the slim 8 px bar to 10 px (frame 56 px),
    giving the progress readout more presence without competing with the level
    title or bottom stats.
  - **Micro-gradient**: current XP fill now uses a restrained horizontal
    green micro-gradient (`levelingFillStart → levelingFillEnd`) instead of a
    near-flat fill; completed and rested overlays use matching subtle horizontal
    gradients so all segments read as one native material.
  - **Depth cue**: added a crisp 1 px top highlight (`levelingSheen`) over the
    current XP fill for a subtle beveled status-bar feel.
  - **Hierarchy/spacing**: level title uses warm `value` ivory, XP/percent text
    stays crisp white, bottom stat labels soften to `label` while values keep
    their accent colors; bottom group gap increased to 10 px and row gap to
    12 px so groups read cleanly.
- **Docs/tests**: updated design tokens and component docs; `check_v2.py` passes
  and `tests/v2/run.lua` reports 35/35 passed (including HUD default centered
  coordinates, normalized drag save and gradient/sheen assertions).

### Main window opens centered + legacy bottom-left position fix

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 10 -Full`
  before edits; SavedVariables (saved 16:32) still lists the historical
  `StatsPanel.lua:45` secret-value, Teleport `blocked` and `list:bind` entries
  from older builds; no new error category appeared.
- **Cause**: `EnsureFrame` initially anchored the window `CENTER`, but
  `SaveWindowPosition` treated the `CENTER` anchor's `x, y` as bottom-left
  offsets and clamped them to `0, 0`. The saved `windowPosition = { x = 0, y = 0 }`
  then reopened the window via `TOPLEFT / BOTTOMLEFT` at the screen's bottom-left.
- **Fix**: `ApplyWindowPosition` now explicitly recenters when no position is
  saved and treats a legacy unmarked `{0, 0}` as missing (clearing it); all
  other saved positions are still clamped and restored. `SaveWindowPosition`
  converts the frame's anchor point + `relativePoint` into real UIParent
  bottom-left offsets and marks dragged positions with `custom = true`, so an
  intentional bottom-left drag is preserved.
- **Tests**: added assertions for default centered open, legacy `{0, 0}`
  migration and saving a `CENTER`-anchored window as real centered offsets;
  `check_v2.py` passes and `tests/v2/run.lua` reports 35/35 passed.

### Reference-style leveling HUD + host business component

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 16:04) still repeats the historical 15:46
  StatsPanel secret-number compare (already fixed in current source: `ReadNumber`
  guards secret values before NaN/infinity checks), older-build Teleport
  `blocked/UNKNOWN` (now handled by the secure action row overlay), `list:bind`
  `Backdrop.lua` `SetVertexColor` entries and the pre-fix `Chat.lua` `ctx` error.
  No new current-source errors were present; `/reload` is needed after deploy
  to flush the saved-variable log and re-check.
- **Reference panel analysis (KP_XPBar geometry)**: the reference is a 450×8 px
  flat bar with a 20 px outlined level label overlapping the left end, 12 px
  outlined XP/percent text sitting on the bar, and a second row 11 px below the
  bar: ETA + XP/hour on the left, colored `已完成`/`双倍` stats right-aligned with
  an 8 px stat gap and 4 px label/value gap. The bar layers normal XP fill,
  rested range (blue), pending quest XP after completed XP (yellow) and
  completed quest XP (orange), clipped to 100%; the right percentage appends
  the projected `(current + completed)` value only when completed quest XP > 0.
- **New host business component**: added `UI:CreateLevelingBar(parent, opts)` in
  `UI/Business.lua` (host-owned frame/texture creation) reproducing the layout
  1:1 except colors: transparent movable frame, 8 px bar, `Style` outline fonts
  (`levelingTitle`/`levelingText` + `Style.textFlags` via new
  `UI:StyleOutlinedText`), layered `restedFill`/`pendingFill`/`completedFill`/
  `currentFill`, bottom-right stat chaining that reflows when options hide
  either stat, option toggles, drag/right-click hooks. Theme colors live in
  `Style.colors.levelingCompleted/levelingPending/levelingRested` and geometry
  in `Style.sizes/spacing.leveling*` tokens.
- **Leveling module**: the floating HUD feature now uses the component; compact
  `万/亿`/`K/M` and comma formatting, `预计升级` ETA + hourly XP, `已完成` and
  `双倍` percentages, projected percent in parentheses, quest-log XP scanning
  (`GetQuestLogRewardXP` + `C_QuestLog` complete checks on quest/level events)
  and right-click opens Leveling settings. HUD options now mirror the reference
  (`showLevel`, `showXp`, `showCompleted`, `showPending`, `showRested`,
  `showRate`); old session/level-time/session-level rows are removed from the
  HUD settings.
- **Docs/tests**: updated `docs/v2/COMPONENTS.md`, `UI_STANDARD.md`,
  `CONTRACT.md`, `ARCHITECTURE.md`; added component geometry/layer/option tests
  and a quest-XP scan/HUD payload test; `check_v2.py` passes and
  `tests/v2/run.lua` reports 35/35 passed.

### Tab pixel-seam fix + Names filters trimmed to faction/class

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 16:04) still lists the historical 15:46
  StatsPanel secret-number error (already fixed in current source) plus old
  blocked/`list:bind`/`ctx` ring-buffer entries; no unaddressed source error.
- **Tab border asset repaired**: the generated `ui_round_top_3_border.tga`
  was completely transparent due to an incorrect SDF/inset calculation, so top
  tabs had no rendered 1px edge. Regenerated both `ui_round_top_3_border.tga`
  (top/left/right, bottom open, left/right edges reach the final pixel row) and
  `ui_round_3_border.tga` (full ring) with antialiased corners. Top tabs now
  draw the same flat `windowEdge` 1px border as the content panel down to the
  panel seam.
- **No seam line under tabs**: removed the content panel's 1px top highlight
  sheen (`StyleWindowPanel highlight=0`) because the attached tab already ends
  at exact `windowSurface`; the extra row no longer appears as a 1px bright
  line below the active tab.
- **Integer tab geometry**: `FitTabWidths` now rounds all tab widths to whole
  pixels and the fit branches floor fractional widths, so tab fills/borders and
  x positions never land on half pixels; tests assert integer widths/positions.
- **Names page filters**: removed the `主题` (dimension) and `文化` (culture)
  dropdowns and their state; only `阵营` (x0, width 150) and `职业` (x158,
  width 160) remain, feeding `GetFiltered(faction, "All", classToken, "All")`.
  Detail info fields (including culture/theme text) remain informational.
- **Tests**: `check_v2.py` passes; `tests/v2/run.lua` 33/33 passes.

### Hide tooltip scrollbars when content fits

- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 5 -Full` shows
  SavedVariables (saved 16:04) contains the historical 15:46 StatsPanel
  secret-number error already fixed in current source plus older-build
  blocked/`list:bind`/`ctx` ring-buffer entries; `/reload` in game is required
  to flush fresh entries.
- **Cause**: WoW can report a tiny positive `GetVerticalScrollRange()` (for
  example fractional/1 px from rounded text-height measurements), so the slim
  tooltip scrollbar showed a full-height thumb even when content fit.
- **Fix**: `ShowStructuredTooltip` now explicitly flags a fit override
  (`contentHeight <= visibleHeight`) on the scroll frame; `AttachSlimScrollBar`
  hides the bar when that flag is set, when `range <= 1`, or when the scroll
  child is no taller than the viewport (+1 px rounding tolerance), and resets
  scroll to 0. Overflowing tooltips still show/interact with the scrollbar.
- **Tests**: added overflow-visible, fit-hidden, and fractional-1 px range
  regression assertions; 33 tests and `check_v2.py` pass.

### Page-header spacing + simplified step-button slider

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables remains stale (saved 02:33) with the already
  fixed StatsPanel secret-number error and old blocked/`list:bind`/`ctx`
  entries; `/reload` in game is required to flush a fresh log.
- **Page title/description breathing room**: `AddPageHeader` description offset
  moved from `-18` to `-26`; shared `pageHeaderHeight=50`, `subtabOffset=50`,
  `subtabContentOffset=90` (was 42/42/82) keep 10 px before content/sub-tabs.
- **Slider simplification**: `CreateSlider` is now a single 24 px row:
  - left `-` / right `+` 20×20 step buttons replace min/max labels; each click
    advances one `step`, fires `onChange` and `onCommit`, and respects disabled;
  - removed the right EditBox and all manual input/percent parsing; the current
    value is a borderless right-aligned label (`sliderValueWidth=44`) showing
    only the numeric token with no unit (`2000`, `50`, `2.6`, `94`, `45`);
  - slider row height `settingRowSlider=32`; renderer centers label and slider;
  - wheel/thumb drag/snap/programmatic guards and commit-on-mouse-up retained.
- **Tests/docs**: updated slider tests for step buttons, unit-free readout,
  no edit/min/max widgets, disable behavior; added page-header offset/height
  regression assertions; 33 tests and `check_v2.py` pass.

### Compact dropdown arrow texture

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables is still stale (saved 02:33) with the already
  fixed StatsPanel secret-number historical error and old
  blocked/`list:bind`/`ctx` entries; `/reload` in game is required to flush.
- **Dropdown arrow**: replaced the large `▼/▲` font glyph with a compact
  antialiased 7×4 triangle texture (`media/ui_dropdown_arrow.tga`) whose
  vertical texture coordinate flips on open; tokenized as
  `Style.sizes.dropdownArrowWidth=7`, `dropdownArrowHeight=4`, right inset
  8 px, colored muted -> text on hover -> accent when open. This keeps the
  caret visually subordinate to the control label at both 22 and 24 px heights.
- **Tests**: assert the compact arrow texture dimensions and vertical flip on
  open/close; 33 tests and `check_v2.py` pass.

### Official-style main button face with restrained bevel and interaction states

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; the SavedVariables file is stale (saved 02:33, prior deploy)
  and still shows the `StatsPanel.lua:45` secret-value comparison error already
  fixed in current source plus historical old-build blocked/`list:bind`/`ctx`
  entries. `/reload` in game is needed to flush and confirm a fresh log.
- **One main button style**: added `buttonTop/Bottom`, `buttonHoverTop/Bottom`,
  `buttonPressedTop/Bottom`, `buttonSelectedTop/Bottom`,
  `buttonDisabledTop/Bottom`, `buttonEdge*` tokens and mapped them into
  `SURFACE_GRADIENTS`. Buttons now use a subtle official-WoW-like vertical
  bevel (lighter top, darker bottom), 1 px flat edge and 1 px top highlight.
  Default/ghost/primary/destructive share this exact face; primary and
  destructive only tint text (accent/bad).
- **Interaction states only**: normal -> hover lightens the same face and edge;
  pressed recesses the same face and moves label/icon down 1 px; selected tints
  the same face with accent edge; disabled uses the dimmed variant of the same
  face plus `disabledAlpha`; release restores position and face.
- **Tests/docs**: regression test covers subtle top>bottom gradient, hover,
  pressed 1 px travel, selected/disabled states and cross-variant face parity;
  updated `UI_STANDARD.md` / `COMPONENTS.md`. `check_v2.py` and 33 tests pass.

### Rounded tab states linked to page panel + StatsPanel secret-number fix

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; new current-version entries:
  - `[feature:statspanel:statspanel.show] StatsPanel.lua:45 attempt to compare
    local 'value' (a secret number value...)` — fixed by checking
    `issecretvalue`/`canaccessvalue` before any NaN/infinity comparison in
    `ReadNumber`; secret numbers now safely render as `--`.
  - Older historical `[blocked] UNKNOWN()` (Teleport spell-row 00:47),
    `[list:bind] Backdrop.lua` and pre-fix `ctx` entries remain from older
    builds only.
- **Tab state tokens**: added `tabIdleTop/Bottom`, `tabHoverTop/Bottom` and
  updated `tabActiveTop/Bottom`. All three states are visible (none fully
  transparent), and all three end at the exact opaque `windowSurface` RGB so
  they merge into the page panel with no seam. Gradients are restrained
  charcoal/warm-charcoal instead of a bright amber tab against a black panel.
- **Tab borders**: added 9-slice `ui_round_top_3_border.tga` and
  `ui_round_3_border.tga` edge-only masks (top/left/right for attached top
  tabs, full ring for sub-tabs), tinted with the same flat `windowEdge` token
  as the content panel. Tabs overlap the panel top edge by 1 px for all states
  so the panel border pixel is replaced cleanly; `1 px` top highlight line marks
  the active tab. No bottom divider.
- **Tests/docs**: added tab state/border assertions and a secret-number
  StatsPanel regression test; 33 tests and `check_v2.py` pass; updated
  `UI_STANDARD.md` / `COMPONENTS.md`.

### Screenshot-driven component fixes: scrollbars, unified buttons, tooltips, names layout

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 01:17) only repeats the historical 00:47
  Teleport spell-row `[blocked]` entry (already replaced with the secure action
  overlay) and old-build `list:bind`/`ctx` entries; no new error.
- **Scrollbar position**: `CreateScrollFrame` now places the slim scrollbar in
  the reserved right gutter (`rightOffset = 4 - rightInset`) instead of 16 px
  *inside* the content viewport, fixing overlap with list text/coins/names and
  putting dropdown/tooltip/list bars flush to the right edge with 4 px margin.
  Dropdown scrollbar visibility is refreshed after the menu is shown.
- **Scrollbar mouse release**: dragging stops on `OnMouseUp` and also self-checks
  `IsMouseButtonDown("LeftButton")` in the drag update, so releasing outside the
  5 px thumb can no longer leave the thumb sticking to the cursor.
- **Names layout root cause**: the Names list holder panel had anchors but no
  width (defaulting to 100 px), clipping rows/scrollbar at the left edge;
  `BuildNamesView` now sets the left column width to 468 px like the other
  1:1 views.
- **Unified button styles**: default and ghost variants now share one
  native-style flat button face (`surfacePanel` + 1 px `border`, hover
  `surfaceHover`/`borderStrong`, pressed `surfaceInset`). Primary uses the same
  face with muted bronze `surfaceSelected` fill + accent text/border; destructive
  uses the same face with red text and only tints the fill on hover/press. Removed
  all remaining button gradients/glow variables so rows of actions read as one
  system.
- **Hover tooltip redesign**:
  - Fixed stale recycled field rows overlapping description text (all pooled
    field rows are hidden at the start of each tooltip build; empty/removed
    fields cannot leak across tooltips).
  - Settings tooltips no longer force width 340; text-only tooltips auto-size
    between 160-322 px based on measured title/description width, with 10 px
    left / 12 px right / 8 px vertical padding, 14-16 px measured line heights
    (uses `GetStringHeight`/`GetNumLines` with a UTF-8-aware fallback estimate),
    darker `surfaceInset` background, flat `borderStrong` border, warm value
    title text, 40 px default preview, and a thin 4 px scrollbar that hides when
    content fits.
- **Tests**: updated regressions for scrollbar gutter placement, unified
  default/ghost button face, compact tooltip auto-width and stale/empty field
  hiding; `check_v2.py` and 32 tests pass.

### Gradient policy: flat large surfaces, micro-gradients only on compact controls

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 01:17) still only shows the historical
  00:47 Teleport spell-row blocked entry and old-build `list:bind`/`ctx`
  entries; no new errors.
- **Large components are flat**: removed all `*Top/*Bottom` gradient tokens and
  `SURFACE_GRADIENTS` mappings for large/static areas (window/page panel,
  `surface*`, `surfacePanel`, `surfaceInset`, `surfaceHover`, `surfaceSelected`,
  `surfaceDanger`, `surfaceDangerPressed`, `tile`, `tileHover`,
  `progressTrack`, `scrollTrack`, `scrollThumb`, `scrollThumbHover`). Flat
  surfaces now tint rounded masks via vertex color (`SetTextureColor`) instead
  of writing a same-color gradient; gradient state is only created on compact
  controls that explicitly need it, and a `gradientActive` guard clears it when
  switching back to a flat fill.
- **1 px detail lines instead of gradient sheens**: `UI:SetSurfaceSheen` now
  draws a crisp 1 px top inner highlight (raised surfaces) or 1 px top inset
  shadow line (recessed fields) via `SetColorTexture`; the tab highlighter uses
  the same 1 px line. No vertical gradient wash remains on panels, inputs or
  tabs.
- **Gradient scope**: only compact controls keep vertical micro-gradients —
  primary accent/hover/pressed buttons, destructive accent fill, checkbox accent
  fill, 4 px slider track/fill, progress fill, and the attached active tab
  gradient merging into the flat `windowSurface` panel color. Scrollbar
  hover/drag uses flat colors; dropdown rows stay flat.
- **Tests/docs**: updated tests to assert large window/panel/input surfaces have
  no gradient state, borders remain flat, and highlights are 1 px lines; updated
  `UI_STANDARD.md` and `COMPONENTS.md` to document the gradient policy.

### Settings row component owns dimming state

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 01:17) still only shows the historical
  00:47 Teleport spell-row blocked entry (already fixed with the secure action
  overlay) and older-build `list:bind`/`ctx` entries; no new errors.
- **Encapsulation**: `UI:CreateSettingRow` now exposes `row:SetDimmed(dimmed)`
  and `row:IsDimmed()`. The component adjusts hover/base background alpha
  internally; `Settings/Renderer.lua` only calls `entry.row:SetDimmed(not
  enabled)` instead of reaching into `row.background:SetAlpha`.
- **Tests**: component test covers dimmed hover alpha reduction; renderer test
  verifies disabled/enabled rows are dimmed through the component API.

### Settings rows: transparent by default

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 01:17) still shows the historical
  `[blocked] UNKNOWN() blocked` entry from 00:47 (Teleport spell row, already
  fixed by the `SecureActionButtonTemplate` overlay) plus old-build
  `[list:bind]`/`ctx` entries; no new error after the latest deploy.
- **Native-style row state**: `UI:CreateSettingRow` no longer applies an
  always-on `rowEven` background. Rows are transparent so the page panel shows
  through, keep only a faint 1 px bottom hairline, and show a subtle `rowHover`
  highlight only while the row/label/control is hovered. Optional
  `opts.background` still enables a persistent fill for custom callers.
- **Tests**: assert setting rows are hidden at rest, show on hover, and hide
  again on leave.

### Restrained 1-pixel visual pass after screenshot review

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 00:42) still only repeats the historical
  `[list:bind] Backdrop.lua` and pre-fix `ctx` entries from older builds; no new
  2.0.0 error type is present.
- **Why the previous pass looked off**: corners (8 px panels/tabs, 6 px cards,
  4 px controls) were too round for WoW's compact panels; borders used a
  top-to-bottom gradient that read as a glow; every component carried shadow or
  hover/focus glow plus high-contrast gradients, so states competed with content.
- **Restrained tokens**: `Style.radii` is now `panel/card/tab=3 px`,
  `control/inset=2 px`, `xl=4 px`; all surface fills are subtle micro-gradients
  with contrast reduced to a few 1/255 steps; `border*` and `windowEdge` are
  flat 1 px single colors (all border gradient tokens removed). Outer shadow
  and glow rendering was removed from `UI:ApplySurface`; only a faint top
  highlight or inset shadow (`1 px`-level alpha) remains. Legacy `SetGlow` is a
  no-op compatibility hook and `effects` glow/shadow entries are zero.
- **Component restraint**: removed shadow/glow options from panels, cards,
  buttons, inputs, dropdown menus, tooltips, badges, tiles and business icon
  buttons; hover/focus/selected states now change flat border and surface
  colors only (gold 1 px focus border instead of a focus halo). Tabs use a
  3 px top-only mask; menus/cards share the same 3 px radius. List rows and
  setting rows are flat native-style strips with 1 px hairlines rather than
  rounded blocks; this also fixes the white setting-row backgrounds seen in the
  settings screenshots by avoiding sliced vertex-alpha rows with separate
  `SetAlpha` syncing.
- **Assets/tests/docs**: removed unused 6/8 px and glow TGAs, leaving only
  `ui_round_2/3/4.tga` and `ui_round_top_3.tga`; updated regression tests to
  assert restrained radii, flat borders, no glow/shadow layers, subtle
  micro-gradients and flat setting-row backgrounds; updated `UI_STANDARD.md`
  and `COMPONENTS.md`.

### Modern rounded surface system for all custom components

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 00:42) only repeats the historical
  `[list:bind] Backdrop.lua` and pre-fix `ctx` entries from older builds. Current
  source already contains the corrected `activate(ctx)` and card color paths;
  no new 2.0.0 error type is present. `/reload` after deploy flushes a fresh log.
- **Unified surface renderer**: added `UI:ApplySurface` in `UI/Style.lua`, a
  shared layer stack (soft outer shadow, optional outer glow, 1 px bevel border,
  micro-gradient fill, top highlight or inner-shadow sheen) rendered from
  antialiased 9-slice rounded mask TGAs under `addons/WarbandMate/media/`
  (`ui_round_{2,3,4,6,8}.tga`, `ui_round_top_6.tga`, `ui_round_glow_*.tga`).
  `SetTextureSliceMargins` keeps corners crisp at any size; `SetBackdrop` flat
  square surfaces are no longer used by the component library.
- **Tokens**: added paired top/bottom surface, fill, track, thumb, accent,
  danger, border and window-edge gradient tokens; `Style.radii` (2/3/4/6/8 px),
  `Style.effects` (highlight, insetShadow, shadow, hover/focus/selected glow)
  and `Style.surfaceAssets`. Existing single-color tokens and `SetBackdropColors`
  APIs remain supported.
- **Component polish**: panels/cards/tooltips/dropdown menus use rounded corners,
  micro-gradients, bevel borders, top sheen and soft shadows; buttons, checkboxes,
  inputs, search boxes, text areas, dropdowns, sliders, scrollbars, list rows,
  progress bars, icon tiles, badges, setting rows and business icon buttons use
  rounded fills with hover/focus/selected outer glow, inset shadows on recessed
  fields, rounded slider/scrollbar tracks and thumbs, and accent-gradient
  checkboxes. Top page tabs use a top-only rounded mask with a soft highlight
  sheen; sub-tabs use fully rounded surfaces.
- **Docs/tests**: updated `UI_STANDARD.md` and `COMPONENTS.md`; extended the
  headless stub to record gradients/slice margins/vertex colors and added
  regression assertions for rounded masks, gradients, inset shadows, hover
  glow on buttons and focus glow on inputs.

### Pixel layout pass: symmetric window panel and attached downward tabs

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 00:22) still contains the historical
  `[list:bind] Backdrop.lua` and pre-fix `ctx` entries from older builds. The
  current source already has the corrected `activate(ctx)` signatures and
  card color handling (covered by the lifecycle regression test); no new 2.0.0
  error type is present. Run `/reload` after deploying to flush a fresh log.
- **Symmetric panel margins**: the page panel insets are now equal on the left,
  right and bottom (`windowPanelLeft/Right/Bottom=16`), the 948 px content
  column is centered with `windowContentLeft/Right=36` and uniform `20` px
  padding on all four sides, and the window width is derived from those tokens
  (`1020 × 698`, replacing the asymmetric `14/30/16` insets of `1032 × 698`).
- **Attached downward top tabs**: removed the bottom accent underline and the
  sub-tab baseline divider. Top tab surfaces are full-bleed and extend 1 px
  below the tab row (`windowTabOverlap=1`) to cover the panel's top border
  pixel, with `tabActiveBottom` matching `windowSurfaceTop` so the active
  gradient flows seamlessly into the page body.
- **Docs/tests**: updated `docs/v2/UI_STANDARD.md` and `docs/v2/COMPONENTS.md`;
  added regression assertions for symmetric panel margins, derived window width,
  tab overlap and matching tab/panel colors.

## Unreleased - 2026-12-17

### Window chrome, page panel and tab layout refinement

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 23:04) only contains historical
  `[list:bind] Backdrop.lua` and pre-fix `ctx` entries from older builds.
- **Page panel and padding**: the flat pure-black inset box was replaced with a
  refined page surface (`UI:StyleWindowPanel`) featuring a warm charcoal
  vertical gradient (`windowSurfaceTop` / `windowSurfaceBottom`), a muted 1 px
  bronze edge (`windowEdge`) and a faint top highlight. The panel now sits at
  `14/30/86/16` inside the frame and the 948 px content viewport is inset by
  20 px uniformly on all sides (`contentLeft=34`, `contentRight=50`,
  `contentTop=106`, `contentBottom=36`; window grows to `1032 × 698` so no page
  coordinates change). This gives the page header, setting rows and lists real
  breathing room from panel edges.
- **Top page tabs**: module tabs moved below the native portrait and aligned
  exactly with the content column (`windowTabTop=54`, left `34`, width 948) and
  now sit on the panel top edge. They were redesigned from bordered square
  boxes to borderless tabs: warm muted idle text (`tabText`), translucent warm
  hover fill (`tabHover`), active amber-to-charcoal gradient
  (`tabActiveTop` to `tabActiveBottom`) with a 2 px gold underline and faint top
  highlight. Sub-tabs reuse the same visual language plus a subtle baseline
  divider, replacing the previous boxed sub-tab buttons.
- **Palette/detail polish**: surface and border tokens shifted from neutral
  near-black/white to a warmer charcoal/bronze family with slightly more
  present hairlines; `UI:SetTextureGradient` provides native `SetGradient`
  with a flat fallback so gradient accents degrade cleanly on older clients.
- **Docs/tests**: updated `docs/v2/UI_STANDARD.md` and `COMPONENTS.md`; tests
  now assert token-driven content/backdrop anchors and tab/panel padding
  relationships (31 tests pass, `check_v2.py` passes).

### Close bottom category tab gap under frame

- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` before
  edits; found new `[blocked] UNKNOWN() blocked` entry (saved 2026-12-18
  01:02) from `WarbandMate_Teleport` `CastSpellByName` on spell rows, alongside
  historical old-build entries.
- **Gap fix**: moved the category holder back up by `2px` (`BOTTOMLEFT` y
  offset `2`) so the top edge of the page tabs overlaps the frame bottom border
  like Blizzard's default tabs, removing the visible gap while keeping the
  corrected TOPLEFT alignment and heights.
- **Blocked-action fix**: Teleport spell rows now use a
  `SecureActionButtonTemplate` overlay (`UI:CreateSecureActionRow`) instead of
  calling `CastSpellByName` from insecure code; row hover is forwarded and the
  direct cast path is removed. Item/toy rows keep their existing use behavior.

### Bottom category tabs match system default alignment

- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` before
  edits; only historical old-build entries.
- **Correction**: previous change bottom-aligned the category tabs, which did
  not match Blizzard's default `PanelTabButtonTemplate` behavior. Checked the
  system default in game: selected and unselected tabs share the same top edge
  attached to the frame bottom; the 32px selected tab extends 5px lower than
  the 27px unselected tabs. Category holder moved to frame bottom offset `y=0`
  and tabs restored to TOPLEFT alignment with native 27px unselected height.
- **Tests**: updated category tab anchor assertion; 32 tests pass,
  `check_v2.py` passes.

### Bottom category tab baseline alignment

- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` before
  edits; only historical old-build entries (SavedVariables 2026-12-18 00:42).
- **Cause**: native `PanelTabButtonTemplate` selected tabs are 32 px tall and
  unselected tabs 27 px tall; buttons were anchored TOPLEFT, so unselected tabs
  ended 5 px higher and looked raised. The holder now matches the selected tab
  height (32 px) and all category tabs are anchored BOTTOMLEFT on the shared
  baseline (27 px unselected), keeping selected tabs at their previous top edge
  while lowering unselected tabs correctly.
- **Tests**: added holder height and BOTTOMLEFT baseline assertions; 32 tests
  pass, `check_v2.py` passes.

### Dropdown popup visibility fix

- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` before
  edits; SavedVariables (2026-12-18 00:42) only contains historical old-build
  entries, no current error types.
- **Root cause**: dropdown popup and click blocker were created on `UIParent`
  at `DIALOG` strata with a low frame level derived from the blocker, so they
  rendered underneath the main window (`DIALOG` strata with child frames at
  levels up to +9). The dropdown showed its open border/arrow but the menu was
  invisible behind the window, making every dropdown appear non-functional.
- **Fix**: blocker now uses `FULLSCREEN` strata and the menu uses
  `FULLSCREEN_DIALOG`, above the main window and all its child frames; focus
  popup manager/outside-click closing behavior is unchanged. This fixes the
  Name Suggestions filter dropdowns and all settings dropdowns globally.
- **Tests**: dropdown regression test now asserts menu/blocker strata; 32 tests
  pass and `check_v2.py` passes.

### Remove divider line under top tabs

- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` before
  edits; SavedVariables (2026-12-18 00:37) only shows historical old-build
  entries, no current error types.
- Removed the panel top highlight / top edge line and the active tab top accent
  line; the page panel top edge is now covered with the panel's top surface
  color so the active tab blends seamlessly into the page body without any
  horizontal divider underneath the top tab row.

### Overview metrics meaning and coverage logic

- **User direction**: item level and faction coverage are meaningful for the
  warband character overview, so they are kept and corrected rather than
  removed; the overview should stay a character-status dashboard.
- **Kept / cleaned overview set**: 角色数量、满级角色、平均物品等级、金币总额、
  组合覆盖率、联盟覆盖率、部落覆盖率；removed the low-signal
  Weekly Tracked/Latest Weekly Update/Favorites/Last Zone rows and updated the
  page description to match the actual character overview.
- **Item level fix**: `CollectCurrentCharacter` now uses the equipped average
  item level (second return of `GetAverageItemLevel`, matching legacy
  `Roster:GetItemLevel`) with overall fallback; average continues to exclude
  characters without item-level data.
- **Max-level logic fix**: removed the fallback that treated the highest
  observed level as the level cap; if the real cap is unavailable the row
  dynamically switches to "最高等级 / Highest Level" instead of reporting wrong
  max-level counts.
- **Coverage logic restored from legacy Coverage.lua**: race/class tokens are
  resolved from token, class ID or localized names; race-class buckets track
  the faction(s) of owning characters; `Both` races contribute to both
  Alliance and Horde denominators, and faction coverage only counts characters
  whose faction matches (old records missing faction infer from non-neutral
  race; neutral races require stored faction). This fixes the previous
  102/102 denominator and missed Both-faction combinations.
- **Examples for the old 3-character data**: screenshot displayed 3 classes but
  matrix only showed 2 combos because older saved records lacked race/class
  tokens; new logins now fill race/class/faction, existing records use
  localized-name/classID fallbacks where possible. Missing race on old records
  will backfill automatically after logging that character.
- **Matrix cleanup**: removed the redundant "行：种族 · 列：职业 · 数字：角色数量"
  subtitle, moved the matrix up to align with the left stats panel top (-26),
  and colored class abbreviations by class color.
- **Weekly page consistency**: `CurrentWeeklyDisplay` no longer falls back to
  `entries[1]` and mislabels another character as the current character.
- **Runtime log check**: `tools\Get-WarbandMateLog.ps1 -Last 20 -Full` shows
  only historical old-version entries (saved 2026-12-18 00:01).
- **Verification**: `check_v2.py` passes; all 32 headless tests pass.

### Minimap button roundness, dragging and positioning

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 2026-12-18 00:01) only contains historical
  `[list:bind] Backdrop.lua` and pre-fix `ctx` entries from older builds.
- **Round appearance**: rebuilt `UI:CreateMinimapButton` on the standard
  minimap-button stack: 24 px `UI-Minimap-Background` disc, 18 px icon with the
  circular `TempPortraitAlphaMask` mask (`SetMask` / `SetMaskTexture` /
  `CreateMaskTexture` fallbacks), and a 50 px `MiniMap-TrackingBorder` overlay
  instead of the previous unmasked 20 px square tile with oversized background.
- **Drag & rim placement**: restored the legacy rim-angle positioning
  (`minimapAngle`, default 45°, radius = half minimap + 10 px, square-minimap
  correction and `DISPLAY_SIZE_CHANGED`/`UI_SCALE_CHANGED` repositioning).
  Dragging with the left mouse button now moves the button around the rim
  continuously via cursor angle and persists `settings.minimapAngle`; tooltip
  mentions drag, and left/right click actions stay unchanged.
- **Customization settings**: added `minimapAngle` default in `Storage` and
  `SuiteSettings`; settings page now has a Minimap Button section with a
  0-360° angle slider and a Reset button returning to the default upper-right
  position. Tooltip copy explains left/right click and drag.
- **Verification**: added a regression test for button sizes/scripts, default
  upper-right position, 180° left-rim move, persistence and reset; 32 tests
  pass and `check_v2.py` passes.

### Pixel alignment audit (Overview and window padding)

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 50 -Full`
  before this review; SavedVariables (saved 2026-12-18 00:01) only contains
  historical `[list:bind] Backdrop.lua` and pre-fix `ctx` entries from older
  builds, no new 2.0.0 error types.
- **Uniform panel padding**: page content padding is now exactly `20` px on all
  four sides (`windowContentPaddingX/Top/Bottom=20`; `contentBottom=36` with
  window height `698`) so the 948 px viewport stays centered inside the page
  panel with identical top/bottom/left/right margins.
- **Overview alignment**:
  - account stats panel and class distribution panel now share the same `10` px
    internal text padding (`x=10`, width `448`); class section title-to-panel
    offset is `26` px like the account section (was `22` px).
  - class distribution box height adapts to the estimated text lines instead of
    a fixed `58` px box, removing uneven bottom whitespace.
  - race/class matrix columns are distributed across the full `456` px right
    column (no unused right strip); Chinese race label column narrowed to `84`
    px (English `132` px) for tighter horizontal balance.
  - matrix header and first race row now share the same `15` px vertical pitch
    as subsequent rows (removed the extra 5 px gap under the header).

### Overview cleanup

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 23:04) only contains historical
  `[list:bind] Backdrop.lua` and pre-fix `ctx` entries from older builds.
- Removed the `Favorites & Recent` / `收藏与最近角色` list and its update logic
  from the Overview view; the full roster already lives in the Warband
  Characters view, reducing duplicate content and left-column height.

### Unified business rows across entity lists

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 22:36) still only contains historical
  `[list:bind] Backdrop.lua` and pre-fix `ctx` entries from older builds.
- **Why some lists were name-only**: the v2 component library already had
  character/item/spell/toy/profession/recipe business components, but several
  restored views built ad-hoc `CreateLabel` rows, and mount/pet/transmog only
  had data-less buttons. This pass completes the component layer and migrates
  the affected lists.
- **Component library**: `UI.Data` now resolves `Mount`, `Pet`, `Transmog`
  (and localized class names in `ClassInfo`); `UI/Business.lua` adds
  `CreateMountButton`, `CreatePetButton`, `CreateTransmogButton`,
  `CreateCollectionRow` with `CreateItemRow`/`CreateSpellRow`/`CreateToyRow`/
  `CreateMountRow`/`CreatePetRow`/`CreateTransmogRow`, and extends
  `CreateCharacterRow` with custom `meta`/`rightText`, localized class fallback
  and a `twoLine` layout.
- **Migrated lists**:
  - CharacterData overview favorites/recent, weekly progress (list + hover
    tooltip), gold recent ledger and Ledger by-character now use
    `CreateCharacterRow` (class icon, class-colored name, unified alignment).
  - Ledger record rows show the item icon via `CreateItemButton` when an
    `itemID` is present.
  - Professions skills/records use `CreateCharacterRow` (records in `twoLine`
    mode with restored legacy skill/recipe activity text and timestamp);
    Cooking recipes use `CreateRecipeRow`.
- **Docs & tests**: updated `docs/v2/COMPONENTS.md`, `UI_STANDARD.md` and
  `CONTRACT.md`; added component and populated-character-view regression tests
  (31 tests pass, `check_v2.py` passes on 57 Lua files).

### Restored 1.x feature content in the 2.0.0 modules

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits; SavedVariables (saved 22:36) only contains historical
  `[list:bind] Backdrop.lua` and pre-fix `ctx` error entries from older builds.
  The related source fixes are already in place; `/reload` after deploying is
  needed to verify a fresh 2.0.0 log.
- **AutoInteraction**: restored PvP release-on-combat (`auto.releasePvP`),
  loot/trade confirmation warnings (`auto.confirm` with `lootWarnings`/
  `tradeWarnings`) and resurrection options (`skipCombat`/`skipAfterlife`);
  added stronger summon/invite guards.
- **Quest**: restored auto-accept filters (`skipTrivial`, `skipRepeatable`,
  `skipAccountCompleted`, `requireShift`), auto-turn-in options (`autoGossip`,
  `requireShift`), the combat objective glow panel (`quest.combatGlow`) and
  `quest.share`.
- **Chat**: restored whisper helpers (`chat.whisper`), social shield options
  (`chat.socialShield`), spam filter rules (`chat.spamFilter`), no-fade
  (`chat.noFade`) and arrow-key navigation (`chat.arrowKeys`).
- **StatsPanel**: restored attribute rows (strength, agility, intellect, armor,
  crit, haste, mastery, versatility, speed) plus movable panel width/opacity
  sliders and persisted position.
- **Tooltip**: restored item level/sell price (`tooltip.itemInfo`), mount/pet/toy
  collection status (`tooltip.collections`), warband member info
  (`tooltip.player`), and currency/quest/achievement IDs.
- **Characters/Overview/Names**: restored account overview coverage bars
  (overall/Alliance/Horde), class distribution and race-class matrix, character
  filters (faction/class/sort/favorites-only), favorite/remove-record actions and
  notes; restored the curated bilingual name catalog with theme/faction/culture/
  class filters, explanation detail panel and copy actions via new
  `Modules/NameCatalog.lua` and `Modules/GameData.lua` data modules.
- **Leveling companion**: restored a movable floating leveling HUD
  (`leveling.hud`) showing level, XP, rested XP, XP/hour, session XP, level time
  and session levels, with per-row visibility options and persisted position.
- **Fishing companion**: restored a movable floating fishing panel
  (`fishing.hud`) showing session casts, catches, catch rate, elapsed time, best
  catch and zone, with per-row visibility options and persisted position.
- **Macros companion**: restored the built-in bilingual macro catalog
  (`macros.catalog`, 104 templates) with category/class/spec/race filters,
  current-character filter, body preview/notes/tags, copy support and in-game
  macro creation/overwrite (with combat guard) through new `CatalogData.lua`,
  `Catalog.lua` and `CatalogView.lua`.
- **Intentionally not ported**: the legacy Auctionator price service (v2 uses
  the built-in Ledger market data), direct manipulation of protected Blizzard
  HUD/action-bar frames, legacy profile character-setup/sync data model, and
  Fishing automation loops (auto-cast/auto-loot/auto-equip), which conflict
  with the v2 companion designs or would bypass combat-lockdown and
  guarantee rules. These can be revisited as opt-in follow-ups if still needed.
- **Verification**: `python scripts\check_v2.py` passes (57 Lua files) and
  `lua tests\v2\run.lua` passes all 29 tests, including a new test that
  enables, fires events for and disables every module feature.

### Compact system-style settings with hover descriptions

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 5 -Full`
  before edits; SavedVariables (saved 21:49) still only contains the persisted
  21:29 `[list:bind]`/ctx historical entries from the pre-fix build, already
  fixed in source. No new error type. `/reload` after deploy is required to flush
  a fresh log.
- **Compact rows**: `Settings/Renderer.lua` now renders every setting as a
  single-line `UI:CreateSettingRow` (feature 28, option 26, slider 36, header
  26) with subtle bottom hairlines and a `rowHover` highlight. Inline setting
  descriptions are removed by default, increasing information density.
- **Hover title + description**: hovering a setting label area or its control
  shows a structured tooltip with the setting title and description (system
  settings style). `UI` structured tooltips gained a wrapped `description` body
  line under the title (`HasTooltipContent` + `EnsureTooltipPanel` +
  `ShowStructuredTooltip` updated).
- **Contextual toggle placement**: top-level features and standalone custom
  booleans place the checkbox before the title; nested boolean options place it
  after the title, right-aligned to the control column. `toggleSide =
  "before"|"after"` can override per feature/option/control.
- **Row component**: added `UI:CreateSettingRow` (`AddHoverLabel`,
  `AddHoverTarget`, `SetHoverTooltip`) to the host UI library and documented it
  in `docs/v2/COMPONENTS.md` / `docs/v2/UI_STANDARD.md`; added row-size tokens
  `settingHeaderHeight=26`, `settingRowHeight=28`, `settingRowCompact=26`,
  `settingRowSlider=36` to `UI.Style.sizes`.
- **Tests**: extended renderer regression test (compact heights, hover-only
  descriptions, feature vs option toggle side, hover tooltip title/description)
  and structured tooltip test (description shown then cleared); 28 tests pass.

### UI polish from screenshot review (2026-12-17)

- **Runtime log check**: ran `tools\Get-WarbandMateLog.ps1 -Last 20 -Full`
  before edits. The SavedVariables file (saved 21:49) still lists the persisted
  21:29 entries (`[list:bind]` and the pre-fix `ctx` feature errors) from the
  50-entry ring buffer; no new error type was added. The corresponding source
  fixes remain in `UI/Business.lua`, `InterfaceConfig.lua` and `MapConfig.lua`.
  `/reload` after this deploy is required to flush a fresh log.
- **Main window clipping**: content viewport and backdrop were anchored with
  negative bottom offsets relative to the frame's bottom-right, extending
  outside the frame behind/below the native category tabs (visible in Loot rows
  and page scrollbars). They now anchor inside the frame (`content` left 18 /
  right 34 / top 82 / bottom 12; backdrop inset 4 px) using shared
  `Style.spacing` tokens; lists and scroll frames clip inside the window.
- **Settings value sync bug**: `Settings/Renderer.lua` `RegisterEntry`
  overwrote each entry's own getter/setter with the synthetic control's nil
  getters, so every toggle/dropdown/slider/input synced as nil — dropdowns
  displayed blank, sliders reset to minimum, checkboxes showed unchecked, and
  inputs emptied. Registration now keeps the entry getter/setter and `Sync()`
  displays stored values (`全部聊天窗口`, `50 条`, `200 条`, checked defaults).
- **Settings layout & controls**: option value labels/descriptions now share the
  child-toggle indentation (`optionIndent`), descriptions stay inside the text
  column, single-line titles disable wrap, checkboxes default to 20 px, sliders
  gained visible `sliderTrack`/`sliderFill` tokens, accent thumb hover and a
  20 px numeric input; dropdown text is explicitly token-colored with a ▼/▲
  state glyph.
- **Lists, rows & scrollbars**: `CreateCharacterRow` now disables wrapping and
  clamps meta width so class/level text cannot wrap under the row; slim
  scrollbars use 5 px width, 24 px minimum thumb, accent hover/drag states and
  anchor to the scroll frame's top/bottom (so Loot/settings scrollbars follow
  the viewport). Loot records now store `itemID`/`icon`/`link` from
  `GetLootSlotInfo`/`GetLootSlotLink` so item icons render instead of question
  marks (legacy records without IDs show a neutral bag placeholder).
- **About diagnostics**: latest error text is now inside an inset card instead
  of raw red text on the content backdrop.
- **StatsPanel/runtime**: StatsPanel third argument signature fix and the
  Chat/InterfaceConfig `ctx` fixes are already active; no new current-build
  errors in this check.
- **Docs & tests**: updated `docs/v2/UI_STANDARD.md` and
  `docs/v2/COMPONENTS.md`; added a regression test for renderer option sync,
  control indentation, slider fill and content-viewport bounds (28 tests pass).

### Runtime error fixes and main-frame polish

- **Runtime log check (2026-12-17 21:26, 2.0.0)**: fixed all current-version
  entries:
  - `[list:bind] Backdrop.lua:412 bad argument #1 to 'SetVertexColor'`: caused
    by `UI/Business.lua` passing a color table directly to `SetBackdropColor`;
    removed the direct color calls so cards use `CreateCard` state colors.
  - `[feature:nameplates:...] attempt to index local 'ctx' (a nil value)`:
    `InterfaceConfig.lua` (19 features) and `MapConfig.lua` (6 features) declared
    `activate = function(_, ctx)` instead of the contract's `activate(ctx)`;
    all 25 signatures corrected. Added a regression test that enables/disables
    every interface/map feature through `Lifecycle` and asserts no errors.
- **Main window panel icon**: `PortraitFrameTemplate` portrait ring was empty;
  now sets the addon icon via `SetPortraitToAsset` (with texture fallback) and
  sets the window title through both `SetTitle` and `TitleText`.
- **Tab strip (bottom category tabs + top page tabs + sub-tabs)**: bottom
  category tabs restored to the native `PanelTabButtonTemplate` +
  `PanelTemplates_SelectTab/DeselectTab` (they belong to the outer frame
  structure); top page tabs and sub-tabs use self-drawn backdrop surfaces
  (`surfacePanel` normal, `surfaceHover` hover, `surfaceSelected` active with
  accent border/text and bottom accent indicator, muted disabled).
- **Small icon**: minimap button rebuilt with the native circular minimap
  background (`UI-Minimap-Background`), centered icon, native hover highlight,
  placed dynamically on the bottom-left minimap rim, with left-click toggle and
  right-click suite settings.

### Unified internal GUI library refactor (P0–P2)

- **Runtime log check**: ran `tools/Get-WarbandMateLog.ps1 -Last 20 -Full`; the
  SavedVariables log is stale (2026-12-16 21:59, logged by legacy v1.6.26,
  1209 min old) and contains only old `blocked`/`UNKNOWN_TRANSFER`/event
  entries. No current 2.0.0 source handlers exist for `VOID_TRANSFER_DONE` or
  the old blocked paths, so no 2.0.0 code fix was applicable. `/reload` after
  deploying to verify a fresh 2.0.0 log.
- **Single style**: removed native small-control templates and replaced them
  with self-drawn simplified `BackdropTemplate` controls (buttons, tabs,
  checkboxes, inputs, search boxes, text areas, dropdowns, scrollbars, sliders,
  tooltips). Native templates remain only for large window shells.
- **Style tokens**: consolidated dark restrained palette, accent/active states,
  tile states, motion timings, density tokens (tile 40 / gap 25/20) and version
  background registry (`Style.backgrounds` + validated
  `RegisterVersionBackground`/`ApplyVersionBackground`).
- **New content components**: `CreateIconTile`, `CreateIconGrid` (auto columns,
  recycled tiles, state visuals, tooltips, scroll/selection status),
  `CreateProgressStat`, `CreateSectionHeader`/`CreateSubHeader` (capsule progress
  + optional version backgrounds), structured `AttachTooltip` (title/status/
  fields/cost/badges/preview/footer, max-height internal scroll, flip/clamp,
  pooled fields, owner-hide cleanup).
- **Scroll & state**: slim scrollbar sync scheduled after layout/content
  changes; `status` tables on scroll frames/lists/grids with normalized scroll
  and selection keys; `SetData` preserves scroll/selection instead of jumping to
  top; settings renderer stores scroll in `module.viewState.settings`.
- **Inputs & links**: `lasttext`/suppress guards prevent programmatic `SetText`
  callback loops; disabled inputs clear focus and block callbacks; optional
  `acceptLinks` drag-in item/spell/macro links (`GetCursorLinkText` /
  `InsertCursorLink`); `SetTextSilent`.
- **Dropdown & focus manager**: max-height scrolling popup, disabled items,
  pooled row cleanup, `onOpen`/`onClose`, `Close`; shared
  `UI:SetFocus/ClearFocus/SetActivePopup/CloseActivePopup`; opening another
  popup, switching tabs or hiding the window closes the previous popup.
- **Slider upgrade**: inline numeric edit box, min/max labels, mouse-wheel
  stepping, step snapping, percent formatting, `onCommit`, `_syncing` guards,
  `Enable`/`Disable` aliases; settings renderer uses the composite slider.
- **Settings predicates**: `hidden` (evaluated on build), runtime `disabled`,
  button `confirm` dialog support and input `validate` with rejection feedback.
- **Window & tabs**: main window position saved to
  `WandbandMateDB.settings.windowPosition`, restored/clamped on creation;
  category/module/sub tabs measure text via `UI:MeasureText` and auto-fit one
  row (fixes UTF-8 byte-length widths and upward-wrapping rows).
- **Profiles**: observable hooks via `ns.ProfileHooks`
  (`saved/applied/copied/deleted/backupCreated/backupRestored/backupDeleted/
  imported/reset`), `ns.ProfileOps`, copy action in saved list, automatic backup
  before import when enabled, reset-settings operation, versioned export
  `WARBANDMATE_PROFILES_V2` with checksum (V1 import remains supported).
- **Docs & tests**: updated `docs/v2/COMPONENTS.md`, `UI_STANDARD.md`,
  `ARCHITECTURE.md`, `CONTRACT.md`; added headless tests for status tables,
  input guards/links, dropdown behavior, slider, structured tooltip, section
  headers/backgrounds, settings predicates, window persistence/tab measurement
  and profile hooks/export/import.

## 2.0.0 - 2026-12-17

WarbandMate 2.0.0 is a full rewrite of the suite under `addons/`. It is a breaking
release: old 1.x folders, APIs and SavedVariables are not migrated.

### Highlights

- New host (`addons/WarbandMate`) with a single main window, category/page tab
  strips, an embedded settings renderer and shared UI components.
- New plugin API v1 (`WarbandMateAPI`): `DefineModule`, services, commands,
  events, feature lifecycle contexts, storage helpers and UI accessors.
- Feature modules are defined declaratively (manifest: views, features, options,
  controls, keywords, category, commands) and finalized through the registry.
- Unified in-window settings: every module renders its settings inline (view
  modules get a `设置` sub-tab, config-only modules show settings directly).
  Settings are no longer registered as separate ESC categories.
- Search across pages, features, options and controls with `/wm search <text>`.
- Built-in host pages: overview, characters, names, weekly progress, gold,
  profiles, profession workspaces (blacksmithing, engineering, alchemy,
  enchanting, herbalism, mining, leatherworking, tailoring, jewelcrafting,
  inscription, skinning), tooltips, action bars, unit frames, resource bars,
  nameplates, minimap, world map, gear and item level, stats panel, camera and
  display, UI elements, loot, vendor, auto interaction, chat and social, quests,
  about and suite settings.
- Companion add-ons (8): Inventory (`inventory`), Fishing (`fishing`), Cooking
  (`cooking`), Archaeology (`archaeology`), Leveling (`leveling`), Macros
  (`macros`), Teleport (`teleport`) and Waypoints (`waypoint`).
- Terminology and localization cleanup: official add-on categories, short page
  titles and localized user-facing strings; removed legacy names and APIs.
- Error log stores the last 50 errors in `WarbandMateDB.errors`; `/wm errors`
  shows, clears or copies them.

### Breaking changes / migration

- Remove all old `WarbandMate*` folders from
  `Interface/AddOns` and install the v2 folders from this repository's `addons/`.
- Delete or reset old `WTF/Account/<account>/SavedVariables/WarbandMate*.lua`
  files. v1 settings, profiles and data are not imported.
- Legacy plugin APIs (`RegisterPlugin`, `CreateFeatureModule`,
  `RegisterSettingsOptions`, `EmbedSettings`, `DataHub`, `TAB_META_BY_ID`,
  `OpenEnhancements`) and old brand names are gone.
- Only the `/wm` command surface is supported; old per-addon slash commands are
  not part of v2.

### Standard UI component library

- Added modern flat WoW-style design tokens (surfaces, borders, states, sizes,
  spacing, semantic colors) in `UI/Style.lua`.
- Rewrote `UI/Components.lua` as an opts-table standard GUI library: Panel,
  Label, Heading, Divider, Button (variants/sizes/loading), IconButton,
  Checkbox, Input, SearchBox, TextArea, Slider, Dropdown, Tabs, Toolbar, List
  (hover/selection/zebra/emptyText), Table (sortable columns, formatters),
  Card, ProgressBar, Badge, EmptyState, ConfirmDialog, Viewer/Copy window and
  Tooltip helpers.
- Added `UI/Data.lua` (formatting and Item/Spell/Toy/Class/Quality/Currency/
  Recipe resolvers with localized fallbacks) and `UI/Business.lua`:
  CharacterRow, ItemButton, SpellButton, ToyButton, MoneyFrame,
  ProfessionRow, RecipeRow.
- Migrated all host modules and all 8 companion view layers to the standard
  component API; removed raw `CreateFrame`/`CreateFontString` and direct
  Style font/color access from business code. `UI/Window.lua` and
  `Settings/Renderer.lua` now use the same components with modern flat layout.
- `check_v2.py` enforces component discipline (no raw widget creation or
  non-standard helper names outside `UI/`).
- Runtime log checked before changes: newest entries remain stale from v1.6.26;
  `/reload` after deploying this build is required to verify v2 in game.

### Engineering

- Added `tests/v2/stub.lua` and `tests/v2/run.lua` headless Lua 5.4 tests.
- Added `scripts/check_v2.py` static validation (TOC/files/syntax/terminology).
- Rewrote packaging in `scripts/package_v2.sh` (with `scripts/package.sh`
  delegating to it); archives go to `dist/WarbandMate-2.0.0.zip`.
- Updated `tools/deploy.ps1` to deploy from `addons/` and purge installed
  `WarbandMate*` folders before copying.
- Added CI, governance docs, `.editorconfig`, `.luacheckrc` and v2 docs.
- Runtime log check before v2 work (2026-12-17): installed `1.6.27`, newest logged
  entries belonged to `1.6.26` (`UNKNOWN() blocked`, legacy `VOID_TRANSFER_DONE`
  registration and `Frame:UnregisterEvent() blocked`); those legacy paths no longer
  exist in v2. After deploying 2.0.0, `/reload` is required to flush SavedVariables;
  re-run `tools/Get-WarbandMateLog.ps1 -Last 20 -Full` to confirm zero v2 errors.
- Headless v2 tests: 13 passed (manifest shape, all 43 module views and settings pages
  built/refreshed, lifecycle cleanup, storage round-trip, SavedVariables separation,
  search/commands, error log). `check_v2.py` and `luac -p` over 48 Lua files pass.
