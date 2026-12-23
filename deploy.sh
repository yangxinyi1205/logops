#!/usr/bin/env bash
# deploy.sh —— 一键部署（M5）：build → up → 等待 healthy → 分析 → 打印地址
# 任一环节失败触发回滚（docker compose down），不静默成功
set -euo pipefail
cd "$(dirname "$0")"

usage() {
  cat <<'EOFUSAGE'
用法: ./deploy.sh [--help]
  一键构建并启动服务，等待健康检查通过后生成分析报告。
  --help  显示本帮助
EOFUSAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --help|-h) usage; exit 0;;
    *) echo "错误: 未知参数 $1" >&2; usage >&2; exit 2;;
  esac
done

log(){ printf '[%s] %s\n' "$(date '+%T')" "$*"; }
need(){ command -v "$1" >/dev/null 2>&1 || { log "缺少依赖: $1"; exit 1; }; }
need docker
docker compose version >/dev/null 2>&1 || { log "缺少 docker compose 插件"; exit 1; }

# 失败回滚：任一环节出错则清理已启动的容器
rollback(){ log "部署失败，回滚已启动容器"; docker compose down >/dev/null 2>&1 || true; }
trap rollback ERR

log "1/5 构建镜像"
docker compose build

log "2/5 启动服务"
docker compose up -d

log "3/5 等待 web 健康检查"
status="starting"
for _ in $(seq 1 12); do
  status=$(docker inspect --format '{{.State.Health.Status}}' logops_web 2>/dev/null || echo "starting")
  [[ "$status" == "healthy" ]] && break
  sleep 5
done
if [[ "$status" != "healthy" ]]; then
  log "web 未达到 healthy（当前: $status）"
  docker compose logs web --tail 30 || true
  exit 1
fi

log "4/5 生成分析报告"
./analyze.sh

# 端口取自 .env，缺省 8080
PORT="${WEB_PORT:-8080}"
if [[ -f .env ]]; then
  PORT=$(awk -F= '/^WEB_PORT=/{print $2}' .env)
fi
PORT="${PORT:-8080}"

log "5/5 部署完成"
log "访问地址: http://127.0.0.1:${PORT}/report/report.md"

# 部署成功，解除回滚
trap - ERR
