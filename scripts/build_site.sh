#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

"$ROOT/scripts/package.sh"

HOST_TOC="addons/WarbandMate/WarbandMate.toc"
VERSION="$(awk -F': ' '/^## Version:/{print $2; exit}' "$HOST_TOC" | tr -d '\r' | tr -d '[:space:]')"
if [[ -z "$VERSION" ]]; then
    echo "cannot read version from $HOST_TOC" >&2
    exit 1
fi
INTERFACE="$(awk -F': ' '/^## Interface:/{print $2; exit}' "$HOST_TOC" | tr -d '\r' | tr -d '[:space:]')"

ZIP="$ROOT/dist/WarbandMate-$VERSION.zip"
SITE="$ROOT/site"
mkdir -p "$SITE/assets"

if [[ -f "$ROOT/assets/wm.png" ]]; then
    cp "$ROOT/assets/wm.png" "$SITE/assets/wm.png"
fi
if [[ -f "$ROOT/assets/wow-logo.png" ]]; then
    cp "$ROOT/assets/wow-logo.png" "$SITE/assets/wow-logo.png"
fi

rm -f "$SITE"/WarbandMate-*.zip "$SITE"/WarbandMate-latest.zip
cp "$ZIP" "$SITE/WarbandMate-$VERSION.zip"
cp "$ZIP" "$SITE/WarbandMate-latest.zip"

if command -v shasum >/dev/null 2>&1; then
    SHA="$(shasum -a 256 "$ZIP" | awk '{print $1}')"
else
    SHA="$(sha256sum "$ZIP" | awk '{print $1}')"
fi
BUILT="$(date '+%Y-%m-%d %H:%M:%S %Z' | sed 's/[[:space:]]*$//')"
ASSET_VER="$(date +%s)"

cat > "$SITE/manifest.json" <<JSON
{
  "name": "WarbandMate",
  "version": "$VERSION",
  "interface": $INTERFACE,
  "file": "WarbandMate-$VERSION.zip",
  "latest": "WarbandMate-latest.zip",
  "sha256": "$SHA",
  "builtAt": "$BUILT"
}
JSON

cat > "$SITE/README.txt" <<TXT
WarbandMate $VERSION
Interface: $INTERFACE
Built: $BUILT
SHA256: $SHA

Install (v2):
1. Close World of Warcraft.
2. Remove old WarbandMate and WarbandMate_* folders from Interface/AddOns.
3. Delete old WarbandMate*.lua SavedVariables if upgrading from 1.x (v2 has no migration path).
4. Extract the zip so WarbandMate/ and all WarbandMate_* folders are directly under Interface/AddOns.
5. Start the game, enable the addons, and use /wm.

Download: https://wm.titans.network/WarbandMate-$VERSION.zip
Latest:   https://wm.titans.network/WarbandMate-latest.zip
TXT

