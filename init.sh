#!/usr/bin/env bash
# init.sh - 环境初始化脚本（M1）
set -euo pipefail
cd "$(dirname "$0")"
 
log() { printf '[%s] %s\n' "$(date +%T)" "$*"; }
need() { command -v "$1" >/dev/null || { log "缺少依赖: $1"; exit 1; }; }
 
usage() {
  cat <<'EOFUSAGE'
用法: ./init.sh [--help]
  检查依赖、创建目录、生成 .env（幂等，重复执行不覆盖已有配置）。
  --help  显示本帮助
EOFUSAGE
}
 
while [[ $# -gt 0 ]]; do
  case "$1" in
    --help|-h) usage; exit 0;;
    *) echo "错误: 未知参数 $1" >&2; usage >&2; exit 2;;
  esac
done
 
for c in bash docker awk sed grep wc sort uniq head cut; do
  need "$c"
done
docker compose version >/dev/null || { log '缺少 docker compose'; exit 1; }
 
mkdir -p data/logs out conf
log "目录 data/logs, out, conf 已创建"
 
if [[ -f .env ]]; then
  log '.env 已存在，跳过'
else
  cp .env.example .env
  RANDOM_PASS=$(head -c 200 /dev/urandom | tr -dc 'a-zA-Z0-9' | cut -c1-12)
  sed -i "s/CHANGE_ME/${RANDOM_PASS}/" .env
  log '.env 已生成，随机密码已写入'
fi
log '初始化完成'
