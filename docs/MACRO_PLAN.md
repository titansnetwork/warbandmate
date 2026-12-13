# WarbandMate 常用宏库设计规划

## 1. 目标

为 WarbandMate 增加一个“常用宏库”：

- 覆盖日常/团本/PvP 最常用的宏：打断、焦点、爆发、取消与释放、防御、解控、治疗、驱散、种族技能、通用工具
- 按**职业、专精、种族、场景**组织，默认只显示当前角色可用的宏
- 支持预览、复制宏内容、直接在游戏内创建宏
- 不自动执行任何宏，不修改动作条，不替玩家做战斗决策

## 2. 为什么需要按职业/专精/种族区分

魔兽世界的宏是纯文本命令，不能跨职业套用：

- 打断技能按职业不同：法师 Counterspell、战士 Pummel、盗贼 Kick、死骑 Mind Freeze 等
- 同一职业不同专精也可能不同：暗牧有 Silence，神牧/戒律没有常规打断；鸟德是 Solar Beam，野德/守护是 Skull Bash
- 爆发技能按专精不同：火焰法师 Combustion、冰霜法师 Icy Veins、奥法 Arcane Surge
- 治疗/驱散技能按专精不同：奶德 Nature's Cure、奶萨 Cleanse Spirit、织雾 Detox
- 种族主动技能独立于职业：血精灵 Arcane Torrent、兽人 Blood Fury、矮人 Stoneform、暗夜精灵 Shadowmeld 等

因此数据模型允许条目声明：

```lua
classes = { "MAGE" }          -- 不填 = 全职业
specs   = { 63 }              -- 不填 = 全专精
races   = { "BloodElf" }      -- 不填 = 全种族
```

界面按当前角色上下文过滤：

- 职业：`UnitClass("player")`
- 专精：`GetSpecializationInfo(GetSpecialization())`
- 种族：`UnitRace("player")` 的 raceFile
- 默认开启“仅显示当前角色可用”，避免把其他职业的宏误创建

## 3. 宏系统约束

### 3.1 硬限制

- 宏内容最长 **255 字符**
- 宏名称最长 **16 字符**（界面限制）
- 账号宏上限约 **120**，角色宏上限约 **18**（以当前客户端常量为准）
- `CreateMacro`、`EditMacro`、`CreateMacro` 相关内容在战斗中受限
- 宏只能保存文本，不能由插件代为执行

### 3.2 条件语法

常用条件：

- `[@focus,harm,nodead]`：焦点是敌对且未死亡
- `[@mouseover,harm,nodead]`：鼠标指向是敌对且未死亡
- `[@target,harm,nodead]`：当前目标是敌对且未死亡
- `[known:SpellName]`：已学会某技能；用于一键爆发/种族技能自动跳过未学会的行
- `[form:1/2]`：德鲁伊猫/熊形态
- `[mod:shift]`、`[mod:ctrl]`：修饰键
- `[combat]` / `[nocombat]`：战斗状态
- `[channeling]` / `[nochanneling]`：引导状态

### 3.3 技能名称与逗号

`[known:Storm, Earth, and Fire]` 会被解析成多个条件，因此名称含逗号的技能（踏风武僧的 Xuen / Yu'lon / Niuzao / Storm, Earth, and Fire）不放进 `[known:]` 条件，而是用**专精标签 + 独立条目**。这也是为什么武僧、德鲁伊的爆发被拆成专精条目。

## 4. 分类体系

| 分类 | 内容 |
|------|------|
| 打断 | 各职业单体打断、鼠标指向/焦点/目标优先级、暗牧沉默、鸟德日光术、术士宠物打断 |
| 焦点 | 设置焦点、清除焦点、焦点目标的目标 |
| 爆发 | 饰品、种族爆发、各职业一键爆发；按已学会技能触发 |
| 取消 / 释放 | 停止施法、停止攻击、释放灵魂、取消坐骑/载具、取消免疫/保护/形态 |
| 防御 / 解控 | 盾墙、冰封之韧、生存本能、业报之触、黑曜鳞片、疾影、斗篷 |
| 治疗 / 驱散 | 六治疗专精鼠标指向治疗与驱散、法师解诅咒 |
| 通用 / 位移 | 随机偏好坐骑、炉石、假死、消失 |
| 种族技能 | 各同盟/核心种族主动技能，按 `races` 标签过滤 |

## 5. 关键宏设计

### 5.1 智能打断

统一优先级：

```text
鼠标指向 > 焦点 > 当前目标
```

模板：

```text
#showtooltip <Spell>
/stopcasting
/cast [@mouseover,harm,nodead][@focus,harm,nodead][] <Spell>
```

- `/stopcasting` 先停止自己的读条，避免“正在施法”导致打断失败
- `[]` 是最后的目标回退
- 鼠标指向优先适合团本/大秘境快速切目标
- 焦点优先适合需要长期盯住关键怪

### 5.2 自动焦点

```text
/focus [@mouseover,harm,nodead][@target,harm,nodead]
```

- 鼠标指向敌人优先，否则当前目标
- 另有清除焦点、焦点目标的目标
- 不与“焦点打断”共用一个宏，避免误设焦点

### 5.3 一键爆发

```text
#showtooltip
/use 13
/use 14
/cast [known:Combustion] Combustion
/cast [known:Icy Veins] Icy Veins
/cast [known:Arcane Surge] Arcane Surge
```

