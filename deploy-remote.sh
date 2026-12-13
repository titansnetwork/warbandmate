#!/usr/bin/env bash
# 把 FishingMate 最新代码部署到局域网 Windows 的 WoW AddOns 目录
#
# 一次性准备（Windows 管理员 PowerShell）：
#   Add-WindowsCapability -Online -Name OpenSSH.Server~~~~0.0.1.0
#   Set-Service sshd -StartupType Automatic
#   Start-Service sshd
#   ipconfig                      # 记下 IPv4
#
# 如果 WoW 装在 Program Files 下，给当前 Windows 用户 AddOns 写权限：
#   icacls "C:\Program Files (x86)\World of Warcraft\_retail_\Interface\AddOns" /grant "$env:USERNAME:(OI)(CI)M"
#
# 用法：
#   WOW_HOST=用户名@192.168.3.50 ./deploy-remote.sh
#   WOW_HOST=用户名@192.168.3.50 WOW_ADDONS='D:/Games/World of Warcraft/_retail_/Interface/AddOns' ./deploy-remote.sh
#
# 说明：Mac 上打包 -> 上传 zip 到 Windows 用户目录 -> 远程删除旧版并解压。
set -euo pipefail

HOST="${WOW_HOST:-}"
ADDONS="${WOW_ADDONS:-C:/Program Files (x86)/World of Warcraft/_retail_/Interface/AddOns}"
PORT="${WOW_PORT:-22}"
ROOT="$(cd "$(dirname "$0")" && pwd)"
SRC="$ROOT/WarbandMate_Fishing"
ZIP="$ROOT/WarbandMate_Fishing-latest.zip"
SSH_OPTS=(-o StrictHostKeyChecking=accept-new)

if [[ -z "$HOST" ]]; then
  echo "用法: WOW_HOST=用户名@WindowsIP $0" >&2
  echo "例如: WOW_HOST=jason@192.168.3.50 $0" >&2
  exit 1
fi
[[ -f "$SRC/WarbandMate_Fishing.toc" ]] || { echo "找不到 $SRC/WarbandMate_Fishing.toc" >&2; exit 1; }

echo "==> 打包 $SRC"
rm -f "$ZIP"
(cd "$ROOT" && zip -qr "$ZIP" WarbandMate_Fishing -x '*.DS_Store' '*/.DS_Store')

echo "==> 上传到 $HOST"
scp -P "$PORT" "${SSH_OPTS[@]}" -q "$ZIP" "$HOST:WarbandMate_Fishing-deploy.zip"

# 生成 PowerShell 脚本并用 -EncodedCommand 执行，避开路径空格和多层引号转义
ps_quote() { printf '%s' "$1" | sed "s/'/''/g"; }
PS=$(cat <<PS
\$ErrorActionPreference = 'Stop'
\$dest = '$(ps_quote "$ADDONS")'
\$zip = Join-Path \$env:USERPROFILE 'WarbandMate_Fishing-deploy.zip'
\$target = Join-Path \$dest 'WarbandMate_Fishing'
if (-not (Test-Path -LiteralPath \$dest)) { throw "目标目录不存在: \$dest" }
if (Test-Path -LiteralPath \$target) { Remove-Item -Recurse -Force -LiteralPath \$target }
Expand-Archive -Force -LiteralPath \$zip -DestinationPath \$dest
Remove-Item -Force -LiteralPath \$zip
Write-Host "已部署: \$target"
PS
)
ENCODED="$(printf '%s' "$PS" | iconv -f UTF-8 -t UTF-16LE | base64 | tr -d '\n')"

echo "==> 远程解压到 $ADDONS"
if ! ssh -p "$PORT" "${SSH_OPTS[@]}" "$HOST" "powershell -NoProfile -ExecutionPolicy Bypass -EncodedCommand $ENCODED"; then
  echo "" >&2
  echo "部署失败。常见原因：" >&2
  echo "  1) 没有写权限（WoW 在 Program Files 下）。在 Windows 管理员 PowerShell 执行：" >&2
  echo '     icacls "C:\Program Files (x86)\World of Warcraft\_retail_\Interface\AddOns" /grant "${env:USERNAME}:(OI)(CI)M"' >&2
  echo "  2) 路径不对。用 WOW_ADDONS='D:/.../Interface/AddOns' 指定实际路径" >&2
  exit 1
fi

echo "==> 完成。游戏内 /reload 或重进游戏生效；/fm 可查看版本号。"
