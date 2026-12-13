# WarbandMate

账号级《魔兽世界》战团助手套件：角色名册、装备/宝库快照、覆盖统计、周常清单、常用宏库、配置备份与专业辅助插件。

## 插件组成

| 文件夹 | 显示名 | 状态 | 说明 |
|---|---|---|---|
| `WarbandMate` | WarbandMate 战团伙伴 | 可用 | 宿主：窗口、设置、角色/战团数据、体验增强页、插件 API |
| `WarbandMate_UI` | UIMate 界面助手 | 可用 | 界面移动、隐藏对话头像、跳过过场动画；依赖宿主 |
| `WarbandMate_Quest` | QuestMate 任务助手 | 可用 | 自动接取/交付任务、自动对话选项；依赖宿主 |
| `WarbandMate_Chat` | ChatMate 聊天助手 | 可用 | 复制聊天、聊天菜单入口；依赖宿主 |
| `WarbandMate_Macros` | MacroMate 宏助手 | 可用 | 常用宏库、放大编辑器、字符计数、高亮预览；依赖宿主 |
| `WarbandMate_Fishing` | FishingMate 钓鱼助手 | 可用 | 钓鱼会话、鱼饵、提醒、统计；依赖宿主 |
| `WarbandMate_Cooking` | CookingMate 烹饪助手 | 可用 | 配方、材料、可制作数量、技能 |
| `WarbandMate_Archaeology` | ArchaeologyMate 考古助手 | 可用 | 挖掘点、种族碎片；Retail 遗留内容 |
| `WarbandMate_Inventory` | InventoryMate 库存助手 | 可用 | 账号材料账本，供烹饪/Tooltip 使用 |
| `WarbandMate_Tooltip` | TipMate 提示助手 | 可用 | 物品 Tooltip 显示战团库存/物品 ID |
| `WarbandMate_Gold` | GoldMate 金币助手 | 可用 | 战团金币与角色变化账本 |
| `WarbandMate_Vendor` | VendorMate 商人助手 | 可用 | 修理、出售灰色垃圾、商人状态 |
| `WarbandMate_Teleport` | TeleportMate 传送助手 | 可用 | 传送法术/物品汇总与点击使用 |
| `WarbandMate_Loot` | LootMate 拾取助手 | 可用 | 拾取提示、快速拾取、掉落记录 |

> 专业插件统一使用 `WarbandMate_*` 技术 ID，界面保留 `FishingMate / CookingMate / ArchaeologyMate` 品牌。  
> FishingMate 必须与 WarbandMate 宿主一起安装。

## 安装

把需要的文件夹放到：

```text
World of Warcraft/_retail_/Interface/AddOns/
├── WarbandMate/
└── WarbandMate_Fishing/
```

只装宿主也可以正常使用角色、总览、缺口、活动、命名、宏、配置与同步。

## 命令

```text
/wm                    打开/关闭 WarbandMate
/wm fish               打开钓鱼标签页
/wm fish edit          编辑钓鱼统计面板（移动 / 调整大小）
/wm stats              打开/关闭角色属性面板
/wm edit               进入/退出布局编辑模式（HUD 拖动、缩放）
/wm panel <id> [on|off] 开关 HUD 面板
/wm resetlayout        重置窗口与 HUD 布局
/wm cook               打开烹饪标签页
/wm arch               打开考古标签页
/wm gold               打开金币标签页
/wm tip                打开体验增强页
/wm options            打开设置
/wm tab <id>           切换标签页
/wm enhance            打开体验增强页
/wm enhance list       列出已安装增强模块
/wm modules            同 /wm enhance（兼容别名）
/wm quest              打开任务模块
/wm chat [all|show]    复制聊天
/wm ui                 打开界面模块
/wm ui reset           重置已移动的界面位置
/wm macros             打开宏库（MacroMate）
/mm                    打开宏库（MacroMate 别名）
/wm scan               刷新当前角色数据
/wm errors             错误日志
/wm version            版本与诊断
```

钓鱼插件仍保留：

```text
/fm                    打开/关闭钓鱼面板
/fm options            钓鱼设置
/fm session end|reset  会话管理
```

## 文档

- `docs/SUITE_PLAN.md`：子插件组合、命名、与宿主关系、专业功能与路线图
- `docs/PLUGIN_API.md`：插件 API 与接入示例
- `docs/DEPLOY_SITE.md`：wm.titans.network 部署说明
- `docs/ENGINEERING.md`：工程化梳理与质量门禁
- `docs/CHARACTER_PLAN.md`：角色 2.0 规划
- `docs/MACRO_PLAN.md`：宏库规划
- `WarbandMate/README.md`：宿主功能说明
- `WarbandMate_Fishing/README.md`：钓鱼插件说明

## 下载

<https://wm.titans.network/>

## 开发

```bash
./scripts/check.sh      # 版本/本地化/命名检查，可选 Lua 语法检查
./scripts/package.sh    # 生成 dist/WarbandMate-<version>.zip
./scripts/build_site.sh # 构建静态下载站并同步到部署目录
./scripts/deploy-site.sh# 构建并刷新公开站点
```

无头测试：

```bash
./tests/run.sh
```

没有 WoW 客户端时，语法与无头 UI 测试通过 luaparse/fengari stub 完成；真实 API 仍需在游戏内验证。

## Windows 工具

`tools/` 提供一组 PowerShell 脚本，不依赖 git 或 bash，用于更新、部署和读取运行日志：

| 脚本 | 作用 |
|---|---|
| `tools/update.ps1` | 从 GitHub 下载 main 分支最新源码并部署到游戏目录；覆盖本地修改前会备份 |
| `tools/deploy.ps1` | 把当前工作区同步到 `_retail_\Interface\AddOns`，并清理上游已删除的文件 |
| `tools/Get-WarbandMateLog.ps1` | 读取 `WarbandMateDB.errors`，按时间倒序输出运行错误 |

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools\update.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tools\deploy.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tools\Get-WarbandMateLog.ps1 -Last 20
```

日志参数：`-Full` 输出完整堆栈，`-Json` 输出机器可读格式，`-Since 60` 只看最近 60 分钟。WoW 只在 `/reload` 或退出时写入 SavedVariables，读到旧文件时先在游戏内 `/reload`。部署后同样需要 `/reload` 才会加载新代码。

在 OpenCode 中可直接使用 `/wowlog` 命令或 `wow-runtime-logs` 技能读取日志。

## 版本

- 宿主版本：`1.5.4`
- 任务插件版本：`1.1.0`
- 聊天插件版本：`1.1.0`
- 界面插件版本：`1.1.0`
- 宏插件版本：`1.1.0`
- 钓鱼插件版本：`1.2.1`
- 库存插件版本：`1.1.0`
- 烹饪插件版本：`1.0.0`
- 考古插件版本：`1.0.0`
- 提示插件版本：`1.0.0`
- 金币插件版本：`1.0.0`
- 商人插件版本：`1.2.0`
- 传送插件版本：`1.1.1`
- 拾取插件版本：`1.0.1`
- 套件包版本取宿主版本
