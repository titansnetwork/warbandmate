# WarbandMate 战团伙伴

账号级《魔兽世界》正式服（Interface `120107`）战团插件组合。**2.1.0** 在 v2 重构基础上
新增战团汇总与矩阵、成就、日程日历、扩展搜索与更完整的提示信息：单一宿主插件 + 领域伴生插件 + 统一声明式设置注册表 + 共享原生界面框架。

> **从 1.x 升级：** v2 不提供迁移。请先删除 `Interface/AddOns` 中所有旧
> `WarbandMate*` 文件夹，并删除/重置旧的 `WarbandMate*.lua` 存档。

## 模块

宿主 `addons/WarbandMate` 为必装核心。模块 ID 同时作为命令 `/wbm <id>`。
没有真实数据/操作的模块直接由设置 Schema 生成纯配置页；含展示页的模块自动在最后
提供 `设置 / Settings` 子页。

### 宿主内置页面

| 分类 | 顶层页面 | 包含模块 / 子页 |
|---|---|---|
| 角色 Character | 战团汇总 | `overview` 职业分布、`matrix` 种族分布、`summary` 账号汇总 / 活动总览、`grids` 装备/货币/专业/史诗钥石/声望/任务矩阵、`achievements` 成就矩阵；未分组顶级页 `characters` 战团角色、`names` 命名建议 |
| 角色 Character | 升级 | `leveling` 当前进度、升级记录、HUD 设置 |
| 物品 Items | 背包与物品 | `inventory` 物品搜索/货币/公会银行/采购清单、`gearlv` 装备与物品等级、`itemoverlay` 物品图标叠加（容器操作在搜索页工具栏） |
| 物品 Items | 商人补货 | `vendor` 补货清单、自动补货与提醒 |
| 物品 Items | 拾取 | `loot` 最近拾取、自动拾取与通知 |
| 物品 Items | 金币与账本 | `gold` 余额总览 + `ledger` 流水总览/拍卖行/商人往来/往来记录 |
| 探索 Explore | 地下城与团队副本 | `dungeon` 副本列表、副本详情（难度战利品、路线、锁定与收藏进度）、地下堡 |
| 探索 Explore | 地图与传送 | `teleport` 传送、`mapnotes` 地图笔记、`waypoint` 路径点 |
| 探索 Explore | 任务 / 日程提醒 | `quest` 任务日志 + 自动设置、`agenda` 提醒列表 / 日历 |
| 藏品 Collection | 藏品 | `collection` 藏品目录、心愿单、收集进度、预览与设置 |
| 界面 Interface | 提示信息 · 动作条 · 单位与姓名板 · 小地图与世界地图 · 聊天 · 自动交互 · 画面与窗口 · 信息栏 | `tooltip`、`actionbars`、`unitframes`/`resourcebars`/`nameplates`/`statspanel`、`minimap`/`worldmap`、`chat`、`autointeraction`、`cameradisplay`/`uielements`/`windowmove`、`infobar` |
| 宏 Macros | 宏 | `macros` 通用宏、常用宏、编辑器快速命令 |
| 专业 Professions | 专业总览 | `professions` 总览卡片与 11 个专业专页；另有钓鱼 / 烹饪 / 考古学三个专业专页 |
| 设置 Settings | 关于 · 配置方案 · WarbandMate 设置 | `about`、`profiles`、`suitesettings` |

> 页面组内的旧模块 ID 和 `/wbm <id>` 命令保持兼容（例如 `/wbm blacksmithing` 会直接打开
> 锻造页面）。旧的 `weekly` 模块已从注册表移除；它的快照字段并入常驻的
> 常驻角色扫描器（`characters`），旧 `db.weekly` 仅作为兼容数据保留可写。

按设计不做：在线账号共享（使用 `profiles.sync` 文本导出/导入）、旧资料片要塞/盟约/天赋/法术书、
公会通讯或远程公会成员装备请求，以及打包第三方库或 Altoholic/DataStore 静态数据库。

### 伴生插件（10 个）

| 文件夹 | 模块 ID | 分类 | 页面 |
|---|---|---|---|
| `WarbandMate_Inventory` | `inventory` | 物品（背包与物品） | 背包与物品 / Bags & Items |
| `WarbandMate_Fishing` | `fishing` | 专业 | 钓鱼 / Fishing |
| `WarbandMate_Cooking` | `cooking` | 专业 | 烹饪 / Cooking |
| `WarbandMate_Archaeology` | `archaeology` | 专业 | 考古学 / Archaeology |
| `WarbandMate_Leveling` | `leveling` | 角色 | 升级 / Leveling |
| `WarbandMate_Macros` | `macros` | 宏 | 宏 / Macros |
| `WarbandMate_Teleport` | `teleport` | 探索（地图与传送） | 传送 / Teleport |
| `WarbandMate_Waypoint` | `waypoint` | 探索（地图与传送） | 路径点 / Waypoints |
| `WarbandMate_Dungeon` | `dungeon` | 探索 | 地下城与团队副本 / Dungeons & Raids |
| `WarbandMate_MapNotes` | `mapnotes` | 探索（地图与传送） | 地图笔记 / Map Notes |

