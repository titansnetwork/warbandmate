# 无头测试

没有 WoW 客户端时，用 WoW stub + fengari 执行 Lua 冒烟测试。

## 运行

```bash
./run.sh
```

或：

```bash
npm install
npm test
```

## 覆盖

- `full_harness.lua`：宿主加载、标签页、插件注册 API、功能模块、DataHub。
- `fishing_harness.lua`：FishingMate 标签页、`/wm fish`、共享 ErrorLog。
- `inventory_harness.lua`：背包/材料袋扫描、物品服务、库存流与标签页。
- `cooking_harness.lua`：配方扫描、可制作数量、烹饪流与标签页。
- `archaeology_harness.lua`：挖掘点、种族碎片、考古流与标签页。
- `tooltip_harness.lua`：Tooltip 库存行、物品 ID 开关、模块注册。
- `gold_harness.lua`：金币基线、变化记录、金币流与标签页。
- `vendor_harness.lua`：修理、出售垃圾、商人标签页。
- `teleport_harness.lua`：传送法术/物品扫描、点击使用、传送标签页。
- `loot_harness.lua`：拾取提示、掉落记录、拾取标签页。

## 限制

- Stub 只覆盖测试用到的 API，不代表真实客户端行为。
- 游戏内仍需验证：物品链接、货币、宝库、名望、钓鱼 CVar、按键绑定、战斗锁定。
