# wm.titans.network 部署说明

静态下载站：<https://wm.titans.network>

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

- 隧道配置：`~/.cloudflared/wm.yml`
- 隧道 ID：`4d2ba728-7af6-420d-88ee-7c744f1947aa`
- 本地站点目录：`~/Library/Application Support/WarbandMate/site`
- 本地端口：`127.0.0.1:8787`
- 源站目录：`/Users/jason/Desktop/wow/site`（构建产物会同步到 Application Support）
- 品牌资源：`assets/wm.png`、`assets/wow-logo.png`（构建时复制到 `site/assets/`）

## 更新下载站

```bash
cd /Users/jason/Desktop/wow
./scripts/build_site.sh
```

或：

```bash
./scripts/deploy-site.sh
```

`build_site.sh` 会：

1. 重新打包套件 zip
2. 生成 `index.html`、`manifest.json`、`README.txt`
3. 复制到 `~/Library/Application Support/WarbandMate/site`
4. 计算 SHA-256

静态服务器直接读取该目录，无需重启即可看到新文件。

## 守护进程

使用两个 LaunchAgent：

```text
network.titans.wm-site     Python 静态服务器 8787
network.titans.wm-tunnel   cloudflared tunnel
```

查看状态：

```bash
launchctl print gui/$(id -u)/network.titans.wm-site
launchctl print gui/$(id -u)/network.titans.wm-tunnel
```

重启：

```bash
launchctl kickstart -k gui/$(id -u)/network.titans.wm-site
launchctl kickstart -k gui/$(id -u)/network.titans.wm-tunnel
```

停止/卸载：

```bash
launchctl bootout gui/$(id -u)/network.titans.wm-site
launchctl bootout gui/$(id -u)/network.titans.wm-tunnel
```

## 日志

```text
~/Library/Logs/wm-site/site.log
~/Library/Logs/wm-site/site.err.log
~/Library/Logs/wm-site/tunnel.log
~/Library/Logs/wm-site/tunnel.err.log
```

## 校验

```bash
curl -I https://wm.titans.network/
curl https://wm.titans.network/manifest.json
curl -I https://wm.titans.network/WarbandMate-1.5.4.zip
```

## 注意

- 站点是公开下载页，没有登录/鉴权。
- 只放构建产物，不放入源码、配置、密钥或存档。
- 页面使用 WoW 标志仅用于标识游戏版本，并带有非官方粉丝插件声明。
- 隧道配置和 credentials 位于 `~/.cloudflared/`，不要提交到仓库。
