# WarbandMate 插件 API（v1）

本文描述当前已实现的插件接入方式。专业插件必须依赖 `WarbandMate` 宿主。

## TOC 模板

```toc
## Interface: 120107
## Title: FishingMate |cff00ff98钓鱼助手|r
## Version: 1.0.0
## SavedVariables: WarbandMate_FishingDB
## Dependencies: WarbandMate
## OptionalDeps: Auctionator, TradeSkillMaster, Baganator
```

## 最小插件

```lua
local addonName, ns = ...
local L = ns.L

local function CreateTab(panel)
    local hostUI = WarbandMateAPI:GetUI()
    local label = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    label:SetPoint("TOPLEFT", 0, 0)
    label:SetText("Hello")

    local button = hostUI:CreateButton(panel, "Refresh", 100, 22, function()
        panel.refresh(panel)
    end)
    button:SetPoint("TOPLEFT", 0, -30)

    function panel:Refresh()
        label:SetText("Updated")
    end
    panel.refresh = panel.Refresh
end

WarbandMateAPI:RegisterPlugin({
    id = "example",
    pluginApi = 1,
    version = "1.0.0",
    name = "ExampleMate",
    tabs = {
        { id = "example", name = "Example", create = CreateTab },
    },
    OnEnable = function(plugin)
        -- 注册事件、启动计时器
    end,
    OnDisable = function(plugin)
        -- 保存状态、取消计时器
    end,
})

WarbandMateAPI:RegisterCommand("example", {
    usage = "/wm example",
    help = "Open the example tab",
    run = function()
        WarbandMateAPI:OpenTab("example")
    end,
})
```

## 已实现 API

| API | 说明 |
|---|---|
| `WarbandMateAPI.pluginVersion` | 当前插件 API 版本，当前为 `3` |
| `WarbandMateAPI:RegisterPlugin(plugin)` | 注册插件；返回 `true` 或 `false, reason` |
| `WarbandMateAPI:GetPlugin(id)` | 获取插件描述符 |
| `WarbandMateAPI:GetPlugins()` | 获取按注册顺序排列的插件列表 |
| `WarbandMateAPI:RegisterTab(id, name, createFn, group)` | 直接注册一个标签页（一般用 `tabs`）；`group` 见下方分组约定 |
| `WarbandMateAPI:OpenTab(id)` | 打开标签页 |
| `WarbandMateAPI:RequestRefresh()` | 请求宿主刷新当前标签页 |
| `WarbandMateAPI:RegisterCommand(name, spec)` | 注册 `/wm <name>` 子命令 |
| `WarbandMateAPI:GetUI()` | 获取宿主 UI 组件表（`CreateButton` 等） |
| `WarbandMateAPI:GetDataHub()` | 获取只读 DataHub |
| `WarbandMateAPI:RegisterService(name, service)` | 注册共享只读服务 |
| `WarbandMateAPI:GetService(name)` | 获取共享只读服务 |
| `WarbandMateAPI:RegisterEvent(event, callback)` | 使用宿主事件总线注册事件 |
| `WarbandMateAPI:UnregisterEvent(entry)` | 注销事件 |
| `WarbandMateAPI:SafeCall(label, func, ...)` | 带错误边界的调用 |
| `WarbandMateAPI:GetCurrentCharacter()` | 当前角色快照 |
| `WarbandMateAPI:Print(message)` | 统一聊天输出 |
| `WarbandMateAPI:Debug(message)` | 调试输出 |
| `WarbandMateAPI:LogError(pluginID, message)` | 写入统一错误日志 |
| `WarbandMateAPI.ErrorLog` | 共享错误日志实例 |
| `WarbandMateAPI:RegisterFeatureModule(module)` | 注册一个功能模块 |
| `WarbandMateAPI:CreateFeatureModule(spec)` | 创建带 SavedVariables 的功能模块 |
| `WarbandMateAPI:GetFeatureModules()` | 获取已注册模块 |
| `WarbandMateAPI:GetFeatureModule(id)` | 获取单个模块 |
| `WarbandMateAPI:IsFeatureEnabled(moduleID, featureID)` | 查询模块功能开关 |
| `WarbandMateAPI:SetFeatureEnabled(moduleID, featureID, enabled)` | 设置模块功能开关 |
| `WarbandMateAPI:GetFeatureOption(moduleID, featureID, key)` | 读取模块功能选项 |
| `WarbandMateAPI:SetFeatureOption(moduleID, featureID, key, value)` | 写入模块功能选项 |
| `WarbandMateAPI:OpenEnhancements()` | 兼容入口：打开 ESC 设置根页（功能模块开关已分到各自模块的 ESC 页） |
| `WarbandMateAPI:OpenModules()` | `OpenEnhancements()` 的兼容别名 |

