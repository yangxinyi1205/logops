#!/usr/bin/env bash
# analyze.sh —— 日志分析（M2）：输出 report.md 与 summary.csv
# 指标：总请求数、独立 IP 数、TOP N 页面、状态码分布、5xx 明细、按小时请求趋势
set -euo pipefail
cd "$(dirname "$0")"

# 默认日志与产物路径，均可通过参数替换
LOG_FILE="data/logs/access.log"
TOP=10
OUT_DIR="out"

usage() {
  cat <<'EOFUSAGE'
用法: ./analyze.sh [选项]
  --log  PATH   访问日志文件路径（默认 data/logs/access.log）
  --top  N      TOP N 页面条数（默认 10）
  --out  DIR    报告输出目录（默认 out）
  --help        显示本帮助
EOFUSAGE
}

# 参数解析：缺参 / 未知参数打印用法并以 2 退出；--help 以 0 退出
while [[ $# -gt 0 ]]; do
  case "$1" in
    --log) [[ $# -ge 2 ]] || { echo "错误: --log 缺少路径" >&2; usage >&2; exit 2; }; LOG_FILE="$2"; shift 2;;
    --top) [[ $# -ge 2 ]] || { echo "错误: --top 缺少数字" >&2; usage >&2; exit 2; }; TOP="$2"; shift 2;;
    --out) [[ $# -ge 2 ]] || { echo "错误: --out 缺少目录" >&2; usage >&2; exit 2; }; OUT_DIR="$2"; shift 2;;
    --help|-h) usage; exit 0;;
    *) echo "错误: 未知参数 $1" >&2; usage >&2; exit 2;;
  esac
done

# 日志文件不存在属于明确失败，报错并以 1 退出，不静默成功
[[ -f "$LOG_FILE" ]] || { echo "错误: 日志文件 $LOG_FILE 不存在" >&2; exit 1; }
[[ "$TOP" =~ ^[0-9]+ ]] || { echo "错误: --top 必须为非负整数" >&2; exit 2; }
mkdir -p "$OUT_DIR"

# ---- 指标计算 ----
# 日志按 Nginx combined 简化格式取列：$1 客户端 IP，$4 时间戳，$7 请求路径，$9 状态码
TOTAL=$(wc -l < "$LOG_FILE")
UNIQUE_IP=$(awk '{print $1}' "$LOG_FILE" | sort -u | wc -l)
TOP_PAGES=$(awk '{print $7}' "$LOG_FILE" | sort | uniq -c | sort -rn | head -n "$TOP")
STATUS_DIST=$(awk '{print $9}' "$LOG_FILE" | sort | uniq -c | sort -k2 -n)
FIVEXX_DETAIL=$(awk '$9 ~ /^5/ {print $9}' "$LOG_FILE" | sort | uniq -c)
FIVEXX_TOTAL=$(awk '$9 ~ /^5/' "$LOG_FILE" | wc -l)
HOUR_TREND=$(awk '{ split($4,a,":"); cnt[a[2]]++ } END { for(h in cnt) print h, cnt[h] }' "$LOG_FILE" | sort)

# ---- 写 report.md ----
REPORT="$OUT_DIR/report.md"
{
  echo "# 访问日志分析报告"
  echo
  echo "- 日志文件: \`$LOG_FILE\`"
  echo "- 生成时间: $(date '+%Y-%m-%d %H:%M:%S')"
  echo
  echo "## 一、总览"
  echo
  echo "| 指标 | 数值 |"
  echo "|---|---|"
  echo "| 总请求数 | $TOTAL |"
  echo "| 独立 IP 数 | $UNIQUE_IP |"
  echo "| 5xx 错误总数 | $FIVEXX_TOTAL |"
  echo
  echo "## 二、TOP $TOP 页面"
  echo
  echo "| 次数 | 路径 |"
  echo "|---|---|"
  if [[ -n "$TOP_PAGES" ]]; then
    echo "$TOP_PAGES" | awk '{printf "| %s | %s |\n", $1, $2}'
  else
    echo "| - | 无 |"
  fi
  echo
  echo "## 三、状态码分布"
  echo
  echo "| 次数 | 状态码 |"
  echo "|---|---|"
  if [[ -n "$STATUS_DIST" ]]; then
    echo "$STATUS_DIST" | awk '{printf "| %s | %s |\n", $1, $2}'
  fi
  echo
  echo "## 四、5xx 错误明细"
  echo
  if [[ "$FIVEXX_TOTAL" -gt 0 ]]; then
    echo "| 次数 | 状态码 |"
    echo "|---|---|"
    echo "$FIVEXX_DETAIL" | awk '{printf "| %s | %s |\n", $1, $2}'
  else
    echo "无 5xx 错误。"
  fi
  echo
  echo "## 五、按小时请求趋势"
  echo
  echo "| 小时 | 请求数 |"
  echo "|---|---|"
  echo "$HOUR_TREND" | awk '{printf "| %s:00 | %s |\n", $1, $2}'
} > "$REPORT"

# ---- 写 summary.csv（Excel 可打开）----
CSV="$OUT_DIR/summary.csv"
{
  echo "section,metric,value"
  echo "overview,total_requests,$TOTAL"
  echo "overview,unique_ip,$UNIQUE_IP"
  echo "overview,fivexx_total,$FIVEXX_TOTAL"
  echo "$TOP_PAGES"    | awk 'NF{print "top_page,"$2","$1}'
  echo "$STATUS_DIST"  | awk 'NF{print "status,"$2","$1}'
  echo "$HOUR_TREND"   | awk 'NF{print "hour,"$1":00,"$2}'
} > "$CSV"

echo "[ $(date +%T) ] 分析完成: $REPORT, $CSV"
