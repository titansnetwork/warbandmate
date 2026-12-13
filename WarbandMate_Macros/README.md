# MacroMate |cff00ff98宏助手|r

WarbandMate 套件的宏模块，依赖 `WarbandMate` 宿主。

## 功能

- 常用宏库：按职业 / 专精 / 种族 / 场景筛选
- 复制宏、创建宏、同名覆盖确认
- 放大编辑器：大编辑框、字符计数、高亮预览、常用片段
- 宏只写入游戏宏界面，不会自动执行

## 命令

```text
/wm macros     打开宏库
/mm            打开宏库（别名）
```

## 存档

`WarbandMate_MacrosDB`：保存编辑器窗口位置。

## 文件

```text
WarbandMate_Macros/
├── WarbandMate_Macros.toc
├── Localization.lua
├── Core.lua
├── Macros.lua       # 宏库数据与创建逻辑
├── Editor.lua       # 放大编辑器与高亮预览
├── UI.lua           # 宏库标签页
├── Host.lua         # 插件注册、命令
└── README.md
```

## 说明

- 编辑器高亮是只读预览，不是直接给 EditBox 逐 token 着色。
- 宏内容受 255 字符限制；超限会提示并拒绝创建。
- 战斗中不能创建或覆盖宏。
