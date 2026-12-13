# WarbandMate 工程化梳理

> 本文记录当前工程状态、已完成优化、剩余债务与质量门禁。

## 1. 当前结构

```text
wow/
├── WarbandMate/                 # 宿主 addon
├── WarbandMate_Fishing/         # 钓鱼插件（依赖宿主）
├── docs/                        # 规划与 API 文档（不打包）
├── scripts/                     # 校验与打包
├── archive/                     # 历史资料
├── README.md
└── WarbandMate-1.0.0.zip        # 临时产物，正式产物放 dist/
```

## 2. 已完成

- `RoleMate` → `WarbandMate` 全量重命名：文件夹、TOC、DB、窗口、全局函数、命令、本地化键。
- 本地化前缀统一为 `WM_*`；`/rm` 已移除，主命令 `/wm`。
- FishMate 迁移为 `WarbandMate_Fishing`：
  - 显示名 `FishingMate`，技术 ID `WarbandMate_Fishing`
  - SavedVariables `WarbandMate_FishingDB`
  - 本地化前缀 `WM_FISH_*`
  - `## Dependencies: WarbandMate`
  - 注册宿主标签页与 `/wm fish`
- 宿主插件 API v1：
  - `RegisterPlugin` / `GetPlugin` / `GetPlugins`
  - 标签页、命令、生命周期、错误边界
  - `WarbandMateAPI` 全局入口
- FishMate 删除重复 `ErrorLog.lua`，改用宿主统一错误日志。
- 规划文档移出 addon 目录，避免进入发布包。
- 新增 功能模块注册表与“模块”标签页。
- 新增 DataHub v1（stream 注册/快照/订阅）与 `WarbandMate_Inventory` 插件。
- 增加根 README、`.gitignore`、`scripts/check`、`scripts/package`。

## 3. 主要债务

| 债务 | 影响 | 优先级 |
|---|---|---|
| `WarbandMate_Fishing/Core.lua` 仍保留命令/事件/DB 框架 | 与宿主 Core 部分重复 | 高 |
| `Options.lua` 仍是独立设置框架 | 未进入宿主设置中心 | 中 |
| DataHub/Services 仍是 v1 | Cooking 需要更多 provider | 中 |
| 测试 harness 仍在仓库外 | 回归不可复现 | 高 |
| 没有 `.luacheckrc` / 格式化配置 | 风格漂移 | 中 |
| 插件没有设置页注册 API | 设置分散 | 中 |
| 没有统一版本清单 | 套件版本/插件版本易混 | 低 |
| 考古未决定 Retail/Classic | 影响阶段 5 | 中 |

## 4. 目标架构

```text
WarbandMate/
├── Core/
│   ├── Init.lua
│   ├── Database.lua
│   ├── PluginRegistry.lua
│   ├── DataHub.lua
│   ├── Settings.lua
│   └── Widgets.lua
├── Modules/
│   ├── Characters/
│   ├── Names/
│   ├── Macros/
│   ├── Activities/
│   ├── Gaps/
│   ├── Overview/
│   ├── Profile/
│   └── Sync/
├── Services/
│   ├── Items.lua
│   ├── Recipes.lua
│   ├── Professions.lua
│   └── Prices.lua
├── Locales/
└── media/
```

插件：

```text
WarbandMate_Fishing/
├── WarbandMate_Fishing.toc
├── Host.lua            # 注册标签页/命令
├── Localization.lua    # 仅插件自己的 WM_FISH_* 键
├── Core.lua            # 插件运行时（后续瘦身）
├── Tracking.lua
├── UI.lua
├── Options.lua
└── Bindings.xml
```

## 5. 重构顺序

1. **插件 API 稳定化**：补 `RegisterSettingsPage`、`RegisterCommand`（已完成）、`RegisterDashboardCard`。
2. **DataHub v1**：先做 `characters`、`inventory.items`、`professions` 三个 provider。
3. **Inventory 插件**：作为 Cooking/Tooltip/Gold 的数据底座。
4. **FishMate Core 瘦身**：把通用命令/事件/DB 逻辑抽到宿主插件运行时；插件只保留领域逻辑。
5. **设置中心**：插件设置页注册，替换独立 Options 框架。
6. **测试迁移**：把无头 harness 放入 `tests/`，加 CI。

## 6. 质量门禁

发布前必须通过：

```bash
./scripts/check.sh
./scripts/package.sh
```

`scripts/check.sh` 当前检查：

- TOC 版本与 `Core.lua` 的 `ns.version` 一致。
- TOC 列出的文件存在。
- `WarbandMate_*` 插件声明 `## Dependencies: WarbandMate`。
- 插件 `Host.lua` 调用 `WarbandMateAPI:RegisterPlugin`。
- 本地化 enUS/zhCN 键集合一致。
- 代码中使用的 `L.WM_*` / `L.WM_FISH_*` 键都有定义。
- 运行时代码不包含旧命名 `RoleMate` / `RM_` / `/rm`。
- 可选：luaparse 语法检查、luacheck。

后续加入：

- 无头 UI harness（登录、标签页、插件注册、错误降级）。
- schema 迁移测试。
- 打包产物内容断言。
- GitHub Actions / pre-commit。

## 7. 性能与合规

- DataHub 轮询间隔不低于 5 秒；事件驱动优先。
- 背包/银行扫描合并到 `BAG_UPDATE_DELAYED`。
- 物品缓存设上限（建议 5000 条），按 `GET_ITEM_INFO_RECEIVED` 刷新。
- 历史记录上限：会话 20 条/角色。
- 不在 `OnUpdate` 做重活。
- 不在战斗中修改受保护框架。
- 不自动施法/交互/购买/制作/考古。
- 不发送外部网络请求。

## 8. 发布流程

1. 更新 `WarbandMate.toc` / `Core.lua` 版本。
2. 更新各插件 TOC / `Core.lua` 版本。
3. 更新 `CHANGELOG.md`。
4. `./scripts/check.sh`
5. 游戏内冒烟：只装宿主、宿主+钓鱼、禁用钓鱼。
6. `./scripts/package.sh`
7. 上传 `dist/WarbandMate-<version>.zip`。