cat > "$SITE/index.html" <<HTML
<!doctype html>
<html lang="zh-CN">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width,initial-scale=1">
  <meta name="description" content="WarbandMate 战团助手套件下载：角色、专业、库存、金币、拾取、传送与界面增强。">
  <meta name="theme-color" content="#0b1015">
  <meta property="og:title" content="WarbandMate Downloads">
  <meta property="og:description" content="WarbandMate 战团助手套件下载">
  <meta property="og:image" content="assets/wm.png">
  <link rel="icon" href="assets/wm.png">
  <title>WarbandMate Downloads</title>
  <style>
    :root { color-scheme: dark; --accent:#e8c77a; --accent-2:#b8862f; --panel:#14161a; --line:#3a3325; --text:#f0ece2; --muted:#a99f8c; }
    * { box-sizing:border-box; }
    body { margin:0; font:15px/1.65 -apple-system,BlinkMacSystemFont,"Segoe UI",sans-serif; background:radial-gradient(1100px 650px at 18% -12%,rgba(212,175,55,.20) 0,transparent 58%),radial-gradient(900px 600px at 92% 8%,rgba(95,70,22,.12) 0,transparent 55%),#08090b; color:var(--text); }
    main { max-width:860px; margin:0 auto; padding:56px 22px 70px; }
    .badge { display:inline-block; padding:4px 10px; border:1px solid rgba(232,199,122,.45); border-radius:999px; color:var(--accent); background:rgba(232,199,122,.06); font-size:11px; letter-spacing:.08em; text-transform:uppercase; }
    .hero { display:flex; align-items:center; gap:24px; margin:14px 0 28px; }
    .wow-logo { width:min(248px,40vw); height:auto; mix-blend-mode:screen; filter:drop-shadow(0 10px 26px rgba(0,0,0,.35)); }
    .brand-divider { width:1px; height:78px; background:linear-gradient(180deg,transparent,var(--line),transparent); flex:0 0 auto; }
    .wm-wrap { display:grid; place-items:center; width:132px; height:132px; flex:0 0 auto; background:radial-gradient(circle,rgba(232,199,122,.18) 0,rgba(232,199,122,.06) 38%,transparent 70%); }
    .wm-icon { width:88px; height:88px; filter:drop-shadow(0 8px 18px rgba(0,0,0,.55)) drop-shadow(0 0 20px rgba(232,199,122,.30)); }
    .hero-copy { min-width:0; }
    h1 { font-size:38px; line-height:1.12; margin:10px 0 8px; }
    .h1-sub { font-size:22px; color:var(--accent); font-weight:500; letter-spacing:.14em; }
    .sub { color:var(--muted); margin:0 0 28px; }
    .card { background:linear-gradient(180deg,rgba(24,24,24,.94),rgba(13,14,16,.96)); border:1px solid var(--line); border-radius:16px; padding:24px; margin:18px 0; box-shadow:0 14px 40px rgba(0,0,0,.22); }
    .download { display:flex; flex-wrap:wrap; gap:12px; align-items:center; justify-content:space-between; }
    .btn { display:inline-block; padding:11px 18px; border-radius:10px; background:linear-gradient(180deg,#f6e3a8,#c99a42); color:#1b1305; font-weight:700; text-decoration:none; box-shadow:0 6px 18px rgba(184,134,47,.22); }
    .btn.secondary { background:#1a1916; color:var(--accent); border:1px solid rgba(232,199,122,.30); box-shadow:none; }
    code, pre { font-family:ui-monospace,SFMono-Regular,Menlo,monospace; }
    pre { background:#090a0c; border:1px solid var(--line); padding:14px; border-radius:10px; overflow:auto; font-size:13px; color:#ded6c4; }
    table { width:100%; border-collapse:collapse; }
    td, th { text-align:left; padding:8px 6px; border-bottom:1px solid var(--line); }
    th { color:var(--muted); font-weight:500; font-size:13px; }
    .muted { color:var(--muted); }
    footer { color:var(--muted); font-size:13px; margin-top:26px; line-height:1.7; }
    @media (max-width:700px) {
      .hero { flex-wrap:wrap; gap:16px; }
      .wow-logo { width:min(230px,64vw); }
      .wm-wrap { width:86px; height:86px; }
      .wm-icon { width:60px; height:60px; }
      .brand-divider { display:none; }
      h1 { font-size:30px; }
    }
    a { color:var(--accent); }
  </style>
</head>
<body>
<main>
  <div class="hero">
    <img class="wow-logo" src="assets/wow-logo.png?v=$ASSET_VER" alt="World of Warcraft: Midnight">
    <div class="brand-divider"></div>
    <span class="wm-wrap"><img class="wm-icon" src="assets/wm.png?v=$ASSET_VER" alt="WarbandMate"></span>
    <div class="hero-copy">
      <span class="badge">World of Warcraft: Midnight · $INTERFACE</span>
      <h1>WarbandMate<br><span class="h1-sub">战团助手</span></h1>
      <p class="sub">角色名册、专业助手、库存/金币、拾取、传送与界面增强。</p>
    </div>
  </div>

  <section class="card download">
    <div>
      <div style="font-size:13px;color:var(--muted)">当前版本</div>
      <div style="font-size:28px;font-weight:700;margin:2px 0 4px">$VERSION</div>
      <div class="muted">构建时间：$BUILT</div>
    </div>
    <div>
      <a class="btn" href="WarbandMate-$VERSION.zip">下载套件 ZIP</a>
      <a class="btn secondary" href="WarbandMate-latest.zip">latest</a>
    </div>
  </section>

  <section class="card">
    <h2 style="margin:0 0 12px;font-size:20px">安装</h2>
    <ol style="margin:0;padding-left:22px">
      <li>关闭《魔兽世界》。</li>
      <li>删除旧的 <code>WarbandMate</code> / <code>WarbandMate_*</code> 文件夹。</li>
      <li>如从 1.x 升级，请一并删除旧的 <code>WarbandMate*.lua</code> 存档变量（v2 不提供迁移）。</li>
      <li>解压 ZIP，使 <code>WarbandMate/</code> 和所有 <code>WarbandMate_*</code> 文件夹直接位于 <code>Interface/AddOns</code> 下。</li>
      <li>进入游戏启用插件，输入 <code>/wm</code>。</li>
    </ol>
    <pre>Interface/AddOns/
├── WarbandMate/
├── WarbandMate_Inventory/
├── WarbandMate_Leveling/
├── WarbandMate_Fishing/
├── WarbandMate_Cooking/
├── WarbandMate_Archaeology/
├── WarbandMate_Macros/
├── WarbandMate_Teleport/
└── WarbandMate_Waypoint/</pre>
  </section>

  <section class="card">
    <h2 style="margin:0 0 12px;font-size:20px">插件</h2>
    <table>
      <tr><th>插件</th><th>用途</th></tr>
      <tr><td>WarbandMate</td><td>宿主：角色、总览、物品等级、专业、拾取、商人、界面、统计面板、提示与设置</td></tr>
      <tr><td>WarbandMate_Inventory</td><td>背包/银行/货币、公会仓库、购物清单与价格参考</td></tr>
      <tr><td>WarbandMate_Leveling</td><td>升级进度 HUD、经验/小时与升级历史</td></tr>
      <tr><td>WarbandMate_Fishing</td><td>钓鱼会话、鱼饵提醒、统计与 HUD</td></tr>
      <tr><td>WarbandMate_Cooking</td><td>烹饪配方、材料与可制作数量</td></tr>
      <tr><td>WarbandMate_Archaeology</td><td>考古挖掘点与碎片进度</td></tr>
      <tr><td>WarbandMate_Macros</td><td>常用宏目录与编辑器</td></tr>
      <tr><td>WarbandMate_Teleport</td><td>传送物品/玩具/法术图鉴与收藏</td></tr>
      <tr><td>WarbandMate_Waypoint</td><td>路径点与地图标记</td></tr>
    </table>
  </section>

  <section class="card">
    <h2 style="margin:0 0 12px;font-size:20px">校验</h2>
    <p class="muted" style="margin:0 0 8px">SHA-256</p>
    <pre>$SHA</pre>
    <p class="muted" style="margin:12px 0 0">只从本页下载插件；不要从不明来源覆盖同名文件夹。</p>
  </section>

  <footer>
    WarbandMate · <span id="host"></span><br>
    World of Warcraft and Blizzard Entertainment are trademarks or registered trademarks of Blizzard Entertainment, Inc.
    This is an unofficial fan-made addon and is not affiliated with or endorsed by Blizzard Entertainment.
  </footer>
</main>
<script>document.getElementById('host').textContent = location.host;</script>

</body>
</html>
HTML

DEPLOY_DIR="${WM_DEPLOY_DIR:-}"
if [[ -z "$DEPLOY_DIR" && "$(uname -s)" == "Darwin" ]]; then
    DEPLOY_DIR="$HOME/Library/Application Support/WarbandMate/site"
fi

if [[ -n "$DEPLOY_DIR" ]]; then
    mkdir -p "$DEPLOY_DIR"
    rm -rf "$DEPLOY_DIR"
    mkdir -p "$DEPLOY_DIR"
    cp -R "$SITE/." "$DEPLOY_DIR/"
    echo "site built: $SITE/index.html"
    echo "deployed:   $DEPLOY_DIR"
else
    echo "site built: $SITE/index.html"
    echo "set WM_DEPLOY_DIR (or run on macOS) to mirror the deployment directory"
fi
echo "version: $VERSION"
echo "sha256: $SHA"
