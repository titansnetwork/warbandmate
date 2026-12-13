# CookingMate 烹饪助手

WarbandMate 的可选烹饪插件。

- 依赖：`WarbandMate`
- 扫描当前烹饪专业配方（需要在游戏中打开烹饪专业）
- 显示已学/未学、难度、可制作数量、材料需求
- 通过 `items` 服务显示背包/银行中的材料数量
- 提供 `cooking.recipes` DataHub 流与 `cooking` 服务
- 命令：`/wm cook`

## 限制

- 配方数据来自当前角色的烹饪专业；未打开专业时无法扫描。
- 不自动制作、不自动购买材料、不自动使用专注。