- 饰品位 13/14 不占 GCD
- `[known:]` 让不同专精只触发自己学会的技能
- 同一专精如果同时学会替代技能（如 Berserk / Incarnation），建议删掉多余行
- 种族爆发单独一条：Blood Fury / Berserking / Ancestral Call / Fireblood，全部用 `[known:]` 判断

### 5.4 取消与释放

- `/stopcasting`：停止当前施法
- `/stopattack`：关闭自动攻击
- `/release`：死亡后释放灵魂
- `/dismount`：取消坐骑
- `/leavevehicle`：离开载具
- `/cancelaura Ice Block` 等：取消免疫/保护
- `/cancelform`：取消德鲁伊形态
- `/cancelaura Ghost Wolf`：取消幽魂之狼

这类宏不涉及技能循环，但仍需注意：取消保护/免疫会改变战斗状态，建议先用木桩或低风险场景测试。

### 5.5 治疗 / 驱散

```text
/cast [@mouseover,help,nodead][] Flash Heal
```

- 鼠标指向友方优先，否则当前目标
- `help,nodead` 防止把治疗/驱散打到敌人或尸体上
- 驱散技能按专精标注，避免神牧/暗牧等不适用专精误创建

## 6. 种族技能兼容

种族主动技能被单独建模：

```lua
races = { "BloodElf" }
```

覆盖：

- 血精灵：Arcane Torrent（范围沉默/回资源）
- 牛头人：War Stomp（范围眩晕）
- 暗夜精灵：Shadowmeld（潜行/脱战）
- 亡灵：Will of the Forsaken（解恐惧/魅惑/睡眠）
- 矮人：Stoneform（解中毒/疾病/流血）
- 侏儒：Escape Artist（解定身/减速）
- 德莱尼：Gift of the Naaru（治疗）
- 狼人：Darkflight（冲刺）
- 地精：Rocket Jump（跳跃）
- 虚空精灵：Spatial Rift（裂隙传送）
- 光铸德莱尼：Light's Judgment（地面伤害/治疗）
- 黑铁矮人：Fireblood（解异常 + 主属性）
- 库尔提拉斯人：Haymaker（击晕/击退）
- 机械侏儒：Hyper Organic Light Originator（分身）
- 兽人：Blood Fury（攻强/法强）
- 巨魔：Berserking（急速）
- 玛格汉兽人：Ancestral Call（主属性）
- 赞达拉巨魔：Regeneratin'（持续回血）
- 狐人：Bag of Tricks（伤害/治疗）
- 熊猫人：Quaking Palm（迷惑）
- 龙希尔：Tail Swipe（击退）
- 土灵：Azerite Surge（引导伤害/治疗）

种族技能与职业宏解耦：创建时按 `races` 过滤；爆发宏中的种族行用 `[known:]` 自动跳过不适用种族。

## 7. 安全设计

- **不自动执行**：宏只写入游戏宏界面，不绑定按键、不放入动作条
- **不替换动作条**：创建宏不会改动现有动作条布局
- **同名确认**：`RM ` 前缀宏已存在时弹出确认，不静默覆盖
- **战斗限制**：创建/覆盖宏前检查 `InCombatLockdown()`
- **长度检查**：名称/内容超限直接拒绝，避免客户端截断
- **可回滚**：宏属于“配置档”的一部分，导入/回滚前会自动备份
- **不删除**：不删除配置外的宏；只创建/覆盖同名的 `RM ` 宏

## 8. 数据与界面

### 数据

`WarbandMate_Macros/Macros.lua`：

- `Macros.categories`
- `Macros.specs`
- `Macros.entries`
- `GetFiltered(category, classToken, specID, raceToken)`
- `IsCompatible`
- `Create(entry, overwrite)`
- `Copy(entry)`

每条宏：

```lua
{
    id, name, category, body, description,
    classes, specs, races,
    macroName, notes, icon
}
```

### 界面

`WarbandMate_Macros/UI.lua`：

- 分类按钮（全部/打断/焦点/爆发/取消/防御/治疗/通用/种族）
- 职业选择、专精选择
- “仅显示当前角色可用”开关
- 列表 + 详情（宏内容、说明、适用标签）
- 复制宏 / 创建宏 / 放大编辑
- 同名覆盖确认

`WarbandMate_Macros/Editor.lua`：

- 放大编辑窗口
- 字符计数（255）
- 只读高亮预览
- 常用片段插入

## 9. 验证清单

- [ ] 宏库加载无 Lua 报错
- [ ] 当前角色过滤正确（职业/专精/种族）
- [ ] 分类筛选正确
- [ ] 复制宏内容成功
- [ ] 创建宏后出现在游戏宏界面
- [ ] 同名宏弹出覆盖确认
- [ ] 战斗中创建宏被拒绝
- [ ] 超过 255 字符/16 字符名称被拒绝
- [ ] 不同专精/种族条目标签正确
- [ ] 创建后拖到动作条测试实际效果

## 10. 后续扩展

- PvP 专用：arena1/2/3 焦点、鼠标指向控制、取消施法骗打断
- 按专精更细的爆发序列（castsequence）
- 鼠标指向/焦点/目标三合一的治疗与控制矩阵
- 宏与配置档联动：一键创建整套当前角色宏
- 技能 ID 回退：当技能改名时按 spellID 尝试恢复
- 点击施法、冷却管理器、天赋方案（不属于宏库范围）
