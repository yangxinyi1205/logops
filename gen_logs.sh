#!/usr/bin/env bash
# gen_logs.sh —— 生成足量模拟访问日志（演示/验收用）
# 用法: ./gen_logs.sh [行数]，默认 2000 行
set -euo pipefail
cd "$(dirname "$0")"
OUT="data/logs/access.log"
COUNT="${1:-2000}"

# 行数必须为非负整数
[[ "$COUNT" =~ ^[0-9]+ ]] || { echo "错误: 行数必须为非负整数" >&2; exit 2; }

paths=(/home /about /contact /products /news /login /search /cart)
: > "$OUT"
for _ in $(seq 1 "$COUNT"); do
  oct=$((RANDOM % 30 + 1))
  p="${paths[$((RANDOM % ${#paths[@]}))]}"
  r=$((RANDOM % 100))
  if [[ $r -lt 70 ]]; then code=200
  elif [[ $r -lt 82 ]]; then code=301
  elif [[ $r -lt 93 ]]; then code=404
  elif [[ $r -lt 97 ]]; then code=500
  else code=502; fi
  hour=$((RANDOM % 11 + 8))
  min=$((RANDOM % 60)); sec=$((RANDOM % 60))
  bytes=$((RANDOM % 5000 + 200))
  printf '192.168.1.%d - - [23/Nov/2026:%02d:%02d:%02d +0000] "GET %s HTTP/1.1" %d %d\n' \
    "$oct" "$hour" "$min" "$sec" "$p" "$code" "$bytes" >> "$OUT"
done
echo "已生成 $COUNT 行日志 -> $OUT"
