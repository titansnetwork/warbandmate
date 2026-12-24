# wm.titans.network 部署说明（WarbandMate v2）

静态下载站：<https://wbm.titans.network>

## 结构

```text
Cloudflare DNS (wm.titans.network)
        │
Cloudflare Tunnel "wm"
        │  http://127.0.0.1:8787
        ▼
Python http.server
        │
~/Library/Application Support/WarbandMate/site
```

- 隧道配置：`~/.cloudflared/wbm.yml`（不要提交到仓库）
- 隧道 ID：`4d2ba728-7af6-420d-88ee-7c744f1947aa`
- 本地站点目录：`~/Library/Application Support/WarbandMate/site`
- 本地端口：`127.0.0.1:8787`
- 构建目录：仓库下 `site/`（gitignored）
- 品牌资源：`assets/wbm.png`、`assets/wow-logo.png`

## 构建与更新

```bash
# 构建 v2 发布包并生成 site/
bash scripts/build_site.sh

# macOS 上同时同步到本机 Application Support 目录并刷新 launchd 服务
bash scripts/deploy-site.sh
```

也可以显式指定部署目录：

```bash
WM_DEPLOY_DIR="/path/to/site" bash scripts/build_site.sh
```

`build_site.sh` 会：

1. 调用 `scripts/package.sh`（v2 实际调用 `package_v2.sh`）生成 `dist/WarbandMate-<version>.zip`；
2. 复制品牌资源并生成 `index.html`、`manifest.json`、`README.txt`；
3. 复制 zip 为 `WarbandMate-<version>.zip` 与 `WarbandMate-latest.zip`；
4. 计算 SHA-256 并写入页面/manifest/README；
5. 在 macOS 或设置 `WM_DEPLOY_DIR` 时同步到部署目录。

`scripts/deploy-site.sh` 额外执行 `launchctl kickstart -k gui/$(id -u)/network.titans.wm-site` 并
访问公开域名校验。

## 守护进程

两个 LaunchAgent：

```text
network.titans.wm-site     Python 静态服务器 8787
network.titans.wm-tunnel   cloudflared tunnel
```

查看/重启：

```bash
launchctl print gui/$(id -u)/network.titans.wm-site
launchctl print gui/$(id -u)/network.titans.wm-tunnel
launchctl kickstart -k gui/$(id -u)/network.titans.wm-site
launchctl kickstart -k gui/$(id -u)/network.titans.wm-tunnel
```

## 校验

```bash
curl -I https://wbm.titans.network/
curl https://wbm.titans.network/manifest.json
curl -I https://wbm.titans.network/WarbandMate-2.0.0.zip
```

## 注意

- 站点是公开下载页，没有登录/鉴权。
- 只放构建产物，不放入源码、配置、密钥或存档。
- 隧道配置和 credentials 位于 `~/.cloudflared/`，不要提交到仓库。
