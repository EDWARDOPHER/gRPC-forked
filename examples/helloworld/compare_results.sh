#!/bin/bash
# 对比 ghz 测试结果的脚本

set -e

OUTPUT_DIR="benchmark_results"
PROTO_OUTPUT="$OUTPUT_DIR/proto_result.json"
JSON_OUTPUT="$OUTPUT_DIR/json_result.json"

if [ ! -f "$PROTO_OUTPUT" ] || [ ! -f "$JSON_OUTPUT" ]; then
    echo "错误: 找不到测试结果文件"
    echo "请先运行: ./benchmark_proto_vs_json.sh"
    exit 1
fi

if ! command -v jq &> /dev/null; then
    echo "错误: jq 未安装"
    echo "请安装 jq: brew install jq  (macOS) 或 apt-get install jq  (Ubuntu)"
    exit 1
fi

echo "=========================================="
echo "gRPC 性能对比: Protobuf vs JSON"
echo "=========================================="
echo ""

# 提取关键指标
proto_total=$(jq -r '.summary.total' "$PROTO_OUTPUT")
proto_success=$(jq -r '.summary.successCount' "$PROTO_OUTPUT")
proto_failure=$(jq -r '.summary.failureCount' "$PROTO_OUTPUT")
proto_avg=$(jq -r '.summary.average' "$PROTO_OUTPUT")
proto_min=$(jq -r '.summary.fastest' "$PROTO_OUTPUT")
proto_max=$(jq -r '.summary.slowest' "$PROTO_OUTPUT")
proto_rps=$(jq -r '.summary.rps' "$PROTO_OUTPUT")

json_total=$(jq -r '.summary.total' "$JSON_OUTPUT")
json_success=$(jq -r '.summary.successCount' "$JSON_OUTPUT")
json_failure=$(jq -r '.summary.failureCount' "$JSON_OUTPUT")
json_avg=$(jq -r '.summary.average' "$JSON_OUTPUT")
json_min=$(jq -r '.summary.fastest' "$JSON_OUTPUT")
json_max=$(jq -r '.summary.slowest' "$JSON_OUTPUT")
json_rps=$(jq -r '.summary.rps' "$JSON_OUTPUT")

# 计算差异百分比
avg_diff=$(echo "scale=2; (($json_avg - $proto_avg) / $proto_avg) * 100" | bc)
rps_diff=$(echo "scale=2; (($json_rps - $proto_rps) / $proto_rps) * 100" | bc)

echo "┌─────────────────────┬──────────────┬──────────────┬──────────────┐"
echo "│ 指标                │ Protobuf     │ JSON         │ 差异         │"
echo "├─────────────────────┼──────────────┼──────────────┼──────────────┤"
printf "│ 总请求数            │ %-12s │ %-12s │ %-12s │\n" "$proto_total" "$json_total" "-"
printf "│ 成功请求            │ %-12s │ %-12s │ %-12s │\n" "$proto_success" "$json_success" "-"
printf "│ 失败请求            │ %-12s │ %-12s │ %-12s │\n" "$proto_failure" "$json_failure" "-"
printf "│ 平均延迟 (ms)       │ %-12s │ %-12s │ %+11s%% │\n" "$proto_avg" "$json_avg" "$avg_diff"
printf "│ 最小延迟 (ms)       │ %-12s │ %-12s │ %-12s │\n" "$proto_min" "$json_min" "-"
printf "│ 最大延迟 (ms)       │ %-12s │ %-12s │ %-12s │\n" "$proto_max" "$json_max" "-"
printf "│ QPS (请求/秒)       │ %-12s │ %-12s │ %+11s%% │\n" "$proto_rps" "$json_rps" "$rps_diff"
echo "└─────────────────────┴──────────────┴──────────────┴──────────────┘"
echo ""

# 延迟分布对比
echo "延迟分布 (P50, P90, P95, P99):"
echo ""

proto_p50=$(jq -r '.latencyDistribution[] | select(.percentage == 50) | .latency' "$PROTO_OUTPUT")
proto_p90=$(jq -r '.latencyDistribution[] | select(.percentage == 90) | .latency' "$PROTO_OUTPUT")
proto_p95=$(jq -r '.latencyDistribution[] | select(.percentage == 95) | .latency' "$PROTO_OUTPUT")
proto_p99=$(jq -r '.latencyDistribution[] | select(.percentage == 99) | .latency' "$PROTO_OUTPUT")

json_p50=$(jq -r '.latencyDistribution[] | select(.percentage == 50) | .latency' "$JSON_OUTPUT")
json_p90=$(jq -r '.latencyDistribution[] | select(.percentage == 90) | .latency' "$JSON_OUTPUT")
json_p95=$(jq -r '.latencyDistribution[] | select(.percentage == 95) | .latency' "$JSON_OUTPUT")
json_p99=$(jq -r '.latencyDistribution[] | select(.percentage == 99) | .latency' "$JSON_OUTPUT")

echo "┌──────────┬──────────────┬──────────────┬──────────────┐"
echo "│ 百分位   │ Protobuf     │ JSON         │ 差异         │"
echo "├──────────┼──────────────┼──────────────┼──────────────┤"
p50_diff=$(echo "scale=2; (($json_p50 - $proto_p50) / $proto_p50) * 100" | bc)
p90_diff=$(echo "scale=2; (($json_p90 - $proto_p90) / $proto_p90) * 100" | bc)
p95_diff=$(echo "scale=2; (($json_p95 - $proto_p95) / $proto_p95) * 100" | bc)
p99_diff=$(echo "scale=2; (($json_p99 - $proto_p99) / $proto_p99) * 100" | bc)
printf "│ P50      │ %-12s │ %-12s │ %+11s%% │\n" "$proto_p50" "$json_p50" "$p50_diff"
printf "│ P90      │ %-12s │ %-12s │ %+11s%% │\n" "$proto_p90" "$json_p90" "$p90_diff"
printf "│ P95      │ %-12s │ %-12s │ %+11s%% │\n" "$proto_p95" "$json_p95" "$p95_diff"
printf "│ P99      │ %-12s │ %-12s │ %+11s%% │\n" "$proto_p99" "$json_p99" "$p99_diff"
echo "└──────────┴──────────────┴──────────────┴──────────────┘"
echo ""

# 总结
echo "=========================================="
echo "总结:"
echo "=========================================="
if (( $(echo "$avg_diff > 0" | bc -l) )); then
    echo "✓ Protobuf 平均延迟比 JSON 快 $avg_diff%"
else
    echo "✗ JSON 平均延迟比 Protobuf 快 ${avg_diff#-}%"
fi

if (( $(echo "$rps_diff < 0" | bc -l) )); then
    echo "✓ Protobuf QPS 比 JSON 高 ${rps_diff#-}%"
else
    echo "✗ JSON QPS 比 Protobuf 高 $rps_diff%"
fi
echo ""

