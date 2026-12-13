# FishingMate 钓鱼助手

一个面向《魔兽世界》正式服（Retail）的合规钓鱼辅助插件。功能参考 Better Fishing 与 Better Fishing Forever 的交互，但为独立实现，不包含任何自动输入或语音自动操作。

- 目标客户端：正式服 `12.1.7`（build 71401）
- TOC Interface：`120107`
- 需要 WarbandMate 宿主插件
- 不需要 Ace3
- 自带渐变底图标：已接入 TOC 图标、AddonCompartment 和统计面板标题
- 不复制 Better Fishing / Better Fishing Forever 的代码或素材

## 安装

把 `WarbandMate_Fishing` 文件夹放到：

```text
World of Warcraft/_retail_/Interface/AddOns/WarbandMate_Fishing
```

确保 `WarbandMate_Fishing.toc` 与文件夹同名，并先安装 `WarbandMate` 宿主。进入游戏后在角色选择界面启用插件。

## 按键

1. 打开“设置 > 按键”
2. 找到 `FishingMate` 分类
3. 绑定“抛竿 / 收杆”
4. 可选绑定“收杆 / 小范围互动”，用于单独收杆和近距离互动

钓鱼流程：

1. 按一次绑定的键：抛竿
2. 听到咬钩音效后，再按一次同一个键：收杆/交互
3. 重复

插件使用游戏的 Soft Targeting / Interact 机制，不会自动施法或自动收杆。

## 功能

- 一键抛竿/收杆（同一个键，自动在“钓鱼”和“交互”之间切换）
- 右键双击抛竿/收杆（默认关闭，可在设置中开启并调节间隔）
- 钓鱼时增强音效（默认关闭）：降低音乐/环境音，提高 SFX，结束或下线后恢复
- 上鱼提示（默认关闭）：钓到鱼时播放提示音、屏幕闪光、提示框抖动、手柄震动，可分别开启，设置页可预览
- 自动配置 Soft Targeting CVar（默认开启，可关闭，并恢复原设置）
- 屏蔽附近 NPC（默认开启）：钓鱼时关闭 NPC 软目标图标，只保留游戏物体软目标
- 小范围互动（默认 12 码），减少误选远处目标
- 键盘与手柄绑定（手柄使用游戏自带 GamePad 绑定）
- 自动装备鱼竿（默认开启）、自动使用鱼饵（默认关闭，支持优先级列表）
- 自动拾取渔获（默认关闭，可在设置中开启）
- 停止钓鱼/进入战斗时恢复武器
- 会话统计：抛竿、渔获、时长、渔获/小时、金币/小时、最佳渔获、钓鱼技能、区域、鱼饵
  - 当前价值按供应商价格计算；Auctionator/TSM 拍卖估价留到 Phase 3
- 渔获弹窗
- 本地历史记录（最近 20 次会话）
- 设置面板：`/fm` 或 `/fishmate`
- 统计面板：`/fm panel`

## 命令

```text
/wm fish                 打开宿主里的钓鱼标签页（需要 WarbandMate）
/fm options              打开设置
/fm panel                显示/隐藏统计面板
/fm session end          结束当前会话并恢复武器
/fm session reset        丢弃当前会话
/fm session status       显示会话状态
/fm history              查看最近 5 次会话
/fm debug on|off|toggle  调试输出
/fm errors               查看错误日志
/fm errors copy          复制诊断信息
/fm errors clear         清空错误日志
/fm version              版本与诊断信息
/fm help                 帮助
```

兼容旧的 `/fm end`、`/fm reset`、`/fm debug`、`/fm panel`。

## 鱼饵优先级

设置页中的“鱼饵优先级”填写物品 ID，用逗号分隔，例如：

```text
241145, 241147, 241149, 241151, 277821, 281022
```

默认值是 Midnight 12.x 的几种鱼饵。插件会从左到右选择第一个背包里存在且当前未激活的鱼饵。留空表示关闭自动鱼饵。

## 重要限制

- **不做语音识别自动收杆/自动放杆。** WoW 插件没有麦克风 API，插件不能读取语音；外部程序模拟按键属于自动输入/机器人行为，违反 Blizzard ToU，存在封号风险。
- **不做自动抛竿/自动循环。** 每次抛竿和收杆都必须由玩家按键触发。
- **插件无法检测“浮标下沉”。** 客户端没有向插件暴露鱼咬钩事件，浮标动画和 3D 水花声都读不到。插件的“上鱼提示”是在钓到鱼（钓鱼拾取窗口就绪）时触发，用于确认收获，不能提醒你何时收杆；想抓咬钩请用“增强音效”听水花声。
- **“抖动”是视觉提示。** 它只移动插件自己的提示框，不是游戏镜头震动。真震动请用“手柄震动”，需要启用手柄支持并连接手柄（12.1.7+），键鼠玩家无效果；该选项不会影响键鼠操作。
- **不复制 Better Fishing 的代码。** Better Fishing 为 All Rights Reserved；本插件是独立实现。
- 服务器排行榜需要后端，本版本不包含。

## 测试清单

由于开发环境没有安装 WoW，以下项目需要在游戏中实际验证：

- [ ] 插件能正常加载，无 Lua 报错
- [ ] 插件列表/AddonCompartment/统计面板标题能显示渐变图标
- [ ] 绑定“抛竿 / 收杆”后，按一次能抛竿
- [ ] 抛竿后按同一个键能收杆/交互
- [ ] 右键双击抛竿/收杆正常，关闭选项后不影响正常右键视角
- [ ] 钓鱼时音乐/环境音降低，结束后恢复
- [ ] 重载界面/下线后音效设置恢复
- [ ] 钓到鱼时提示音、屏幕闪光、提示框抖动、手柄震动按开关独立生效
- [ ] 提示只在钓到鱼时触发，不会在空竿/取消时误报
- [ ] 接手柄时“手柄震动”生效；无手柄时无效果也不报错
- [ ] 设置页“预览”按钮能触发提示，未启用提示时有提示文字
- [ ] Soft Targeting 设置生效，禁用插件后恢复
- [ ] 自动装备鱼竿、自动使用鱼饵正常
- [ ] 进入战斗时恢复武器；战斗结束后不重复换装
- [ ] 渔获统计、弹窗、金币/小时正确
- [ ] `/fm panel`、`/fm end`、`/fm reset` 正常
- [ ] 与常见插件（WeakAuras、ElvUI、Auctionator 等）无明显冲突

## 翻译键命名

所有 `Localization.lua` 键使用 `WM_FISH_<模块>_<键>`：

- `WM_FISH_CORE_*`：核心与绑定
- `WM_FISH_FISHING_*`：抛竿/收杆
- `WM_FISH_ALERT_*`：上鱼提示
- `WM_FISH_GEAR_*`：鱼竿/鱼饵
- `WM_FISH_TRACKING_*`：会话统计
- `WM_FISH_UI_*`：统计面板/弹窗
- `WM_FISH_OPTIONS_*`：设置页
- `WM_FISH_COMMANDS_*`：命令帮助
- `WM_FISH_ERRORS_*`：错误日志

## 文件结构

```text
FishingMate/
├── FishingMate.toc
├── Bindings.xml
├── Localization.lua
├── ErrorLog.lua
├── Core.lua
├── Fishing.lua
├── Alert.lua
├── Gear.lua
├── Tracking.lua
├── UI.lua
├── Options.lua
├── media/
│   └── icon.tga
├── sounds/
│   └── catch.mp3
└── README.md
```

## 版本

`0.2.0` — 上鱼提示、错误日志/命令体系、懒加载、渐变图标；命令兼容旧写法。
