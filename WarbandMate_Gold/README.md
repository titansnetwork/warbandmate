# GoldMate 金币助手

WarbandMate 的可选金币账本插件。

- 依赖：`WarbandMate`
- 战团总金币与当前角色金币
- 记录角色金币变化（最近 500 条）
- 提供 `gold.ledger` DataHub 流与 `gold` 服务
- 命令：`/wm gold`

## 限制

- 只统计登录过的角色；其他角色显示上次记录。
- 金币变化按 `PLAYER_MONEY` 事件记录，不追踪拍卖/邮件等具体来源。
