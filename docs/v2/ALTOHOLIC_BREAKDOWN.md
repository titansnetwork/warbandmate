# Altoholic 全页面与信息展示拆解

> 分析对象：CurseForge 项目 [Altoholic](https://www.curseforge.com/wow/addons/altoholic)（作者 Thaoky）
> 核对来源：CurseForge 页面说明 + 官方源码仓库 `Thaoky/Altoholic_Retail`（当前版本 12.1.007，Interface 120105）
> 说明：CurseForge 网页有 Cloudflare 拦截，以下结构以官方源码中的 Tab 定义、XML 布局、列注册、本地化文案与菜单回调为准。

---

## 0. 总览

### 0.1 插件组成

Altoholic 是「宿主 + 标签页模块 + 数据仓库」三层结构：

- 宿主：`Altoholic`
  - 公会通讯、小地图按钮、LDB、插件抽屉、聊天命令、按键绑定、全局搜索框、全局 Tooltip 增强
- 标签页模块（按需加载 LoD）：
  - `Altoholic_Summary`（汇总）
  - `Altoholic_Characters`（角色）
  - `Altoholic_Search`（搜索）
  - `Altoholic_Guild`（公会）
  - `Altoholic_Achievements`（成就）
  - `Altoholic_Agenda`（日程/日历）
  - `Altoholic_Grids`（网格对照）
  - `Altoholic_Options`（设置/帮助）
- 数据层（DataStore 系列，作为依赖随包安装）：
  - `DataStore`、`DataStore_Achievements`、`DataStore_Agenda`、`DataStore_Auctions`、`DataStore_Characters`、`DataStore_Containers`、`DataStore_Crafts`、`DataStore_Currencies`、`DataStore_Garrisons`、`DataStore_Inventory`、`DataStore_Mails`、`DataStore_Pets`、`DataStore_Quests`、`DataStore_Reputations`、`DataStore_Spells`、`DataStore_Stats`、`DataStore_Talents`

SavedVariables：

- `Altoholic_UI_Options`
- `Altoholic_Tooltip_Options`
- `Altoholic_Sharing_Options`
- `Altoholic_Calendar_Options`
- 各标签页/各模块另有自己的 Options 表（如 `Altoholic_SummaryTab_Options`、`Altoholic_CharactersTab_Options` 等）
- 数据本体在各 `DataStore*.lua`

### 0.2 主窗口外壳

- 复用 `AddonFactory_AuctionHouseMainFrameTemplate`（仿拍卖行主框架）
  - 最小 925×530，最大 1085×800，可缩放/拖动
  - 设置：`closeOnESC = true`
  - Tab 子页统一 758×447 的基础框，可选 `resizable`
  - 标题：`Altoholic <版本> by Thaoky`
- 顶部固定 8 个 Tab（顺序固定）：

| 顺序 | 内部 ID | 标签名 | 加载模块 |
|---|---|---|---|
| 1 | Summary | 汇总 | Altoholic_Summary |
| 2 | Characters | 角色 | Altoholic_Characters |
| 3 | Search | 搜索 | Altoholic_Search |
| 4 | Guild | 公会 | Altoholic_Guild |
| 5 | Achievements | 成就 | Altoholic_Achievements |
| 6 | Agenda | 日程 | Altoholic_Agenda |
| 7 | Grids | 网格 | Altoholic_Grids |
| 8 | Options | 设置 | Altoholic_Options |

- 窗口左上角常驻全局搜索框：
  - 回车 → 切到 Search Tab 并执行 `Find(text)`
  - ESC → 关闭窗口
  - 聊天框插入物品链接时若搜索框可见，自动填入物品名
- 通用布局范式：
  - 左侧 `AuctionHouseCategoriesList` 分类树
  - 顶部筛选图标栏（悬停弹出 `ContextualMenu` 菜单）
  - 右侧：可排序列头 + 滚动行区域（或固定面板）
  - 底部：状态文字（左侧，面包屑/计数/筛选条件）与汇总文字（右侧，仅 Summary）
  - 主区域背景统一用拍卖行背景图集 `auctionhouse-background-index`

### 0.3 全局入口与外部触发点

1. 命令：
   - `/altoholic`、`/alto`
   - `/alto` 无参数打印可用命令
   - `show`：打开窗口
   - `hide`：隐藏窗口
   - `toggle`：开关窗口
   - `search <关键词>`：打开窗口 → 切到 Search → 填入并搜索
2. 按键绑定：`Altoholic - Toggle UI`（在游戏按键设置中绑定）
3. 小地图按钮（`AltoholicMinimapButton`）：
   - 左键：开关窗口
   - 右键拖拽：调整角度/半径
   - 显示开关、角度、半径在 Options → General
4. LDB（LibDataBroker）launcher 图标，点击开关窗口
5. 暴雪插件抽屉（Addon Compartment）图标：
   - 点击开关窗口，悬停显示“Left-click to open”
6. Search 标签与聊天框：
   - Hook `ChatEdit_InsertLink`：搜索框可见且非专业技能窗口时，把物品名写入搜索框
   - 结果行/物品格 Shift+左键：插入聊天框；无聊天框时搜索框接收
7. 邮件收件人自动补全：
   - Hook `SendMailNameEditBox` 的 `OnChar`
   - 输入前缀匹配同阵营角色名（排除自己）
   - 匹配项排序优先级：字母序 / 最高游戏时长 / 最近登出
   - 自动补全并高亮剩余部分
8. 商店/拍卖行配方着色：
   - 商店：`hooksecurefunc("MerchantFrame_UpdateMerchantInfo")` 后延迟重绘
   - 已绑定且已学会的配方 → 红
   - 可学习 → 绿；以后可学 → 黄
   - 拍卖行有对应选项 `AHColorCoding`，商店有 `VendorColorCoding`
9. Tooltip 扩展（详见第 9 节）
10. 公会通讯：
    - 广播 Altoholic 版本，检测同公会成员是否使用 Altoholic
    - 版本比较，提示有更新版本
    - 公会银行页远程请求/自动授权/响应
    - 账号共享协议
11. 全局提醒：
    - 有新邮件（公会成员发给自己的小号）
    - 邮件即将过期（弹窗，可跳转到 Summary → Activity）
    - 拍卖行长期未访问警告
    - 未收集要塞资源超阈值报告
12. 登录时初始化：
    - Authorization / SharedContent / AccountSharing / Events / Tooltip 服务
    - 小地图与窗口缩放/贴边状态恢复
    - `CHAT_MSG_LOOT` 触发 Tooltip 刷新

### 0.4 通用展示与交互规则

- 颜色语义：
  - 品质色：粗糙/普通/优秀/精良/史诗/传说/传家宝
  - 职业色：角色名
  - 阵营色：服务器名/账号区分
  - 配方难度色：橙/黄/绿/灰
  - 状态色：绿=正常/已完成/可用，黄=提示/未来可学，红=过期/不可用/错误，青=账号通用/账号信息，灰=无数据
- 物品图标统一模板（`AltoItemIconTemplate`）：
  - 图标 + 数量（右下角）+ 品质边框 + 冷却转圈（`Cooldown`）
- 常用操作：
  - 悬停：详情 Tooltip
  - Shift+左键：链接到聊天框
  - Ctrl+左键：试穿（DressUp）
  - 左键：跳转到角色对应面板 / 应用筛选
  - 右键：管理上下文菜单（角色/分组/银行标记）
  - 表头点击：排序，显示升/降箭头
- 持久化：每个页面/列选择/筛选/排序状态都进入对应的 Options 表；按账号+服务器保存网格列选择。

---

## 1. Summary（汇总）

### 1.1 页面结构

- 左侧分类树（可滚动、可折叠）
- 顶部图标栏：
  1. Realms/AltGroup
  2. Faction
  3. Level
  4. Professions
  5. Class
  6. Race
  7. Misc
  8. Bank type
  9. Account Sharing 请求按钮
  10. Altoholic 选项快捷入口
  11. DataStore 选项快捷入口
- 右侧列表：
  - 列头区 `HeaderContainer`（最多 12 个排序按钮）
  - 滚动列表：30 行预生成，行高 18
  - 行类型：服务器头、角色行、服务器汇总行
  - 服务器头可折叠/展开（点击/折叠按钮）
- 底部：
  - 左：`Characters: N, Realms: M`（当前 Alt Group 显示为黄色括号）；无角色时红色提示 `0 characters found : did you set your filters properly ?`
  - 右：`Totals: 总等级 / 总金币 / 总天数`

### 1.2 左侧分类与列方案（Profile）

左侧完整菜单（源码 `TabSummary.lua` + `Services/Columns.lua`）：

| 分类 | 子项 | 列 Profile |
|---|---|---|
| Character Information | Account Summary | 1: Name, Level, RestXP, Money, Played, AiL, LastOnline |
| | Experience | 2: Name, Level, RestXP, MaxRestXP, SavedRestXP, EarnedRestXP, FullyRestedIn |
| | Equipment | 37: Name, Level, AiL, Inv_HighestLevel, Inv_LowestLevel, Inv_NumEpics, Inv_NumBlues, Inv_NumGreens, Inv_NumHeirlooms |
| | Levels | 3: Name, Level, AiL, Renown, DungeonScore |
| | Guild | 4: Name, Level, GuildName, GuildRank, GuildRep |
| | Location | 5: Name, Level, Hearthstone, Zone, SubZone |
| | Miscellaneous | 6: Name, Level, ClassAndSpec, BankType, AltGroup |
| Bag Usage | — | 7: Name, Level, BagSlots, FreeBagSlots, BankSlots, FreeBankSlots |
| Skills | — | 8: Name, Level, Prof1, Prof2, Cooking, Fishing, Archaeology, Riding |
| Activity | Summary | 9: Name, Level, Mails, LastMailCheck, Auctions, Bids, AHLastVisit, MissionTableLastVisit |
| | Mails | 34: Name, Level, Mails, LastMailCheck, Mails_NumReturns, Mails_ClosestReturn, Mails_NumDelete, Mails_ClosestDelete |
| | Auctions | 35: Name, Level, Auctions, AHLastVisit, Auction_HighBuyout, Auction_LowBuyout, Auction_ClosestExpiry |
| Currencies | Miscellaneous | 10: TimewarpedBadge, Darkmoon, Epicurean, Ironpaw, SpiritShard, ChampionsSeal |
| | Cataclysm | 11 |
| | Mists of Pandaria | 12 |
| | Warlords of Draenor | 13 |
| | Legion | 14 |
| | Battle for Azeroth | 15 |
| | Shadowlands 9.0 | 16 |
| | Shadowlands 9.1 | 17 |
| | Shadowlands 9.2 | 23 |
| | Dragonflight 10.0 / 10.1 / 10.2 | 27 / 28 / 29 |
| | The War Within 11.0 / Season 1 / 11.1 / 11.2 | 32 / 33 / 38 / 39 |
| | Midnight 12.0 / Moxie Part1 / Part2 / Season1 Part1 / Part2 | 40 / 41 / 42 / 43 / 44 |
| Expansion Features | Draenor → Garrisons | 18: FollowersLV40, FollowersEpic, FollowersLV630, FollowersLV660, FollowersLV675, FollowersItems |
| | Shadowlands → Covenant Sanctums | 20: CovenantName, SoulbindName, Renown, Story90 |
| | Shadowlands → Sanctum Reservoir | 21: CovenantName, TransportNetwork, AnimaConductor, CommandTable, SanctumUnique |
| | Shadowlands → Campaign Progress | 24: Story90, StoryTorghast, Story91, Story92 |
| | Shadowlands → Cypher Research | 25: CypherLvl, Metrial, Aealic, Dealic, Trebalim, Cur_Cyphers |
| | Dragonflight → Campaign Progress | 31: Story100, Story101, Story1015, Story102 |
| Challenges | Mythic+ Keystone | 22: KeyName, KeyLevel, WeeklyBestKeyName, WeeklyBestLevel, WeeklyBestKeyTime |
| | Weekly Best Runs | 30: MPlus1..MPlus8 |
| | Weekly Rewards | 26: RewardRaid, RewardDungeons, RewardWorld, PendingReward |

说明：每个 Profile 固定显示最多 12 列（列定义在 `Columns_*.lua` 中按列名注册）；列头按钮点击排序，悬停显示列标题/副标题/详细规则（`tooltipTitle`、`tooltipSubTitle`、`headerOnEnter`）。

### 1.3 顶部图标菜单完整内容

- **Realms/AltGroup**
  - 标题 `FILTER_REALMS`
  - 范围 4 项：
    - 本服 + 本账号（默认）
    - 本服 + 所有账号
    - 所有服务器 + 本账号
    - 所有服务器 + 所有账号
  - 标题 `FILTER_ALT_GROUPS`
  - 全部 / 未分组 / 各 Alt Group
  - 创建 Alt Group
  - 重命名 Alt Group（二级：组名列表）
  - 删除 Alt Group（二级：组名列表）
  - Help 入口（跳转 Options 帮助 ID 12）
- **Faction**
  - 联盟 / 部落 / 双方 / 当前阵营
- **Level**
  - 全部
  - 按 10 级：1-9, 10-19, 20-29, 30-39, 40-49, 50-59, 60-69, 70-79, 80-89, 90
  - 按资料片起点：1-44、45+、50+、60+、70+、80+
- **Professions**
  - 全部
  - 主专业（二级：炼金、锻造、附魔、工程、草药、铭文、珠宝、制皮、采矿、剥皮、裁缝、熔炼等）
  - 副专业（二级：烹饪、钓鱼、考古）
  - 颜色等级开关：技能等级按颜色显示
- **Class**
  - 全部
  - 护甲类型（二级：板/锁/皮/布）
  - 职责（二级：坦克/治疗/伤害）
  - 13 职业（彩色职业名）
- **Race**
  - 全部
  - 联盟 / 部落
  - 同盟种族 → 联盟 / 部落
  - 二级为各具体种族
- **Misc**
  - 全部
  - 有邮件
  - 有即将过期邮件
  - 完全休息满
  - 已崇拜公会 / 未崇拜公会
  - 可升级骑术
- **Bank type**
  - 全部 / 任意银行角色
  - 烹饪、钓鱼
  - 草药、布料、皮革、金属
  - 元素、附魔、工程、珠宝、铭文
  - 宠物
  - Help 入口（帮助 ID 11）
- **Altoholic 选项入口**
  - General / Mail / Tooltip / Calendar / Miscellaneous
  - Getting support / Memory used / Help
- **DataStore 选项入口**
  - DataStore_Auctions / Characters / Garrisons / Inventory / Mails / Quests
  - Reset all data（二次确认）
  - Memory used / Help
- **Account Sharing 按钮**
  - 悬停显示说明
  - 未使用过共享 → 跳到帮助 ID 1；使用过 → 跳到共享面板 22

### 1.4 行与列展示细节

- 角色名列：
  - 内容：阵营图标 + 职业色角色名 + `(职业)`，左对齐
  - 悬停：角色名/阵营、等级+种族+职业、区域+子区域、公会、未过期的团队副本锁定列表（含剩余时间）、`Right-Click for options`
  - 左键：切到 Characters → 选中该角色 → Containers 面板
  - 右键：ContextMenu（见 1.5）
- 角色行在 `GetField` 返回：等级、金币、游玩时间、平均装等（用于汇总）
- Level 列：
  - 未满级时根据 `ShowLevelDecimals` 显示 1 位小数（等级 + 经验百分比/100）
  - 悬停显示等级、种族职业、经验值/上限（百分比）
  - 点击列单元格：切换等级小数显示
  - 汇总行显示该服等级总和
- RestXP 列：
  - 满级显示白色 0%
  - 未满级显示百分比，颜色：<30% 红、<60% 黄、其余绿；休息区外附加金色 `!`
  - 点击列单元格：切换 100% / 150% 显示模式（熊猫人上限翻倍）
  - 悬停：最大休息经验、已保存、休息中获得、`Fully rested in` 时间；不在休息区显示红字
- Money 列：
  - 金币图标 + 金额，右对齐
  - 列头可能是随机彩蛋副标题（5 个候选）
  - 汇总行白色金额，总金币在底部 Totals
- Played 列：
  - 格式化时间（天数/时/分），右对齐
  - 点击列单元格：切换真实游戏时间 / 隐藏（`HideRealPlayTime`）
  - 汇总行显示服务器总时长
- AiL 列：
  - 黄色数字，默认 1 位小数
  - 点击列单元格：切换小数位显示
  - 悬停：角色名 + 平均装等
  - 汇总行显示服务器平均装等
- Last Online 列：相对时间 / 延迟显示
- Experience 列：MaxRestXP、SavedRestXP（显示数值+百分比）、EarnedRestXP（数值+百分比）、FullyRestedIn 时间
- Equipment 列：最高/最低装等、史诗/稀有/优秀/传家宝装备件数
- Guild 列：公会名、公会职位（可切换显示公会名/职位）、公会声望
- Location 列：炉石绑定地、当前区域、当前子区域
- Miscellaneous 列：职业+当前专精、银行类型标记、Alt Group 标记
- Bag Usage 列：背包总格数/空位数、银行总格数/空位数；悬停显示 `N slots, M free`；银行未访问未购买时有状态提示
- Skills 列：
  - 两个主专业 + 烹饪、钓鱼、考古 + 骑术
  - 技能等级按四档着色（默认开启，可关）
  - 悬停：专业名、当前/上限、各分类进度（配方学习情况）、已知配方颜色统计、冷却列表；未学习/无数据提示
  - 点击：跳到 Characters 该角色对应专业面板
  - Shift+点击：插入专业链接（仅当前服务器）
- Activity / Mails 列：
  - 邮件数：0 灰、有邮件绿、有即将过期红
  - 悬停：邮件总数、将退回数量与最近退回时间、将删除数量与最近删除时间、已过期数量
  - 点击：跳转该角色 Mails 面板
  - LastMailCheck：邮箱最后访问距今；悬停显示距今天数
  - Mails 子页额外列：退回数量/最近退回、删除数量/最近删除
- Activity / Auctions 列：
  - 拍卖数、出价数、最后访问 AH 时间（未访问显示 N/A/延迟）
  - 最高一口价、最低一口价、最近到期时间
  - 任务桌最后访问时间
  - 点击拍卖/出价：跳转该角色 Auctions 面板
- Currencies 列：按资料片/赛季拆列，每列对应该资料片代币；悬停/来源由 DataStore 提供
- Expansion Features 列：
  - 追随者：满级 40/45 数、稀有数、各装等门槛数、可带回物品追随者数
  - 盟约：盟约名、灵魂羁绊名、名望、战役进度；悬停提示点击可查看
  - 心能导流：传输网络、心能导流器、指挥台、圣所特色；悬停无数据时提示“去对应位置加载数据”
  - 密文研究：密文等级、各研究项、当前密文
  - 战役进度：各版本章节完成数
- Challenges 列：
  - 钥石名/层数/每周最佳钥石名/层数/时间
  - 每周最佳各副本（MPlus1..8）
  - 每周宝库奖励：团本/地下城/世界/PendingReward
  - 悬停：对应周最佳/赛季最佳详情

### 1.5 右键菜单与筛选逻辑

- 角色右键：
  - `View` → 二级菜单：
    - Bags（Containers）
    - Talents
    - Mail
    - Quest Log
    - Auctions
    - Bids
    - Companions
  - `Mark as profession bank` → 二级：烹饪/钓鱼、草药/布料/皮革/金属、元素/附魔/工程/珠宝/铭文、宠物（可多选，已标记显示勾）
  - `Mark as expansion bank` → 二级：各资料片
  - `Add to group` → 二级：所有未包含该角色的 Alt Group
  - `Remove from group` → 二级：所有包含该角色的 Alt Group
  - `Delete this Alt`（二次确认；不能删除当前角色）
- 服务器/账号行右键：
  - `Update from <最近共享账号>`（若有）
  - `Delete this Realm`（二次确认；不能删除当前账号的当前服务器）
- 排序：点击列头切换排序字段与升/降序；排序保持服务器行/角色行/汇总行的层级结构
- 筛选管线（`Services/Characters.lua`）：
  - 等级范围 → 阵营 → 种族 → 职业/护甲/职责 → 银行类型 → Alt Group → Misc → 专业技能
  - 过滤后若某服务器没有角色，则该服务器头/汇总行不显示
  - 折叠状态按 `账号.服务器` 记住
- 总合计：遍历当前范围所有角色累加等级、金币、时长；服务器汇总行展示本服等级/金币/时长总和及平均装等、装备品质计数

---

## 2. Characters（角色）

### 2.1 页面结构

- 左侧分类树：`Account: xxx`（绿色） → 服务器（金色） → 角色（职业色）；当前账号默认展开
- 顶部 9 个图标菜单：
  1. Bags
  2. Quests
  3. Talents
  4. Auctions
  5. Mail
  6. Spellbook
  7. Professions
  8. Garrison
  9. Covenant
- 右侧一次显示一个面板；状态栏格式：`角色名 / 模块 / 详情 (计数)`

### 2.2 各图标菜单内容

- **Bags**
  - 标题 `Containers / 角色名`
  - View：显示 Containers 面板
  - 开关：Bags、Bank、All-in-one
  - Rarity：Any + 各品质
- **Quests**
  - 标题 `Quest Log / 角色名`
  - All
  - 排序后的任务分类头列表（来自 `GetQuestHeaders`）
  - DataStore Quests 设置入口
- **Talents**
  - 标题 `Talents / 角色名`
  - 仅一个 `Talents` 按钮
- **Auctions**
  - 标题 `Auction House / 角色名`
  - 拍卖数（0 灰、否则绿）→ 切到 Auctions
  - 出价数（0 灰、否则绿）→ 切到 Bids
  - 清除本阵营记录 / 清除地精 AH 记录 / 清除全部记录
  - DataStore Auctions 设置入口
- **Mail**
  - 标题 `Mailbox / 角色名`
  - 邮件数（0 灰、否则绿）→ Mails 面板
  - 清除该角色全部邮箱记录
  - Mail 设置 / DataStore Mails 设置入口
- **Spellbook**
  - 标题 `Spellbook / 角色名`
  - 法术学派页签列表（来自 `GetSpellTabs`）
- **Professions**
  - 标题 `Trade Skills / 角色名`
  - 烹饪、专业 1、专业 2（带当前等级；未扫描过则灰色不可点）
  - 已学配方 / 未学配方 显示开关
  - Filters：
    - Color → 二级：橙/黄/绿/灰/任意
    - Slots → 二级：全部槽位 + 该专业产物出现过的装备槽列表 + `Created Items`
  - 二级专业分类：
    - 专业 → 主分类（带技能进度/上限） → 子分类（三级）
  - 菜单打开时左侧状态显示当前角色 `Profession / 分类 / 子分类 / 已显示数量`
- **Garrison**
  - 按四个类型分标题：德拉诺要塞、军团职业大厅、争霸艾泽拉斯战争战役、暗影界盟约指挥台
  - 每类两项：`Available missions (N)`、`Missions in progress (N)`；点击切换模式
- **Covenant**
  - 标题 `Shadowlands Covenant`
  - Renown / Soulbinds / Reservoir

### 2.3 各面板内容与展示

#### Containers（背包/银行）
- 模式：
  - `UpdateSpread`：每行一个容器，左侧容器图标 + 最多 12 格物品按钮（共 14 列布局：容器图标、空白列、12 个物品格）
  - `UpdateAllInOne`：把开启的背包 + 银行箱 + 主银行槽的**非空格子**连续排成流式网格（每行最多按宽度排列的格子数，源码上限 20 列）
- 行高 41，预生成 16 行；垂直滚动按行偏移加载
- 物品格显示：
  - 物品图标、堆叠数量、品质过滤、冷却转圈
- 容器图标：
  - 背包显示容器图标/品质；银行袋显示银行页图标；主银行槽有专用图标
  - 悬停显示：背包（16 格说明）、银行袋（98 格说明、Bank bag 标注）、其他容器显示物品链接
- 品质筛选：`ViewBagsRarity`（0 = Any；2 优秀及以上；3 稀有及以上；4 史诗及以上；5 传说及以上；7 传家宝及以上，具体按 `>= rarity`）
- 显示/隐藏：`ViewBags`、`ViewBank`、`ViewBagsAllInOne`
- 数据来自 DataStore_Containers；战团银行在当前源码的 Containers 面板未单独提供页签（搜索与 Tooltip 已支持战团银行）

#### Quest Log（任务日志）
- 菜单按任务分类头过滤（0 = All）
- 行：
  - 任务类型图标（完成/日常/周常/团队/地下城/场景/账号/传说/PvP/英雄/团队 10/25/副本等 atlas 映射）
  - `[等级] 任务名`（等级青色、任务名金色、方括号白色）
  - 右侧信息：金币奖励、`COMPLETE`、`DAILY`、组队人数
  - 奖励物品图标（最多 2 个）
- 悬停任务名：任务链接 Tooltip + 等级/QuestID + “其他也在做此任务的角色”（`ListCharsOnQuest`）
- Shift+左键：插入任务链接
- 行高约 41，滚动

#### Talents（天赋）
- 每个专精一列（德鲁伊 4，恶魔猎手 2，其余职业 3），每列宽约 210（德鲁伊 150，DH 300）
- 每列：专精名 + 7 层天赋，每层 3 选 1 的图标
  - 已选天赋：亮色 + 边框显示
  - 未选：置灰
  - 未知专精：显示提示“激活该专精让插件学习”
- 悬停专精名：属性优先级（若已知）
- 悬停天赋：法术 Tooltip
- 数据来自 DataStore_Talents

#### Auctions / Bids（拍卖/竞价）
- 顶部列（列头会随面板切换）：
  - Auctions：Item / High Bidder / Current Bid（价格列放起拍价/一口价/剩余时间）
  - Bids：Item / Bidder / Current Bid
- 行内容：
  - 物品图标+数量、品质色物品名、Goblin AH 标记
  - 最高出价人 / 竞价人 / owner；无出价红色 `NO_BIDS`
  - 起拍价 + 一口价，或当前出价 + 一口价
  - 剩余时间：翻译后的 `AUCTION_TIME_LEFTx` + 详情（Bids 行用）
  - 物品 Tooltip、Ctrl+左键试穿、Shift+左键贴链接（无聊天框则进搜索框）
- 数据来自 DataStore_Auctions

#### Mails（邮件）
- 列：Subject / From / Expiry
- 行：
  - 物品图标 + 数量
  - 主题（有物品链接则显示链接，否则主题文本）
  - 发送人
  - 到期信息：
    - 普通邮件：`Will be returned in <倒计时>`（绿/白）
    - 标记退回的邮件：`Will be deleted in <倒计时>`（红/白）
- 悬停物品图标：物品链接 Tooltip；无物品链接时：主题、正文文本（金色）、附带的钱
- Shift+左键：插入物品链接
- 数据来自 DataStore_Mails

#### Spellbook（法术书）
- 左侧菜单切换法术学派（来自已扫描角色的法术书页签）
- 主区：每页 12 个法术（3 列 × 4 行）；带翻页按钮和鼠标滚轮翻页
- 每个法术：
  - 图标、法术名、副标题
  - 可用等级：未学会灰色显示 `SPELLBOOK_AVAILABLE_AT` 等级；已学会按正常颜色
  - 悬停：法术 Tooltip（法术链接）
- 状态栏：`角色 / Spellbook / 当前学派`

#### Professions / Recipes（专业配方）
- 顶部：搜索框（按配方名过滤）+ 技能链接按钮
- 列表行高 43，预生成 15 行
- 行内容：
  - 成品图标（有成品时；未学会半透明），右下角显示 `maxMade`（最大制造数 > 1 时）
  - 星级行（多阶配方）：按 `recipeRank` 点亮星星；单阶不显示星星
  - 未学会时显示 `UNLEARNED` 文本
  - 配方名：显示成品名（品质色）或可点击的配方链接文本
  - 材料行：最多 12 个材料图标 + 数量；可选材料/成品材料用占位图标与数量显示
- 过滤：
  - 已学/未学显示开关（`ViewLearnedRecipes` / `ViewUnlearnedRecipes`）
  - 颜色筛选（4 种配方难度色）
  - 装备槽筛选（按产物 `itemEquipLoc` 筛）
  - 主分类/子分类筛选
  - 名称搜索
- 交互：
  - 悬停配方名：配方法术链接 Tooltip
  - Shift+左键：贴配方链接
  - 点击“技能链接”按钮：将当前专业完整链接插入聊天框（仅同服务器，跨服/无效有提示）
- 状态栏：`角色 / 专业 / 分类 / (已显示数 recipes)`

#### Garrison Missions（要塞/指挥部任务）
- 左侧菜单按资料片分组：Available missions（可接）、Missions in progress（进行中），每种显示数量
- 列表行（38–41 行高）：
  - 任务名 + 任务时长
  - 任务类型图标（atlas）
  - 等级/装等：按装等阈值着色（绿/蓝/紫/黄）
  - 剩余时间（0 显示绿色 `GARRISON_MISSION_COMPLETE`，否则倒计时）
  - 成功率：≥75 绿、≥50 黄、否则红
  - 花费（金币/资源图标 + 数值）
  - 随从头像槽（最多 5 个；空位显示空头像，悬停显示随从头像/信息）
  - 奖励物品图标（最多 2 个）
  - 进行中任务按剩余时间排序
- 点击/悬停：随从/任务详情来自 DataStore_Garrisons（Tooltip）

#### Covenant（盟约）
- **Renown（名望）**
  - 六边形等级网格：每行 10 个等级图标，按名望等级点亮/打勾
  - 每格：图标、等级数字；已达成为亮色、未达成为灰色
  - 悬停：该等级奖励列表（图标、名称、描述；单奖励显示标题+描述，多奖励显示里程碑标题+奖励行）
- **Soulbinds（灵魂羁绊）**
  - 按盟约 3 条灵魂羁绊并列展示树
  - 树结构：7 行 × 3 列节点；节点可为法术、导灵器或空导灵器槽
  - 状态：已选/可用亮色+边框，未选/不可用置灰
  - 悬停：节点法术/导灵器 Tooltip；已激活灵魂羁绊标识
- **Reservoir（圣所心能升级）**
  - 4 个升级卡：TransportNetwork（传输网络）、AnimaDiversion（心能导流）、Adventures（指挥台）、SanctumUnique（圣所特色）
  - 每张卡：已学/未学层级图标与名称（未学置灰）、悬停显示名称/描述/花费
- 数据来自 DataStore_Garrisons / DataStore_Reputations 等

---

## 3. Search（搜索）

### 3.1 页面结构

- 顶部：全局搜索框 + `Reset` 按钮
- 顶部筛选图标：
  1. Location
  2. Rarity
  3. Equipment
  4. Expansion
  5. Search Options
- 等级区间：`Level Range` 标签 + MinLevel / MaxLevel 两个数字输入框
- 左侧：拍卖行分类树
- 右侧：结果列表，列头 5 个（`Rarity`、`Name`、`iLvl`、`Player/Bank`、`Realm`）
- 底部状态：`N results found (筛选条件字符串)` 或 `No match found !` / `xxx was not found`

### 3.2 顶部筛选菜单内容

- **Location（`CurrentLocation`）**
  - 本角色
  - 本服 + 当前 faction
  - 本服 + 双方阵营
  - 所有服务器（当前账号）
  - 所有账号
- **Rarity（`CurrentRarity`）**
  - 品质 0..7（差、普通、优秀、精良、史诗、传说、传家宝）单选
- **Equipment Slot（`CurrentSlot`）**
  - Any
  - 护甲部位：头、肩、胸、腰、腿、脚、腕、手
  - 杂项：颈、披风、戒指、饰品、盾牌、副手物品
- **Expansion（`CurrentExpansion`）**
  - Any + 所有资料片（`DataStore.Enum.ExpansionPacks`）
- **Search Options（`FILTER_SEARCH_OPTIONS`）**
  - Include items without level requirement
  - Include mailboxes
  - Include guild banks
  - Include known recipes
  - 分隔后：Use class color for character names / Use faction color for realm names
  - Help 入口（帮助 ID 13）

### 3.3 左侧物品分类树

- 武器
  - 单手：斧、锤、剑、战刃、匕首、拳套、魔杖
  - 双手：斧、锤、剑、长柄武器、法杖
  - 远程：弓、弩、枪、投掷
  - 杂项：鱼竿、通用
- 护甲
  - 板甲：头/肩/胸/腰/腿/脚/腕/手
  - 锁甲：同上
  - 皮甲：同上
  - 布甲：同上
  - 杂项：项链、披风、戒指、饰品、副手、盾牌、战袍、衬衣
  - 装饰
- 容器、宝石、物品强化、消耗品、雕文、商品、配方
- 任务物品
- 杂项：垃圾、材料、宠物、节日、其他、坐骑、坐骑装备
- 点击最末级分类：
  - 清空搜索框
  - 设置 `searchType` / `searchSubType` / `slot`
  - 执行搜索
- 分类数据部分由 `C_AuctionHouse.GetAuctionItemSubClasses` 动态补全

### 3.4 搜索范围与匹配规则

- 搜索范围（`DataBrowser.Find`）：
  - 始终先搜索战团银行（`BrowseWarbandBank`）
  - 本角色 / 本服指定阵营 / 本服双方 / 当前账号所有服务器 / 所有账号
  - 每个角色检查：
    - 背包与银行容器槽（含 Keyring、Reagent Bag 标记）
    - 玩家银行主槽
    - 虚空仓库
    - 已装备
    - 邮箱（可选）
    - 已知专业配方（可选，名称子串匹配）
  - 每个服务器还检查公会银行各页（可选，按公会银行记录）
- 过滤条件（`ItemFilters.lua`）：
  - `Existence`：物品必须在客户端缓存中存在（名称+品质）
  - `Name`：物品名包含搜索词（忽略大小写子串）
  - `Type`/`SubType`：物品大类/子类型相等
  - `EquipmentSlot`/`EquipmentSlotText`：槽位映射相等（含特殊 INVTYPE_HOLDABLE）
  - `Rarity`：物品品质 `>=` 筛选值（不是等于）
  - `Expansion`：物品来源资料片相等
  - `MinLevel`/`Maxlevel`：按物品最低等级过滤；开启“忽略无等级要求”时 minLevel==0 通过
- 搜索词为空时只按分类/等级/品质/资料片筛选

### 3.5 搜索结果展示

- 结果行高 41
- 行内容：
  - 最左物品图标（数量角标、品质边框、法术图标用于无物品ID的配方；战斗宠物用宠物图标）
  - 物品名：品质色；图标边框按品质着色（≥精良显示）
  - iLvl：物品等级
  - 来源/位置（青色文本）：Bags / Bank / Void Storage / Reagent Bag / Equipped / Mail / AH / 公会银行页名 / 战团银行
  - 所有者：角色名（可切职业色/白）或公会名（可切绿/白）
  - 服务器：服务器名（可切阵营色/白）；跨账号时换行显示 `Account: 账号名`
  - 配方结果：
    - 图标 = 成品图标（或法术图标）
    - 名称 = 法术名
    - 来源位置 = 配方链接（如 `[专业: 配方名]`）
- 所有者列、服务器列悬停/点击：
  - 配方来源可悬停显示配方 Tooltip；Shift+左键插入聊天框
- 结果行物品：
  - 悬停：物品 Tooltip
  - 点击物品图标：Ctrl+左键试穿？/ Shift+左键插入聊天框/搜索框（复用全局物品点击）
- 排序：Rarity / Name / iLvl / Source / Realm 可点击列头排序
- 状态栏筛选条件字符串示例：`Name contains x, Type = ... , Subtype = ... , Slot = ... , Rarity >= 精良, Expansion = ...`，无筛选显示 `No active filter`

---

## 4. Guild（公会）

### 4.1 页面结构

- 左侧分类树：
  - `Guild Members`（点击显示成员面板）
  - 青色不可点分隔项 `Guild Banks`
  - 按 `账号 → 服务器 → 公会` 列出所有已知公会（点击进入公会银行面板）
- 右侧两套面板：
  - Members（成员）
  - Bank（公会银行）

### 4.2 Guild Members（公会成员）

- 列头：Name、Level、AiL、Version、Class（可排序）
- 成员行分组：
  1. 在线 Altoholic 用户：主角色行（可折叠）；其下显示同公会小号行（`ALTO_ALT_LINE`）
  2. 在线普通用户：单行
  3. 离线成员标题行 `OFFLINE_MEMBERS`
  4. 离线成员行
- 行展示：
  - 名字：职业色；Altoholic 用户有展开/收起箭头
  - Level：绿色
  - AiL：黄色 1 位小数
  - Version：对方 Altoholic 版本（来自公会通讯）
  - Class：职业色文本
- 名字悬停：
  - 角色名（职业色）
  - 公会阶级 + 排名索引
  - 区域
  - 成员备注 / 官员备注
- 等级/AiL 悬停：
  - 角色名、平均装等数值
  - `LEFT_CLICK_SEE_PLAYER_EQUIPMENT`
- 左键点击等级/AiL：在右侧显示该角色装备面板
  - 右侧装备区 170px 宽
  - 19 个装备槽图标（头、项链、肩、背、胸、衬衣、战袍、腕、手、腰、腿、脚、戒指 1/2、饰品 1/2、主手、副手等）
  - 底部显示角色名 + 装等/信息
  - 数据请求：`DataStore:RequestGuildMemberEquipment`；只能查看在线 Altoholic 用户或已缓存角色
- 悬停装备图标：物品 Tooltip；点击按通用物品规则
- 数据更新事件：`GUILD_ROSTER_UPDATE`、`DATASTORE_GUILD_ALTS_RECEIVED`、成员离线事件

### 4.3 Guild Banks（公会银行）

- 顶部 3 行信息：
  1. `Last visit: <时间> by <访问人>`
  2. `Local Time: HH:MM   Realm Time: HH:MM`
  3. `Money: <金额>`
- 顶部 4 个图标菜单：
  1. **GuildIcon**：公会信息 + `Hide this guild in the tooltip` 开关
  2. **TabsIcon**：公会银行页列表/远程更新信息
  3. **UpdateIcon**：向公会内其他 Altoholic 用户请求当前页最新数据（未扫描过或不在公会时禁用置灰）
  4. **RarityIcon**：Any + 品质筛选（优秀及以上）
- 主区：
  - 7 行公会银行物品格（行模板 `AltoGuildBankRowTemplate`，每行包含多个物品图标槽）
  - 格子：物品图标、堆叠数、品质边框；按行扫描填充
  - 悬停：物品 Tooltip
  - 品质过滤：置灰/隐藏低品质物品（按 `BankItemsRarity`）
- 最右侧竖排：最多 8 个银行页签图标（`TabButtons`）
  - 图标 = 公会银行页图标
  - 悬停：页名等；点击：切换当前页
  - 未扫描的页不显示
- 远程更新流程：
  - 点击 UpdateIcon 向目标公会成员发送请求
  - 对方收到确认框（若开启自动授权则直接发送）
  - 成功/拒绝分别聊天提示：`Guild bank tab %s successfully updated !` / `Request rejected by %s`
- 删除公会银行记录（在菜单/上下文中，二次确认 `Delete Guild Bank?`）
- 数据来自 DataStore_Containers + 公会通讯

---

## 5. Achievements（成就）

### 5.1 页面结构

- 左侧：成就分类树（基于暴雪成就分类 ID，`DataStore.Enum.AchievementCategories`）
- 顶部：`View` 标签 + `SelectRealm` 服务器选择器 + 13 个职业图标列选择 + 翻页按钮 + 页码（12 页）
- 主区：成就矩阵（行 = 成就，列 = 角色，每页最多 13 个角色，最多 156 列）
  - 每行：成就名 + 13 个角色状态图标
  - 行高 38，预生成 17 行
- 分页状态持久化在各列选择表 `Altoholic_AchievementsTab_Columns`

### 5.2 左侧分类完整结构

- Character：Level、Money、Riding
- Quests：
  - Zones：经典/外域/诺森德/大灾变/熊猫人/德拉诺/军团/争霸/暗影界/扎雷殁提斯/巨龙时代/查拉雷克洞窟/翡翠梦境
  - QuestsCompleted、Daily Quests、World Quests、Dungeon Quests
- Exploration：
  - Zones：各资料片区域（同上 + 扎雷殁提斯）
  - Explorer
- Delves（地心之战）：Tiers、Stories、Discoveries
- PvP：
  - Battlegrounds：各战场
  - Battleground、Honor、Honorable Kills、Rated Battleground、Arena、Kills
- Dungeons：
  - Expansions：各资料片地下城
  - Dungeon Hero、Hero's Glory、Other
- Raids：
  - 各资料片团本，暗影界/巨龙按团本细分
  - Raider's Glory
- Professions：
  - Cooking：Level、Learn、Cook、Daily Quests
  - Fishing：Level、Fish up、Catch、Daily Quests、Dragonflight
  - Archaeology：Level、Find、Cataclysm、Pandaria、Collector、Draenor、Legion、BfA
- Reputations：Exalted、Allied Races、Heritage、Expansions（各资料片声望）
- World Events：Lunar Festival、Love is in the Air、Noblegarden、Children's Week、MidSummer（Desecrate / Flame Keeper / Flame Warden）、Brewfest、Hallows End（Tricks and Treats）、Pilgrim's Bounty、Winterveil、Darkmoon（The Real Race / The Real Big Race）、Timewalking、Anniversary
- Pet Battles：
  - Collect：Unique、Leashes、Safari
  - Battle：Wins、PvP、Legion、Argus、BfA、Shadowlands、Dragonflight
  - Level
- Collections：Toy Box、Mounts、Appearances（Raids / PvP）
- Expansion Features：银色比武场、托尔巴拉德、熊猫人场景战役、试炼场（伤害/治疗/坦克）、德拉诺要塞、军团职业大厅、海岛探险、战争前线、艾泽拉斯之心、尼奥罗萨幻象、托加斯特（Twisting Corridors / Flawless Runs / Phantasma）、盟约圣所（四盟约 + 冒险）、龙骑竞速、原始风暴
- Feats of Strength：
  - Mounts：Arena、RaF
  - Dungeons：Challenge、BfA、Shadowlands、Dragonflight
  - Raids：Ahead of the Curve、Cutting Edge
  - PvP：Draenor/Legion/BfA/Shadowlands/Dragonflight、Rated BG、Unchained
  - Reputation、Events（Winterveil / Anniversary）、Promotions（BlizzCon / Collector's Edition）、Realm First
- Legacy：Character、Quests、PvP、Dungeons、Raids、Professions、Currencies、World Events、Expansion Features、Remix Pandaria（Quests / Reputation / Exploration / Scenarios / Dungeons / Raids）

### 5.3 矩阵单元格展示

- 行首成就名：
  - 账号通用成就：青色/专属色 `accountWideColor`
  - 普通成就：白色
  - 悬停：成就名、描述、点数、奖励文本、成就 ID、是否账号通用
- 每个角色格：
  - 显示成就状态图标（来自 `AchievementButton`）
    - 未开始：图标置灰（`Not started`）
    - 进行中：`Started` 图标
    - 已完成：`COMPLETE` 图标/绿色
  - 账号通用成就对每列角色都按账号状态显示
  - 悬停：成就状态/角色/成就信息 Tooltip
  - Shift+左键：插入成就链接
- 顶部列选择器（13 个职业图标）：
  - 悬停职业图标：Tooltip
  - 点击职业图标：在列选择器中切换该角色列
  - 分页：`PrevPage` / `NextPage`，每页 13 列，共 12 页
- 服务器选择器：
  - 只列出有数据的账号/服务器
  - 菜单顶部图例：`Not started` / `Started` / `COMPLETE` 图标含义
- 事件触发：`ACHIEVEMENT_EARNED` 实时刷新

---

## 6. Agenda（日程/日历）

### 6.1 页面结构

- 左侧分类树只有 `Calendar`
- 顶部 3 个筛选图标：
  1. Character Filter
  2. Date Filter
  3. Event Filter
- 主面板：
  - 左侧事件列表（18 行可视，行高 18）：日期分隔行 + 事件行
  - 右侧月历：星期表头（7 列）+ 月份标题 + 上/下月按钮 + 7×6 = 42 个日期按钮

### 6.2 顶部筛选菜单

- Character Filter：
  - `ALL`
  - 事件列表中出现过的角色（职业色名）
- Date Filter：
  - `ALL`
  - 所有有事件的日期（完整日期显示，值为 `YYYY-MM-DD`）
- Event Filter：
  - `ALL`
  - 所有事件名（`EventsList.GetEventNames()`）

### 6.3 事件列表展示

- 事件数据来源：
  - 专业冷却更新 `DATASTORE_PROFESSION_COOLDOWN_UPDATED`
  - 物品冷却更新 `DATASTORE_ITEM_COOLDOWN_UPDATED`
  - 日历扫描 `DATASTORE_CALENDAR_SCANNED`
  - 地下城 ID 扫描 `DATASTORE_DUNGEON_IDS_SCANNED`
  - 地下城扫描 `DATASTORE_DUNGEON_SCANNED`
  - 事件过期 `ALTOHOLIC_EVENT_EXPIRY`
- 列表构建（`CalendarEventListView`）：
  - 日期变化时生成日期分隔行
  - 每个事件生成事件行
- 事件行（`CalendarEvent`）：
  - 日期分隔行：日期文本 + 背景条
  - 事件行：时间（`Hour`）、角色名（`Character`）、标题（`Title`）
  - 悬停：时间 + 角色、标题，以及描述文本
- 月历（`Calendar`）：
  - 星期名按 `Dates.GetWeekDayShort`
  - 日期按钮：上月与下月日期置灰，本月正常
  - 有事件日期高亮
  - 点击日期：定位事件列表到对应日期并设置偏移
  - 设置“周一为周首”影响星期布局
  - 上下月按钮：`C_Calendar.SetMonth(±1)` 并刷新
- 关联的警告设置（Options → Calendar）：
  - 启用警告
  - 警告显示在弹窗或聊天框
  - 4 类阈值：
    - 专业冷却
    - 地下城重置
    - 日历事件
    - 物品计时器
  - 默认阈值字符串 `30,15,10,5,4,3,2,1`（分钟）
  - 周起始周一
- `Contacts.lua` 为遗留占位，未启用（TOC 中已注释）

---

## 7. Grids（网格对照）

### 7.1 页面结构

- 左侧分类树（完整）：
  - **Equipment**
  - **Reputations**
    - 各资料片 → 阵营分组（经典：联盟/部落/联盟部队/部落部队/热砂港/其他；TBC：外域/沙塔斯/其他；WLK：诺森德/联盟先锋/部落远征军/索拉查；大灾变；熊猫人：垂钓翁/阡陌客/其他；德拉诺：联盟/部落/其他；军团：其他/钓鱼大师；争霸：联盟/部落/其他；暗影界；巨龙时代；地心之战；公会；All-in-one）
  - **Currencies**
    - 各货币头分组（`GetCurrencyHeaders`）+ 青色 `All-in-one`
  - **Quests**
    - Daily Quests
    - Weekly Quests
    - Emissary quests（`Bounty Board Locked Title`）→ 军团 / 争霸 / 暗影界
  - **Companions**
    - 各资料片 + 青色 `All-in-one`
  - **Dungeons**
    - 各资料片 → 各难度
  - **Tradeskills**
    - 各资料片 → 各专业（带图标）
  - **Archaeology**
    - 各种族考古
  - **Garrisons**
    - Architect → 其他/小型/中型/大型建筑类型
    - Followers → All / Collected / Not collected / Recruited at the inn / Not recruited at the inn
    - Abilities & Traits → Abilities / Traits / Counters
  - **Wardrobe Sets**
    - 联盟 PvP 开关 / 部落 PvP 开关 / PvE 开关 / PvP 套装（二级：描述筛选项）/ 各资料片
  - **Profession Equipment**
- 顶部栏：
  - `View` 标签 + 服务器选择器（由 `AltoRealmPickerTemplate`）
  - 13 个职业图标列选择器
  - 翻页按钮 + 页码（每页 13 列，12 页，最多 156 个角色列）
- 主区：行高 38，预生成 17 行
  - 每行：对象名（图标/文本）+ 13 个角色格（`GridsRow`）
  - 每列由一个账号/服务器+列选择决定；列选择按账号/服务器保存

### 7.2 15 个 Grid 的展示内容

| Grid ID | 名称 | 行（对象） | 单元格展示 | 交互/Tooltip |
|---|---|---|---|---|
| 1 | Equipment | 装备槽位（头、颈、肩、背、胸、衬衣、战袍、腕、手、腰、腿、脚、戒指1/2、饰品1/2、主手、副手等） | 装备图标 + 品质边框 + 物品装等数字（后台按 `GetDetailedItemLevelInfo` 修正升级装等） | 悬停物品 Tooltip；Ctrl+左键试穿；Shift+左键贴链接（无聊天框进搜索框） |
| 2 | Reputations | 指定资料片/阵营的声望派系（含公会与 All-in-one） | 阵营图标/中文名/状态：崇拜或满级显示 ready 图标，否则 notReady；All-in-one 可显示多状态 | 悬停：各角色该阵营声望等级、进度 `current/max (rate)`、阵营排名、友谊等详细进度；Shift+左键贴阵营链接 |
| 3 | Currencies | 货币类型列表（当前分类头或 All-in-one） | 角色货币数量（绿/白）；未持有不显示 | 悬停：角色、货币名、数量、`Not encountered` 等；点击/上下文可看详情 |
| 4 | Daily Quests | 已完成日常任务 + 已完成大使任务 | 完成显示 ready，否则 notReady | 悬停任务名/链接 Tooltip；Shift+左键贴任务链接 |
| 5 | Companions（坐骑/宠物） | 坐骑/宠物列表（按资料片或 All-in-one） | 已拥有 ready / 未拥有 notReady | 悬停：名称、来源等；支持坐骑/宠物链接（含 Shift 点击） |
| 6 | Dungeons | 各资料片/难度副本列表 | `击杀数/首领总数`（绿色）或 notReady；不同难度区分 | 悬停：角色、副本名、难度、每个 Boss 击杀/存活状态；Shift+左键贴副本链接 |
| 7 | Tradeskills | 某资料片某专业的配方列表（按配方难度色排序） | 各角色是否已学（按配方状态/图标/颜色） | 悬停配方 Tooltip/来源；Shift+左键贴配方链接；显示配方等级/材料 |
| 8 | Archaeology | 各种族考古文物列表 | 是否已收集（ready/notReady） | 悬停文物名称/图标/来源，点击/Shift 链接 |
| 9 | Garrison Architect | 要塞建筑列表（按大小类型） | 各角色建筑等级（绿数字，未建造为空） | 悬停：建筑名、各等级说明/解锁信息（专用 `BuildingLevelTooltip`） |
| 10 | Garrison Followers | 追随者（All / 已收集 / 未收集 / 旅馆招募 / 非旅馆招募） | 已拥有 ready / 未拥有 notReady | 悬停：追随者 Tooltip（`FloatingGarrisonFollowerTooltip`）；点击显示更多详情 |
| 11 | Follower Abilities | 技能 / 特质 / 反制列表 | 拥有该技能/特质的追随者数量 | 悬停：技能说明与角色统计 |
| 12 | Emissaries | 各资料片未完成的大使任务（任务名+资料片标签） | 未完成状态/可接状态图标或文本 | 悬停：任务标题、剩余时间、目标列表；空状态不显示 |
| 13 | Sets（幻化套装） | 资料片/描述筛选后的套装列表 | 套装图标 + 是否收集：已集齐 ready；未集齐显示 `已收集/总数` 进度 | 悬停：套装名、职业、收集进度 `numCollected/numTotal`；PVP 描述筛选（All / 各 PvP 描述） |
| 14 | Weekly Quests | 已完成周常任务列表 | 已完成 ready / 未完成 notReady | 悬停任务链接与详情；Shift+左键贴链接 |
| 15 | Profession Equipment | 专业装备槽（专业1工具、饰品1/2、专业2工具、饰品1/2、烹饪工具、烹饪饰品、鱼竿） | 物品图标 + 装等（空槽显示槽位图标） | 悬停物品 Tooltip；Shift+左键贴链接/搜索框 |

补充：
- Grids 行状态色与文字（`Grids.lua`）：
  - 对象名为白色/品质色/职业色等由各 grid 自定
  - `icons.ready`（绿勾）与 `icons.notReady`（红叉）用于二值状态
- 顶部 `View`/服务器选择器与 13 职业图标是通用列选择器（Alto 共享模板）
- 列选择器状态：`Altoholic_GridsTab_Options` 保存当前分类筛选；`Altoholic_GridsTab_Columns` 保存账号/服务器下每列对应角色
- 分页：`SetPage` 限制 1..12；翻页时更新 ClassIcons 和 `PageNumber`（`MERCHANT_PAGE_NUMBER`）

---

## 8. Options（设置/帮助）

### 8.1 左侧分类树

- **Settings**（默认展开）
  - **Altoholic**
    - General
    - Mail
    - Tooltip
    - Calendar
    - Miscellaneous
  - **DataStore**
    - Auctions
    - Characters
    - Garrisons
    - Inventory
    - Mails
    - Quests
- **Account Sharing**
  - 1. How to
  - 2. Authorizations
  - 3. Shared Content
  - 4. Share !
- **Memory used**
  - Altoholic
  - DataStore
- **Help**
  - Altoholic → General / Characters / Bank characters / Alt groups / Search
  - DataStore → General / Saved Variables
  - Getting support
- **About**
  - Altoholic
  - DataStore

### 8.2 各设置页内容

#### Settings → Altoholic → General
- 小地图图标：显示开关
- 小地图图标角度（1–360 滑块）
- 小地图图标半径（1–200 滑块）
- 窗口缩放（0.5–X 滑块，默认 1.0）
- 窗口透明度（默认 1.0）
- 窗口贴边限制（`Clamp window to screen`）
- 公会银行自动授权更新（`Automatically authorize guild bank updates`，开关 + 说明）

#### Settings → Altoholic → Mail
- 自动补全收件人开关
- 自动补全优先级：
  - 字母序
  - 最高游戏时长
  - 最近登录
- 公会邮件通知开关
- 下次提醒最短间隔（1–12 小时滑块）

#### Settings → Altoholic → Tooltip
- Show item source
- Show item count per character
- Show item count without details（依赖前项）
- Show total item count
- Show recipes already known/learnable by
- Show guild bank count
- Include guild bank count in the total count
- Detailed guild bank count（按页）
- Show guild bank realm
- Show account bank count（战团银行页数）
- Show item ID and item level
- Show extended item information（资料片）
- Show alternate storage location（可存放在哪个银行角色）
- Show counters on gathering nodes
- Show counters for both factions
- Show counters for connected realms
- Show counters for all realms
- Show counters for all accounts
- Show counters for hearthstones
- Show counters for currencies
- 隐藏的公会列表（由公会银行菜单管理）

#### Settings → Altoholic → Calendar
- 启用警告
- 弹窗显示警告（否则聊天框）
- 周起始周一
- 4 类警告阈值多选：
  - Profession Cooldowns
  - Dungeon Resets
  - Calendar Events
  - Item Timers
  - 默认 `30,15,10,5,4,3,2,1` 分钟

#### Settings → Altoholic → Miscellaneous
- 拍卖行配方着色（AH）
- 商店配方着色（Vendor）

#### Settings → DataStore → Auctions
- 最后访问 AH 警告（`Check Last Visit Time` 开关）
- 警告阈值滑块（10–30 天）
- 自动清除过期拍卖/竞价（开关）

#### Settings → DataStore → Characters
- 隐藏真实游戏时间（开关）
- 登录时请求游戏时间（开关）

#### Settings → DataStore → Garrisons
- 报告未收集资源（开关）
- 报告等级阈值滑块（350–975）

#### Settings → DataStore → Inventory
- 自动清除公会成员装备（开关）
- 登录时广播平均装等（开关）
- 查看装备请求通知（开关）

#### Settings → DataStore → Mails
- 邮件到期阈值滑块（1–15 天）
- 检查邮件到期（开关）
- 聊天框报告过期邮件（开关）
- 扫描邮件正文（开关；会标记已读）
- 检查所有账号（开关）
- 检查所有服务器（开关）

#### Settings → DataStore → Quests
- 追踪任务交付历史（开关）
- 自动更新任务历史（开关）
- 日常重置时间：24 小时制下拉
  - `Daily reset at HH:00`（按服务器本地时区/游戏时间选择）

### 8.3 Account Sharing

- **1. How to**：图文说明
  - 双方需同时在线/双开
  - 单向传输，双向同步需互相请求
  - 三步：Authorizations → Shared Content → Share
  - 传输慢的原因与测试建议
- **2. Authorizations**
  - Account Sharing Enabled 总开关
  - 已授权玩家列表（每行：玩家名 + Ask / Auto / Never）
    - Ask：收到请求时弹窗确认
    - Auto：自动同意的请求
    - Never：自动拒绝
  - 总开关关闭时所有请求自动拒绝
- **3. Shared Content**
  - 说明文字：选择可被请求方查看的内容
  - 共享内容清单/勾选表（按角色/模块）
- **4. Share !**
  - Account Name 输入框（仅显示用，不能为空）
  - 发送请求对象输入框（对方账号名）
  - Send Request / Request Content 按钮
  - 进度与状态（Up-to-date 等）
  - 复制提示：`CTRL+C to copy this address, ESC to hide`

### 8.4 Memory used 面板

- 实时计算已加载模块内存（`UpdateAddOnMemoryUsage`）
- 列出模块名 + 占用（KB 或 MB）
- 未加载模块显示红色 `Tab not loaded yet`
- 显示总内存与角色数据库计数

### 8.5 Help / About 面板

- Help 列表内容：
  - Altoholic General：工作原理、哪些信息需要到达现场才能扫描、命令行、如何找回小地图图标、如何按键绑定
  - Characters：为什么只看到 1 个角色、为何必须逐个登录、如何删除角色
  - Bank characters：什么是银行角色、如何标记、可多选、在 Misc 查看、Tooltip 显示可存放位置
  - Alt groups：创建/管理/无数量上限/跨阵营跨服跨账号
  - Search：搜索用法、范围、过滤说明
  - DataStore General / Saved Variables：DataStore 是什么、如何清理、文件位置与编辑注意
  - Getting support：报错前检查、提交信息规范、Discord
- About：
  - Altoholic 起始于 2007-12-29，首个公开版本 2.4.001（2008-03-29）
  - 单人开发 + 社区贡献
  - 支持 11 种语言
  - 更新来源：CurseForge / WoWInterface
  - DataStore 起始于 2009-08，与 Altoholic 分层原因

---

## 9. Tooltip 系统（全局）

### 9.1 物品 Tooltip 增强内容

鼠标悬停在物品链接上时追加：

1. **持有数量（按角色）**
   - 每行：角色名（职业色/跨账号黄色账号/跨服黄色服务器） + 数量 + 明细
   - 明细来源（`itemCountsLabels`）：
     - Bags
     - Bank
     - Void Storage
     - Reagent Bank
     - AH
     - Equipped
     - Mail
     - Currency
     - Reagent Bag
   - 格式：`(Bags: 3, Bank: 8, Equipped: 1, Mail: 7)`；可切换 `ShowSimpleCount` 只显示总数
2. **总数**
   - `Total owned: N`（是否包含公会银行/战团银行由选项控制）
3. **公会银行**
   - 每个公会一行：公会名（可显示服务器） + `Guild Bank: N` 或按页明细 `Tab1: x, Tab2: y`
   - 可在菜单里隐藏某公会
4. **战团银行（Account Bank）**
   - 每个页签数量 + 合计
5. **物品来源（Item Source）**
   - Reagent：`Info: 专业, 技能`、`Goes in: 容器`
   - Dungeon Loot：`Instance: xxx` + `Boss: xxx`
   - Raid Loot：`Raid: xxx` + `Boss: xxx`
   - Faction Item：`Faction: xxx`（+ 副本）
   - Zone Item：`Zone: xxx`（+ 坐标/使用）
   - Quest Item：`Use: xxx`
   - 可选：`Expansion: xxx`
6. **可存放银行角色（Could be stored on）**
   - 对旧资料片材料、非灵魂绑定物品：
   - 按材料类型匹配银行角色：Alchemy/Blacksmithing/Enchanting/Engineering/Herbalism/Inscription/Jewelcrafting/Leatherworking/Mining/Skinning/Tailoring/Cooking/Fishing/Elemental 对应 BankTypes
   - 显示 `Could be stored on:` + 角色名 + 对应银行类型/资料片
7. **Item ID / iLvl**（可选）
8. **配方归属**（Recipe 类物品、雕文）
   - `Already known by: 角色列表`
   - `Could be learned by: 角色 (专业等级)`
   - `Will be learnable by: 角色 (专业等级)`
   - 颜色：已知青/白、可学黄、以后可学红
   - 雕文显示已知/可学角色
9. **物品冷却**：如果 owner 是带冷却的物品格，追加剩余冷却时间
10. **采集节点（草药/矿）**
    - 鼠标悬停世界采集节点时（`TooltipDataProcessor` Object/MinimapMouseover 回调）识别节点物品ID
    - 显示持有数量明细与总数（受 `ShowGatheringNodesCount` 控制）
11. **货币 Tooltip**
    - 悬停货币时：按服务器列出各角色持有数量 + 总数（`ShowCurrenciesCount`）
    - 账号通用货币不重复列出
12. **炉石类**
    - Hearthstone / Dalaran Hearthstone / Garrison Hearthstone / Admiral's Compass / Flight Master's Whistle
    - `ShowHearthstoneCount` 控制是否显示角色计数
13. **Tooltip 钩子方式**
    - 包装 `GameTooltip:SetCurrencyToken`、`SetQuestItem`、`SetQuestLogItem`、`SetRecipeResultItem`、`SetRecipeReagentItem`
    - 通过 `TooltipDataProcessor.AddTooltipPostCall` 注册 Item / Object / MinimapMouseover 后处理
    - 多个 Tooltip（GameTooltip / ItemRefTooltip）判定，避免误处理背包对比 Tooltip
    - 物品链接缓存（cachedItemID/cachedTotal/cachedRecipeOwners/cachedAltStorage）优化性能
    - `CHAT_MSG_LOOT` 时刷新 Tooltip
    - 对受保护/战斗中不可访问值使用 `canaccessvalue` 等保护

---

## 10. 数据来源与 SavedVariables

### 10.1 各页面数据依赖

| 页面/功能 | 主要 DataStore 模块 |
|---|---|
| Summary 基础信息/等级/金币/位置/经验/骑术 | DataStore_Characters |
| Summary 装备/装等/背包/银行格数 | DataStore_Inventory、DataStore_Containers |
| Summary 专业/技能/冷却 | DataStore_Crafts、DataStore_Spells |
| Summary 邮件/拍卖/出价 | DataStore_Mails、DataStore_Auctions |
| Summary 货币 | DataStore_Currencies |
| Summary 要塞/盟约/导流/战役 | DataStore_Garrisons、DataStore_Quests |
| Summary 史诗钥石/每周最佳/宝库/活动与挑战类 | 由 DataStore 主模块统一查询接口提供（底层按已加载的 DataStore_* 模块聚合，模块缺失时降级/无数据） |
| Characters 容器 | DataStore_Containers |
| Characters 任务日志 | DataStore_Quests |
| Characters 天赋 | DataStore_Talents |
| Characters 拍卖/竞价 | DataStore_Auctions |
| Characters 邮件 | DataStore_Mails |
| Characters 法术书 | DataStore_Spells |
| Characters 专业配方 | DataStore_Crafts |
| Characters 要塞任务 | DataStore_Garrisons |
| Characters 盟约名望/羁绊/心能 | DataStore 主模块的盟约/角色查询接口 + 要塞/声望相关模块 |
| Search 全库搜索 | 上述全部 + DataStore_Containers + DataStore_Inventory + DataStore_Crafts + DataStore_Pets（战斗宠物） |
| Guild 成员/AiL/装备 | DataStore_Characters（公会成员）、DataStore_Inventory、DataStore_Stats、公会通讯 |
| Guild 公会银行 | DataStore_Containers（公会银行记录） |
| Achievements | DataStore_Achievements、DataStore_Characters |
| Agenda | DataStore_Agenda（+ 专业冷却/物品计时/地下城重置/日历事件扫描） |
| Grids | 全部：Inventory、Containers、Reputations、Currencies、Quests、Pets、Dungeons、Crafts、Archaeology、Garrisons、Sets/Appearances |
| Options/Tooltip | 全部模块 + Options 表 |

### 10.2 SavedVariables 文件

- Altoholic 自身：
  - `Altoholic_UI_Options`
  - `Altoholic_Tooltip_Options`
  - `Altoholic_Sharing_Options`
  - `Altoholic_Calendar_Options`
  - 各 Tab Options / Columns 表以 `Altoholic_<Tab>Tab_Options` 或 `Altoholic_<Tab>Tab_Columns` 命名
- 数据：
  - `DataStore.lua`
  - `DataStore_*.lua`
- 插件升级注意事项：跨大版本时源码建议清空 SavedVariables 中 Altoholic 与 DataStore 文件

---

## 11. 界面尺寸与模板参数速查

| 项目 | 参数 |
|---|---|
| 主窗口 | 925×530 最小，1085×800 最大 |
| Tab 子框基础 | 758×447 |
| Summary 行 | 行高 18，30 行 |
| Containers 行 | 行高 41，16 行，每行最多 14 列（容器图标 + 空白 + 12 格） |
| Containers All-in-one | 流式网格，每行最多 20 列 |
| Mails 行 | 行高 41，15 行 |
| Recipes 行 | 行高 43，15 行 |
| Search 行 | 行高 41 |
| Guild Members 行 | 行高 18，30 行 |
| Guild Bank 行 | 7 行物品行 |
| Guild Bank 页签 | 最多 8 个 |
| Guild Members 装备面板 | 170px 宽，19 个装备槽 |
| Agenda 事件列表 | 行高 18，18 行 |
| Calendar | 7 列 × 6 行日期按钮（42 个） |
| Grids 行 | 行高 38，17 行，13 列角色 |
| Achievements 行 | 行高 38，17 行，13 列角色 |
| 分页上限 | Grids/Achievements 12 页（`MAX_PAGES=12`） |
| 列选择器 | 13 个职业图标 |
| 可用快捷键 | 聊天命令 `/alto`、`/altoholic`；按键绑定 `ALTOHOLIC` |

---

## 12. 信息展示模式归纳

1. **三种主数据形态**
   - 表格型：Summary、Characters 的 Mails/Auctions/Quest Log/Recipes、Guild Members、Search Results
   - 矩阵型：Grids、Achievements（行=对象，列=角色，格子=图标/数字/勾叉）
   - 面板/网格型：Containers、Spellbook、Talents、Guild Bank、Covenant Renown、Agenda 日历
2. **“汇总 → 明细”深链**
   - Summary 单击角色名 → 角色页 Containers
   - 单击 Summary 技能列 → 角色页对应专业
   - 单击 Mails/Auctions 列 → 角色页对应面板
   - 右键 `View` 可直接打开任意角色子面板
   - 右键菜单可以分组/标记银行/删除记录
3. **高密度信息的降噪方式**
   - 行内只放核心数值/图标；解释统一放悬停 Tooltip
   - 列头 Tooltip 解释列含义与交互方式
   - 状态统一用颜色 + 图标（绿勾/红叉/黄色提示/灰色无数据）
   - 筛选、排序、分组、分页把大量角色拆分到可管理规模
4. **全局入口统一**
   - 开窗：`/alto`、小地图、LDB、插件抽屉、按键
   - 搜索：全局搜索框、`/alto search`、聊天链接、Shift+点击物品格
   - 辅助：Tooltip 计数、商店/拍卖行着色、邮件补全、公会通讯、账号共享
5. **可扩展的模块边界**
   - 每个 Tab 是独立 LoD 插件，缺失依赖/模块时页面降级或显示提示（如 `Tab not loaded yet`、DataStore 模块按钮仅加载时显示）
   - 新增页面主要接：分类树（左侧）+ 筛选栏（顶部）+ 数据视图（右侧）+ 状态栏/合计
   - Grid 型页面只需实现 `GetSize`、`RowSetup`、`ColumnSetup`、`OnEnter`、`OnClick` 即可复用列选择、分页、账户/服务器持久化框架