伴生插件声明 `## Dependencies: WarbandMate`、拥有独立 SavedVariables，并通过
`WarbandMateAPI:DefineModule` 注册。`Inventory` 提供共享 `items@1` 服务，供提示信息、
烹饪、商人等模块按需消费；宿主 `prices@1` 提供 Auctionator/手动/拍卖扫描价格缓存。
Inventory 记录所有角色的背包、材料包、角色/战团银行、已装备物品、离线邮件、拍卖、
公会银行、虚空仓库，以及货币、多公会汇总、带价格估算与 Auctionator 导出的采购清单、
跨容器转移/整理和可选的简化原生背包皮肤。`商人补货` 页面提供自动补货、耐久/背包
提醒与补货清单导出；提示信息提供可选的物品/法术 ID、单位目标信息、拍卖参考价与账本行情、
存储/角色/公会/页签数量、配方来源与学习状态、收藏/可催化状态、玩家/货币/任务/成就 ID
以及物品等级与出售价格行。

## 安装

1. 退出游戏（或准备 `/reload`）。
2. 如从 1.x 升级，删除旧 `WarbandMate*` 文件夹及旧 SavedVariables。
3. 把 `addons/` 中需要的文件夹复制到：

   ```text
   World of Warcraft/_retail_/Interface/AddOns/
   ├── WarbandMate/
   ├── WarbandMate_Inventory/
   └── ...（可选伴生插件）
   ```

   或直接把 `dist/WarbandMate-2.1.0.zip` 解压到 `Interface/AddOns/`。
4. 进入游戏后用 `/wbm` 打开窗口。

## 命令

所有命令使用 `/wbm`（别名 `/warbandmate`）。`/wm` 已被暴雪客户端用于世界标记命令，WarbandMate 不再注册该别名。

| 命令 | 说明 |
|---|---|
| `/wbm` | 打开或关闭主窗口 |
| `/wbm show` / `/wbm hide` | 显示或隐藏主窗口 |
| `/wbm <模块ID>` | 打开指定模块页（如 `/wbm tooltip`、`/wbm fishing`、`/wbm inventory`） |
| `/wbm settings [模块ID]` | 打开 WarbandMate 设置或指定模块的设置页 |
| `/wbm search <关键词>` | 搜索页面、功能与设置项（支持中英文） |
| `/wbm errors [show\|clear\|copy]` | 查看、清除或复制错误日志 |
| `/wbm version` | 显示版本、Interface、schema、角色数与错误数 |
| `/wbm help` | 列出命令与模块快捷入口 |
| `/wbm debug [on\|off]` | 切换调试输出 |
| `/wbm inv [scan\|find <文本>\|tobank\|frombank\|towarband\|fromwarband\|toguild\|fromguild\|sortbags\|sortbank\|sortwarband\|cur [ID]\|guilds [物品ID]\|shop [add\|remove\|clear\|list]]` | 背包扫描、跨角色搜索、跨容器转移/整理、货币/公会/采购清单 |
| `/wbm vendor [restock [add\|remove <物品ID>\|clear\|list\|export\|buy]]` | 补货清单、自动补货与 Auctionator 导出 |
| `/wbm price [物品ID\|scan <物品ID>\|clear\|status]` | 查询/扫描拍卖行参考价缓存 |

## 开发

v2 源码全部位于 `addons/`。

```bash
python scripts/check_v2.py       # TOC/文件、luac 语法、禁用旧接口与术语扫描
lua tests/v2/run.lua             # 无头运行时测试（tests/v2/stub.lua）
bash scripts/check.sh            # 静态检查 + Lua 测试 + luac -p
bash scripts/package_v2.sh       # 生成并校验 dist/WarbandMate-2.1.0.zip
```

Windows 下可直接运行 `python scripts\check_v2.py`、`lua tests\v2\run.lua`，并用
`tools/deploy.ps1` 将 `addons/` 部署到游戏目录（自动备份并清理旧 `WarbandMate*`
文件夹）。部署后请在游戏内 `/reload`，再用 `tools\Get-WarbandMateLog.ps1` 检查日志。

### 文档

- [`docs/v2/CONTRACT.md`](docs/v2/CONTRACT.md)：开发契约、Manifest 与 API
- [`docs/v2/ARCHITECTURE.md`](docs/v2/ARCHITECTURE.md)：运行时、注册表、生命周期与界面结构
- [`docs/v2/TERMINOLOGY.md`](docs/v2/TERMINOLOGY.md)：分类、页面名称与禁用术语
- [`docs/v2/UI_STANDARD.md`](docs/v2/UI_STANDARD.md)：布局、样式 Token、组件与设置规范
- [`docs/v2/COMPONENTS.md`](docs/v2/COMPONENTS.md)：标准 GUI 与业务组件清单/调用方式
- [`docs/v2/ENGINEERING_RULES.md`](docs/v2/ENGINEERING_RULES.md)：强制工程一致性规则
- [`docs/v2/WOW_API_NOTES.md`](docs/v2/WOW_API_NOTES.md)：已验证的 WoW API/机制登记（`WOW-xxx`）
- [`docs/v2/QUALITY_AUDIT_2026-12-24.md`](docs/v2/QUALITY_AUDIT_2026-12-24.md)：当前实现全方位审计与规划完成状态
- [`CONTRIBUTING.md`](CONTRIBUTING.md)、[`SECURITY.md`](SECURITY.md)、[`CHANGELOG.md`](CHANGELOG.md)、[`NOTICE.md`](NOTICE.md)

## 许可

MIT，详见 [`LICENSE`](LICENSE)。本项目与暴雪娱乐无关。
