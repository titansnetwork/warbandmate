# WarbandMate v2 图标与贴图风格标准

本文件是图标/贴图的**风格清单**和审计记录，配合以下载体一起生效：

- `addons/WarbandMate/UI/Style.lua`：`UI.Style.icons` 统一注册表 + `UI.Style.iconPolicy` 机器可读规则；
- `addons/WarbandMate/UI/Style.lua`：`UI:GetStyleIcon(name)` / `UI:GetStyleTexture(name)` 统一查询入口；
- `scripts/check_v2.py`：静态检查（官方 Atlas 优先策略、自绘 TGA 白名单/注册、禁止在 `UI/Style.lua` 外硬编码自绘媒体路径、禁止打包客户端提取素材）；
- `tests/v2/run.lua`：`icon registry exposes official atlas fallback and custom texture policy` 回归测试。

## 核心原则：官方 Atlas 优先 + 少量自绘 TGA

1. **官方素材优先**
   - 游戏已有概念图标（物品、法术、职业、种族、专精、专业、副本/Boss、地图入口、阵营、货币、任务/追踪标记等）优先通过官方 Atlas 名称或客户端自带贴图路径引用；
   - Atlas 名称必须经 `C_Texture.GetAtlasInfo` / `UI.Data.IsAtlasAvailable` 校验后才渲染；Atlas 不存在时回退到注册表声明的 `fallback` 或隐藏，绝不显示问号/绿块；
   - 实体图标继续走 `UI.Data`（`ClassInfo` / `RaceIcon` / `FactionIcon` / `SpecIcon` / `ExpansionIcon` / `ExpansionArt` 等），共享默认图标走 `UI.Style.icons.official`；
   - 通过 `UI:GetStyleIcon("official.<key>")` 读取注册项，返回经过校验/回退后的新表，调用方不得修改注册表。
