#!/usr/bin/env bash
# check.sh —— 巡检（M5）：磁盘/内存/容器，异常告警并 exit 1
# 阈值取自 .env（DISK_THRESHOLD、MEM_THRESHOLD），缺省磁盘 80%、内存 90%
set -euo pipefail
cd "$(dirname "$0")"

ALERT_LOG="out/alert.log"
DISK_THRESHOLD=80
MEM_THRESHOLD=90

# 读取 .env 中的阈值（若存在）
if [[ -f .env ]]; then
  set -a
  # shellcheck disable=SC1091
  source .env
  set +a
  DISK_THRESHOLD=${DISK_THRESHOLD:-80}
  MEM_THRESHOLD=${MEM_THRESHOLD:-90}
fi

usage() {
  cat <<'EOFUSAGE'
用法: ./check.sh [--help]
  巡检磁盘、内存与 web 容器状态；异常写入 out/alert.log 并以非 0 退出。
  --help  显示本帮助
EOFUSAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --help|-h) usage; exit 0;;
    *) echo "错误: 未知参数 $1" >&2; usage >&2; exit 2;;
  esac
done

mkdir -p out
log(){ printf '[%s] %s\n' "$(date '+%F %T')" "$*"; }
alert(){ echo "[$(date '+%F %T')] 告警: $*" | tee -a "$ALERT_LOG"; }

rc=0

# 磁盘使用率（根分区，取第二行第五列，去掉百分号）
disk=$(df -P / | awk 'NR==2{gsub(/%/,"",$5); print $5}')
if [[ "$disk" -gt "$DISK_THRESHOLD" ]]; then
  alert "磁盘使用率 ${disk}% 超过阈值 ${DISK_THRESHOLD}%"
  rc=1
else
  log "磁盘使用率 ${disk}%（阈值 ${DISK_THRESHOLD}%）"
fi

# 内存使用率（匹配 Mem: 行，按 used/total 计算百分比）
mem=$(free | awk '/Mem:/{printf "%d", $3/$2*100}')
if [[ "$mem" -gt "$MEM_THRESHOLD" ]]; then
  alert "内存使用率 ${mem}% 超过阈值 ${MEM_THRESHOLD}%"
  rc=1
else
  log "内存使用率 ${mem}%（阈值 ${MEM_THRESHOLD}%）"
fi

# web 容器是否处于 running 状态
running=$(docker compose ps --services --status running 2>/dev/null || true)
if echo "$running" | grep -qx web; then
  log "web 容器运行中"
else
  alert "web 容器未运行"
  rc=1
fi

if [[ "$rc" -eq 0 ]]; then
  log "巡检通过"
else
  log "巡检发现异常，详见 $ALERT_LOG"
fi
exit "$rc"