## 描述符字段

```lua
{
    id = "fishing",          -- 必填，唯一
    pluginApi = 1,           -- 必填，插件要求的 API 版本
    version = "1.0.0",       -- 建议填写
    name = "FishingMate",    -- 显示名
    tabs = {                 -- 可选，标签页数组
        { id = "fishing", name = "钓鱼", group = "profession", create = function(panel) end },
    },
    OnRegister = function(plugin) end,  -- 可选
    OnEnable = function(plugin) end,    -- 可选
    OnDisable = function(plugin) end,   -- 可选
}
```

规则：

- `id` 必须唯一；重复注册会被拒绝。
- `pluginApi` 大于宿主 `pluginVersion` 会被拒绝。
- `tabs[].id` 必须唯一；`create` 必须是函数。
- `tabs[].group` 声明标签页分组（见下方“分组与排序”），缺省归入 `other`。
- `OnEnable` 在 `PLAYER_LOGIN` 后调用；如果插件在登录后才注册，宿主会立即补调。
- `OnDisable` 在登出/禁用时调用。
- 标签页 `panel` 由宿主创建；插件设置 `panel.refresh` 即可参与宿主刷新。
- 插件错误由宿主 `SafeCall` 捕获，并带插件 ID 写入统一错误日志。

## 功能模块

小型增强不需要独立标签页，注册为功能模块即可，宿主会在 ESC 设置里为每个功能模块生成自己的子页面（按功能分节渲染开关与选项）：

```lua
WarbandMateAPI:CreateFeatureModule({
    addonName = "WarbandMate_Example",
    id = "example",
    name = "ExampleMate",
    description = "示例模块",
    order = 100,
    savedVariable = "WarbandMate_ExampleDB",
    defaults = {
        schemaVersion = 1,
        settings = { enabled = {}, options = {} },
    },
    features = {
        {
            id = "example.copy",
            name = "复制示例",
            description = "复制当前示例内容。",
            default = false,
            options = {
                { key = "includeHeader", type = "boolean", default = true, name = "包含标题" },
            },
        },
    },
    OnFeatureChanged = function(module, featureID, enabled)
        -- 注册/注销事件，或启动/停止功能
    end,
    OnOptionChanged = function(module, featureID, key, value)
        -- 选项变化时更新行为
    end,
})
```

规则：

- 模块 `id` 唯一；功能 `id` 在模块内唯一。
- `addonName` 与 `savedVariable` 同时提供时，`CreateFeatureModule` 会等待该 addon 的 `ADDON_LOADED`，初始化存档并注册模块。
- `default` 默认 `false`；ESC 设置页目前只渲染 `type = "boolean"` 的选项。
- 设置存储在模块自己的 SavedVariables 中，例如 `WarbandMate_ExampleDB.settings`。
- `OnFeatureChanged(module, featureID, enabled)` 在玩家切换开关时调用；登录时宿主会对已启用功能补调一次。
- `OnOptionChanged(module, featureID, key, value)` 在选项变化时调用。
- 功能实现必须遵守“不自动输入、不自动施法”的合规约束。