2. **自绘 TGA 只做官方缺失的部分**
   - 仅允许：应用品牌图标、控件小箭头/排序/设置标记、收藏状态角标、地图/路径点/路线覆盖层特效、界面 9-slice 蒙版/渐变/裁切遮罩；
   - 目前自绘资产共 **43** 个，全部位于 `addons/WarbandMate/media/` 且全部在 `UI/Style.lua` 注册；不添加到其他 addon 目录；
   - **禁止**把从客户端提取的 Blizzard TGA/BLP 打入 `addons/`；官方素材只在运行时按 Atlas 名/客户端路径引用（`iconPolicy.bundleExtractedBlizzardAssets = false`）；
   - 不引入整包第三方图标库；需要参考样式时使用
     [Gethe/wow-ui-textures](https://github.com/Gethe/wow-ui-textures)、
     [Ketho/BlizzardInterfaceResources](https://github.com/ketho/blizzardinterfaceresources/)、
     [wago.tools](https://wago.tools)、AtlasViewer/Texturizer 等只读资料源。

## 统一查询接口

```lua
local path = self:GetStyleTexture("brand.app")
local spec = self:GetStyleIcon("official.factionAlliance") -- { kind="atlas"|"texture", path=... }
```

- 名称使用 `<category>.<key>` 点分路径；`GetStyleTexture` 只返回 `kind = "texture"` 的路径字符串；
- `GetStyleIcon` 对 `kind = "atlas"` 校验 atlas 可用性；不可用时递归解析 `fallback`；返回新表，修改返回值不会污染 `UI.Style.icons`；
- 业务模块与 companion 只通过 `WarbandMateAPI:GetUI()` / `ns.UI` 的这两个方法取图，不直接写 `Interface\AddOns\WarbandMate\media\...`。

## 注册表分类（`UI.Style.icons`）

| 分类 | 数量 | 内容 | 规则 |
|---|---:|---|---|
| `brand` | 3 | `app` (`icon.tga`)、`minimap` (`icon_minimap.tga`)、`portrait` (`icon_portrait.tga`) | 只用于应用标识；保持平涂暖金/炭黑徽章风格，不自带阴影/渐变 |
| `glyph` | 7 | `arrowLeft/Right`、`dropdown`、`sortUp/Down`、`markerPanel/Reload` | 中性白色/alpha 遮罩，运行时用 `UI:SetTextureColor` 按语义色 token 着色 |
| `status` | 6 | `collectionKnown`、`collectionKnownOther`、`collectionPartial`、`collectionUnusable`、`collectionUnknown`、`collectionUntransmoggable` | 收藏状态角标，白色 alpha 形状由状态色/`CollectionStatus` 决定 |
| `marker` | 7 | `waypointBeam/Core/Flare/Glow/Marker/Plate`、`routeNavArrow` | 地图/路径点专用；箭头发光类为透明边加色层，`routeNavArrow` 为白填充+深色描边、默认朝右 |
| `official` | 24 | 共享官方默认/回退：`white`、`optionsButton`、`refreshButton`、`defaultItemIcon`、`defaultBossPortrait`、`mapDungeon/Raid/Pin/Bountiful/Note`、`currencyGold/Silver/Copper`、`minimapBackground/Border/Highlight`、`factionAlliance/Horde`（Atlas+回退）、`questCompleted/Active/Tracked`、`corpseMarker`、`worldQuest`、`vignetteKill` | 优先 Atlas name（`kind="atlas"`）并声明 `fallback`；其余引用客户端自带路径，不复制文件 |

`Style.surfaceAssets` 与 `Style.artwork` 继续作为表面 9-slice 与渐隐/蒙版路径的唯一来源；它们同样属于自绘 TGA 白名单，统一由 `UI/Style.lua` 持有。

## 自绘 TGA 风格清单

- **命名**：品牌 `icon_*.tga`；控件/表面/遮罩 `ui_*.tga`；收藏角标 `collection_*.tga`；路径点/路线 `waypoint_*.tga` / `route_*.tga`；排序 `sort_*.tga`。
- **格式**：32-bit 未压缩 TGA，带 alpha；发光/蒙版纹理四边 alpha 必须衰减到 0，避免矩形硬边；9-slice 圆角蒙版保持中心可平铺/拉伸。
- **颜色**：默认白色/中性 alpha 形状，优先由 `Style.colors` 语义 token 通过顶点色着色；地图上直接显示的箭头/路线使用高对比颜色 + 深色描边（如 `route_nav_arrow.tga`: 白色填充 + `#0A0E18` 描边）。
- **尺寸档位**：小控件 glyph 16/32；品牌 64/128；收藏角标 32/64；路径点特效 64/128/256；导航箭头 64×64；新增尺寸先复用现有档位。
- **描边/圆角**：地图标记统一“实心/白填充 + 深色外描边”；控件 glyph 统一白色 alpha 清晰边缘，不使用投影/外发光。
- **预览**：矢量或需要肉眼检查的自绘资产可额外放一个 SVG 预览到仓库根 `assets/`（不进 `addons/`、不部署、不打包）；当前已有 `assets/route_nav_arrow.svg`（与 TGA 同几何 `59,32 7,7 21,32 7,57`、`stroke-width=6.4`、`viewBox 0 0 64 64`）。普通 9-slice/蒙版不额外复制预览文件。
- **新增流程**：只新增确有必要的 TGA → 放入 `addons/WarbandMate/media/` → 在 `UI/Style.lua` 注册（`icons` 或 `surfaceAssets`/`artwork`）→ 更新本文件审计表 → 必要时加预览 → 跑 `check_v2.py` 和测试。

## 本次全仓库审计结果（2026-12-23）

- 自绘媒体文件：**43** 个 `.tga`（全部在 `addons/WarbandMate/media/`，全部出现在 `UI/Style.lua`）；没有 companion 自带媒体目录；没有 `.blp`/TGA 被打包到其他位置。
- 清理：删除从未被引用的旧资产 `addons/WarbandMate/media/ui_corner_fade.tga`（已被 `ui_watermark_*`/`ui_art_*` 蒙版体系取代）。
- 硬编码自绘路径：`UI/Style.lua` 之外 **0** 处；原先位于 `UI/Components.lua`、`UI/CollectionStatus.lua`、`UI/Window.lua`、`UI/DataTable.lua`、`Settings/Renderer.lua`、`Modules/Summary.lua`、`Modules/SuiteSetup.lua`、`WarbandMate_Dungeon/{Views,BossAvatar,Navigation,Delves}.lua`、`WarbandMate_Waypoint/Views.lua`、`WarbandMate_Dungeon/Views.lua` 的路径均已迁移到注册表或 `Style.artwork/surfaceAssets`。
- 官方资源：共享默认/回退与 Atlas+Faction 回退集中到 `Style.icons.official`；实体数据图标仍由 `UI.Data` 与各目录数据解析，保留官方图标+客户端路径，不打包客户端素材。
- 自动化：`scripts/check_v2.py` 的 `check_icon_style()` 强制 `iconPolicy` 标志、每个 TGA 必须在 `UI/Style.lua` 注册、二进制素材只能位于主机媒体目录、Lua 字符串不得在 `UI/Style.lua` 外出现 `Interface\AddOns\WarbandMate\media\` 路径；`tests/v2/run.lua` 校验注册表查询/隔离/Atlas 回退/策略字段。

### 自绘资产清单

- `brand`: `icon.tga`, `icon_minimap.tga`, `icon_portrait.tga`
- `glyph`: `ui_arrow_left.tga`, `ui_arrow_right.tga`, `ui_dropdown_arrow.tga`, `sort_up.tga`, `sort_down.tga`, `ui_marker_panel.tga`, `ui_marker_reload.tga`
- `status`: `collection_known.tga`, `collection_known_other.tga`, `collection_partial.tga`, `collection_unusable.tga`, `collection_unknown.tga`, `collection_untransmoggable.tga`
- `marker`: `waypoint_beam.tga`, `waypoint_core.tga`, `waypoint_flare.tga`, `waypoint_glow.tga`, `waypoint_marker.tga`, `waypoint_plate.tga`, `route_nav_arrow.tga`
- `surface`: `ui_round_2.tga`, `ui_round_3.tga`, `ui_round_4.tga`, `ui_round_3_border.tga`, `ui_round_4_border.tga`, `ui_round_top_3.tga`, `ui_round_top_3_border.tga`
- `artwork`: `ui_art_fade.tga`, `ui_art_scrim.tga`, `ui_catalog_fade.tga`, `ui_catalog_scrim.tga`, `ui_fade_diag_bl_tr.tga`, `ui_fade_diag_bl_tr_card.tga`, `ui_fade_edges.tga`, `ui_fade_left.tga`, `ui_fade_right.tga`, `ui_scrim_diag_bl_tr.tga`, `ui_scrim_diag_bl_tr_card.tga`, `ui_watermark_fade.tga`, `ui_watermark_scrim.tga`
