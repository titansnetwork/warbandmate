# WarbandMate 战团伙伴

账号级《魔兽世界》正式服（Interface `120107`）战团助手套件。**2.0.0** 为完全重构版：
单一宿主插件 + 领域伴生插件 + 统一声明式设置注册表 + 共享原生界面框架。

> **从 1.x 升级：** v2 不提供迁移。请先删除 `Interface/AddOns` 中所有旧
> `WarbandMate*` 文件夹，并删除/重置旧的 `WarbandMate*.lua` 存档。

## 模块

宿主 `addons/WarbandMate` 为必装核心。模块 ID 同时作为命令 `/wm <id>`。
没有真实数据/操作的模块直接由设置 Schema 生成纯配置页；含展示页的模块自动在最后
提供 `设置 / Settings` 子页。

### 宿主内置页面

| 分类 | 模块 ID |
|---|---|
| 角色 Character | `overview` 战团总览、`matrix` 职业矩阵、`characters` 战团角色、`names` 命名建议、`weekly` 每周进度、`gold` 金币、`profiles` 配置方案 |
| 专业 Professions | `blacksmithing` 锻造、`engineering` 工程学、`alchemy` 炼金术、`enchanting` 附魔、`herbalism` 草药学、`mining` 采矿、`leatherworking` 制皮、`tailoring` 裁缝、`jewelcrafting` 珠宝加工、`inscription` 铭文、`skinning` 剥皮 |
| 界面 Interface | `tooltip` 提示信息、`actionbars` 动作条、`unitframes` 单位框架、`resourcebars` 资源条、`nameplates` 姓名板、`minimap` 小地图、`worldmap` 世界地图、`gearlv` 装备与物品等级、`statspanel` 属性面板、`cameradisplay` 镜头与画面、`uielements` 界面元素 |
| 游戏 Gameplay | `loot` 拾取、`vendor` 商人、`autointeraction` 自动交互 |
| 社交 Social | `chat` 聊天与社交 |
| 任务 Quests | `quest` 任务 |
| 设置 Settings | `about` 关于、`suitesettings` WarbandMate 设置 |

### 伴生插件（8 个）

| 文件夹 | 模块 ID | 分类 | 页面 |
|---|---|---|---|
| `WarbandMate_Inventory` | `inventory` | 界面 | 背包与物品 / Bags & Inventory |
| `WarbandMate_Fishing` | `fishing` | 专业 | 钓鱼 / Fishing |
| `WarbandMate_Cooking` | `cooking` | 专业 | 烹饪 / Cooking |
| `WarbandMate_Archaeology` | `archaeology` | 专业 | 考古学 / Archaeology |
| `WarbandMate_Leveling` | `leveling` | 角色 | 升级 / Leveling |
| `WarbandMate_Macros` | `macros` | 角色 | 宏 / Macros |
| `WarbandMate_Teleport` | `teleport` | 游戏 | 传送 / Teleport |
| `WarbandMate_Waypoint` | `waypoint` | 游戏 | 路径点 / Waypoints |

伴生插件声明 `## Dependencies: WarbandMate`、拥有独立 SavedVariables，并通过
`WarbandMateAPI:DefineModule` 注册。`Inventory` 提供共享 `items@1` 服务，供提示信息、
烹饪、商人等模块按需消费；宿主 `prices@1` 提供 Auctionator/手动/拍卖扫描价格缓存。
Inventory 记录所有角色的背包、材料包、角色/战团银行、已装备物品、离线邮件、拍卖、
公会银行、虚空仓库，以及货币、多公会汇总、带价格估算与 Auctionator 导出的采购清单、
跨容器转移/整理和可选的简化原生背包皮肤。宿主商人页恢复自动补货、灰色物品列表、
提醒与补货清单导出；提示信息新增可选的拍卖参考价、角色与公会银行数量行。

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

   或直接把 `dist/WarbandMate-2.0.0.zip` 解压到 `Interface/AddOns/`。
4. 进入游戏后用 `/wm` 打开窗口。

## 命令

所有命令使用 `/wm`（别名 `/warbandmate`）：

| 命令 | 说明 |
|---|---|
| `/wm` | 打开或关闭主窗口 |
| `/wm show` / `/wm hide` | 显示或隐藏主窗口 |
| `/wm <模块ID>` | 打开指定模块页（如 `/wm tooltip`、`/wm fishing`、`/wm inventory`） |
| `/wm settings [模块ID]` | 打开 WarbandMate 设置或指定模块的设置页 |
| `/wm search <关键词>` | 搜索页面、功能与设置项（支持中英文） |
| `/wm errors [show\|clear\|copy]` | 查看、清除或复制错误日志 |
| `/wm version` | 显示版本、Interface、schema、角色数与错误数 |
| `/wm help` | 列出命令与模块快捷入口 |
| `/wm debug [on\|off]` | 切换调试输出 |
| `/wm inv [scan\|find <文本>\|tobank\|frombank\|towarband\|fromwarband\|toguild\|fromguild\|sortbags\|sortbank\|sortwarband\|cur [ID]\|guilds [物品ID]\|shop [add\|remove\|clear\|list]]` | 背包扫描、跨角色搜索、跨容器转移/整理、货币/公会/采购清单 |
| `/wm vendor [repair\|sell\|junk\|restock [add\|remove <物品ID>\|clear\|list\|export\|buy]]` | 商人修理/出售/补货与补货清单导出 |
| `/wm price [物品ID\|scan <物品ID>\|clear\|status]` | 查询/扫描拍卖行参考价缓存 |

## 开发

v2 源码全部位于 `addons/`。

```bash
python scripts/check_v2.py       # TOC/文件、luac 语法、禁用旧接口与术语扫描
lua tests/v2/run.lua             # 无头运行时测试（tests/v2/stub.lua）
bash scripts/check.sh            # 静态检查 + Lua 测试 + luac -p
bash scripts/package_v2.sh       # 生成并校验 dist/WarbandMate-2.0.0.zip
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
- [`CONTRIBUTING.md`](CONTRIBUTING.md)、[`SECURITY.md`](SECURITY.md)、[`CHANGELOG.md`](CHANGELOG.md)、[`NOTICE.md`](NOTICE.md)

## 许可

MIT，详见 [`LICENSE`](LICENSE)。本项目与暴雪娱乐无关。
