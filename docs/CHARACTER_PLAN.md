# WarbandMate Character 2.0 规划

## 实现状态（1.0.0）

已实现并通过离线 harness：

- `Data.specs` 39 专精 + `specByID` / `specsByClass` / `specsByRole` / `GetSpecName` / `GetSpecRole`
- `Data.slots` 16 个装备槽 + `GetSlotName`
- `Snapshot.lua` 采集装备、货币、宝库、名望、M+、PvP；所有 API pcall 容错，无数据时保留旧快照
- `UI_Characters.lua` 筛选 / 排序 / 收藏 / 快照详情双页
- `Coverage.lua` 专精与职责统计；`UI_Gaps.lua` 双模式；`UI_Overview.lua` 账号汇总
- `Core.lua` DB schema v4（角色收藏初始化、角色页视图设置）
- `WarbandMate.toc` 已加入 `Snapshot.lua`（Core 之后、Roster 之前）
- `README.md` / `CHANGELOG.md` 已更新到 1.0.0

已延后：

- 附魔缺失检测（当前 `missingEnchants` 恒为空数组，避免 tooltip 扫描开销）
- 套装件数依赖 `C_Item.GetItemInfo` 返回的 setID；取不到时显示 0
- 货币识别使用名称关键词，客户端改名时可能漏识别

## 目标

把 WarbandMate 从“角色名册 + 覆盖统计”升级为“多号玩家日常决策面板”，优先补齐最高频、低风险的缺口：

1. 角色筛选 / 排序 / 收藏
2. 每部位装备快照与基础装备审计
3. 专精 / 职责覆盖
4. 宝库、货币、名望、M+、PvP 快照
5. 账号级汇总（金币、装等、职责分布）

不包含：天赋方案应用、点击施法、冷却管理器、战团银行、装备历史曲线、组队覆盖分析。这些进入后续阶段。

## 一、统一专精数据

`Data.lua` 增加：

- `Data.specs`：全部可玩专精（id、class、nameZh、nameEn、role）
- `Data.specByID`
- `Data.specsByClass`
- `Data.specsByRole`
- `Data:GetSpecName(specID)`
- `Data:GetSpecRole(specID)`

`Macros.lua` 已改为复用 `ns.Data.specs`，不再维护第二份专精表。

## 二、角色快照数据契约

新增 `Snapshot.lua`，由 `Roster:RecordCurrentCharacter` 在登录/更新时调用：

```lua
if ns.Snapshot then
    ns.Snapshot:Capture(char)
end
```

`char.snapshot` 结构：

```lua
{
    at = time(),
    gear = {
        equippedIlvl = number,
        slots = {
            { slotID, slot, itemID, name, link, icon, ilvl, quality },
            ...
        },
        lowestSlots = { { slot, ilvl }, ... }, -- 3 个
        tierPieces = number,
        tierSetID = number?,
        missingGems = { "Head", ... },
        missingEnchants = { "Back", ... }, -- 尽力而为
    },
    currencies = {
        { key, name, quantity, max, icon, weekly, weeklyMax },
        ...
    },
    vault = {
        hasRewards = boolean,
        activities = {
            { type, label, threshold, progress, rewardIlvl, claimed },
            ...
        },
    },
    renown = {
        { factionID, name, level, maxLevel, progress },
        ...
    },
    mythicPlus = { score = number },
    pvp = {
        { bracket, rating },
        ...
    },
}
```

要求：

- 所有字段可缺省；旧角色没有 `snapshot` 时 UI 不能报错
- 所有 API 调用必须 pcall，单个 API 失败不影响其他部分
- 快照记录 `at`，UI 显示“快照时间”
- 不实时刷新；只有登录/手动刷新时更新
- 不写入任何受保护状态

### 装备

- 遍历 `Data.slots` 的 16 个装备槽（头/颈/肩/胸/腰/腿/脚/腕/手/双戒指/双饰品/背/主副手），跳过衬衣与战袍
- `GetInventoryItemID` / `GetInventoryItemLink` / `C_Item.GetItemInfo`
- `GetAverageItemLevel()` 取平均装等
- 计算最低 3 个部位
- 套装：通过物品 setID / 套装信息统计件数（API 不支持时留空）
- 宝石：`C_Item.GetItemGem` 或等效 API（已废弃的 `GetItemGem` 需要兼容层）
- 附魔：如无法直接读取，使用 tooltip 扫描或暂留空数组，不阻塞主流程

### 货币

- 使用 `C_CurrencyInfo.GetCurrencyListSize()` + `GetCurrencyListInfo(index)` 扫描货币列表
- 通过名称关键词/已知 ID 识别：Valorstones、纹章（Weathered/Carved/Runed/Gilded）、Catalyst、Honor、Conquest、Coffer Key、Profession Knowledge
- 名称匹配需同时兼容 zhCN/enUS；找不到就跳过
- 最多保存 12 个常用货币，避免 SavedVariables 膨胀