## 分组与排序

主窗口标签页与 ESC 设置页共用同一套分组优先级（官方术语）：

| group | 显示名 | 说明 |
|---|---|---|
| `interface` | 界面 | 总览、拾取、宏、商人、聊天、提示、界面增强 |
| `character` | 角色 | 角色、金币、命名、配置、同步 |
| `quest` | 任务 | 活动、传送、任务自动化 |
| `profession` | 专业 | 钓鱼、烹饪、考古等专业子模块 |
| `other` | 其他 | 未声明分组的插件（兜底） |
| `settings` | 设置 | 诊断等宿主设置页 |

- 插件在 `tabs[].group` 声明分组；宿主插件在 `Options.lua` 的 `PAGE_GROUP_BY_OWNER` 中按 ownerId 归组。新增模块必须二选一声明，否则落入 `other`。
- 标签页按组排序渲染，组间有加宽间距，分组名只出现在悬浮提示中。
- ESC 页在收集完成后统一按组刷新排序（延迟注册），不要依赖 addon 加载顺序。
- 页内配置项超过约 6 项时用原生分节标题（`CreateSettingsListSectionHeaderInitializer` / 描述符 `type = "header"`）分组。

## 数据与存档

- 插件拥有自己的 SavedVariables，例如 `WarbandMate_FishingDB`。
- 插件自己维护 `schemaVersion` 与迁移。
- 宿主不读取/修改插件业务数据。
- 插件之间不直接调用；共享数据通过宿主 `DataHub` 与 `Services`。

## 生命周期与加载顺序

1. `## Dependencies: WarbandMate` 保证宿主先加载。
2. 插件文件加载时调用 `RegisterPlugin`。
3. 宿主 `PLAYER_LOGIN` 调用 `OnEnable`。
4. 宿主登出时调用 `OnDisable`。
5. 插件注册晚于登录时，`RegisterPlugin` 会立即补调 `OnEnable`。

## DataHub

DataHub 是只读数据流，宿主与插件都可以注册 provider，订阅者拿缓存快照：

```lua
local hub = WarbandMateAPI:GetDataHub()

hub:RegisterStream({
    id = "fishing.session",
    version = 1,
    poll = 15,
    collect = function(ctx)
        ctx.acquireRow({ casts = 12, catches = 9 })
    end,
})

local snapshot = hub:GetSnapshot("fishing.session") -- { id, rows, version, updatedAt }
local token = hub:Subscribe("fishing.session", function(snap) end)
hub:Unsubscribe(token)
```

规则：

- `collect(ctx)` 只读，使用 `ctx.acquireRow(row)` 追加行。
- `poll` 是建议缓存秒数；`GetSnapshot(id, true)` 可强制刷新。
- `Invalidate(id)` 清缓存并通知订阅者；不传 `id` 清全部。

## Services

InventoryMate 注册了一个 `items` 服务：

```lua
local items = WarbandMateAPI:GetService("items")
local count = items and items:Count(12345) or 0
local row = items and items:Find(12345) or nil
local matches = items and items:Search("ore") or {}
```

## 规划中的 API

以下接口尚未实现，勿在插件中依赖：

```lua
WarbandMateAPI:RegisterSettingsPage(page)
WarbandMateAPI:RegisterDashboardCard(card)
```

## 命名约定

- 技术文件夹：`WarbandMate_<Domain>`
- 显示标题：`<Brand> · <中文说明>`
- 命令：`/wm <domain>` 为主，短别名 `/fm` 等为辅
- SavedVariables：`WarbandMate_<Domain>DB`
- 本地化前缀：`WM_<DOMAIN>_`
- 全局函数：`WarbandMate_<Domain>_*`

## 测试

- `scripts/check.sh` 检查 TOC/版本/依赖/本地化/命名。
- 无头 UI 测试使用 `tests/` 下的 WoW stub（规划中）。
- 新增 API 时必须同时更新本文与测试。