### 宝库

- `C_WeeklyRewards.GetActivities()` / `GetActivities(type)`
- `C_WeeklyRewards.HasAvailableRewards()`
- 保存 activity 的 threshold/progress/type/index/label/reward；`type` 对应 `Enum.WeeklyRewardChestThresholdType`（1 活动 / 2 PvP / 3 团本 / 6 世界）
- 无法读取时返回 `vault = nil`

### 名望 / M+ / PvP

- 名望：遍历 `C_MajorFactions` 已解锁阵营，保存 level/maxLevel/progress
- M+：`C_ChallengeMode.GetOverallDungeonScore()`
- PvP：`GetPersonalRatedInfo` / `C_PvP` 等，按 bracket 保存；取不到就留空

## 三、角色 UI

`UI_Characters.lua` 增加：

- 筛选：阵营、职业、职责、仅收藏、仅满级
- 排序：默认、装等、金币、最后登录、等级、名称、宝库
- 收藏星标：点击 `☆/★` 切换 `char.favorite`，不触发选中
- 角色行显示职责、宝库状态
- 详情页追加：
  - 快照时间
  - 装备摘要：平均装等、最低部位、套装件数、缺宝石
  - 货币摘要
  - 宝库摘要
  - 名望摘要
  - M+ / PvP
- 无快照时显示“登录该角色后更新”

## 四、覆盖与总览

`Coverage.lua`：

- 保留种族×职业
- 增加 `specCounts`、`roleCounts`、`missingSpecs`
- 按专精 / 职责统计当前角色

`UI_Gaps.lua`：

- 模式切换：种族×职业 / 专精×职责
- 专精模式显示所有专精的覆盖与缺失，可按职责筛选

`UI_Overview.lua`：

- 账号总金币
- 平均装等
- 宝库可领角色数
- 职责分布（坦克/治疗/输出）
- 保留现有职业分布与矩阵

## 五、智能体拆分

> 1.0.0 实施备注：并行子智能体因账号配额中断，本轮由 Lead 按同一契约直接实现三个工作包，接口与文件边界保持不变。

### Agent A：Snapshot.lua

文件：`WarbandMate/Snapshot.lua`（新建）

- 实现 `ns.Snapshot:Capture(char)`
- 按上述契约写入 `char.snapshot`
- 不修改任何现有文件
- 输出接口说明和兼容性注记

### Agent B：UI_Characters.lua

文件：`WarbandMate/UI_Characters.lua`（重写/增强）

- 筛选、排序、收藏、详情快照区块
- 只使用 `char.snapshot` 契约，不依赖 Snapshot 内部实现
- 不修改 Localization/TOC/其他文件
- 使用计划中约定的 `WM_CHARACTERS_*` 键

### Agent C：Coverage + Gaps + Overview

文件：`WarbandMate/Coverage.lua`、`WarbandMate/UI_Gaps.lua`、`WarbandMate/UI_Overview.lua`

- 专精 / 职责覆盖
- 账号总金币/平均装等/宝库可领/职责分布
- 不修改 Localization/TOC/其他文件
- 使用 `ns.Data.specs` 和计划约定的 `WM_GAPS_*` / `WM_OVERVIEW_*` 键

### Lead

- `Data.lua` 专精表（已完成）
- `Macros.lua` 专精表复用（已完成）
- `Roster.lua` 调用 Snapshot、收藏默认值
- `Core.lua` 默认字段/迁移
- `Localization.lua` 新增键
- `WarbandMate.toc` 加载顺序
- `README.md` / `CHARACTER_PLAN.md`
- 集成测试、打包

## 六、集成顺序

1. Lead 先提交 Data/Roster/Core/Localization/TOC 基础
2. Agent A 并行实现 Snapshot
3. Agent B 并行实现 UI_Characters
4. Agent C 并行实现 Coverage/Gaps/Overview
5. Lead 合并、补缺失键、跑语法/数据/UI 测试
6. 更新 README、版本、zip

## 七、验收标准

- [x] 旧角色无 snapshot 时所有页面正常（离线 harness 覆盖 schema 3→4 迁移）
- [x] 登录角色后生成 snapshot，至少包含装备槽位、平均装等、宝库、货币（可用时）
- [x] 角色筛选/排序/收藏持久化
- [x] 详情页显示快照数据，缺字段不报错
- [x] 专精/职责覆盖统计正确
- [x] 总览显示总金币、平均装等、宝库可领、职责分布
- [x] 所有 Lua 语法通过，模拟 UI 测试通过
- [x] API 全部缺失时不产生 Lua 错误（degraded harness）

仍待在游戏内验证：真实物品链接/套装 setID、货币名称关键词、宝库 activity 字段、名望阵营 API、PvP 分档评级。
