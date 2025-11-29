#!/bin/bash
# gRPC 性能对比测试脚本 - Proto vs JSON
# 使用 ghz 工具对比 protobuf 和 JSON 序列化的性能差异

set -e

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# 检查 ghz 是否安装
if ! command -v ghz &> /dev/null; then
    echo -e "${RED}错误: ghz 未安装${NC}"
    echo "请安装 ghz: go install github.com/bojand/ghz/cmd/ghz@latest"
    exit 1
fi

# 测试参数
PROTO_FILE="helloworld/helloworld.proto"
CALL="helloworld.Greeter.SayHello"
SERVER="localhost:50051"
TOTAL=10000
CONCURRENCY=100
DURATION="30s"
DATA_FILE="ghz_test.json"

# 输出目录
OUTPUT_DIR="benchmark_results"
mkdir -p "$OUTPUT_DIR"

echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}gRPC 性能对比测试: Proto vs JSON${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""
echo "测试参数:"
echo "  - 总请求数: $TOTAL"
echo "  - 并发数: $CONCURRENCY"
echo "  - 持续时间: $DURATION"
echo "  - 服务器: $SERVER"
echo ""

# 检查服务器是否运行
if ! nc -z localhost 50051 2>/dev/null; then
    echo -e "${YELLOW}警告: 服务器似乎未运行在 localhost:50051${NC}"
    echo "请先启动服务器: go run greeter_server/main.go"
    echo ""
fi

# 1. 测试 Protobuf (默认)
echo -e "${GREEN}[1/2] 测试 Protobuf 序列化...${NC}"
PROTO_OUTPUT="$OUTPUT_DIR/proto_result.json"
ghz \
  --proto="$PROTO_FILE" \
  --call="$CALL" \
  --insecure \
  --data="@$DATA_FILE" \
  --total=$TOTAL \
  --concurrency=$CONCURRENCY \
  --duration=$DURATION \
  --format=json \
  --output="$PROTO_OUTPUT" \
  "$SERVER" > "$OUTPUT_DIR/proto_stdout.txt" 2>&1

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ Protobuf 测试完成${NC}"
    echo "  结果保存到: $PROTO_OUTPUT"
else
    echo -e "${RED}✗ Protobuf 测试失败${NC}"
    exit 1
fi

echo ""

# 2. 测试 JSON
echo -e "${GREEN}[2/2] 测试 JSON 序列化...${NC}"
JSON_OUTPUT="$OUTPUT_DIR/json_result.json"
# 使用 metadata 设置 content-subtype 为 json
ghz \
  --proto="$PROTO_FILE" \
  --call="$CALL" \
  --insecure \
  --data="@$DATA_FILE" \
  --total=$TOTAL \
  --concurrency=$CONCURRENCY \
  --duration=$DURATION \
  --format=json \
  --metadata='{"content-type":"application/grpc+json"}' \
  --output="$JSON_OUTPUT" \
  "$SERVER" > "$OUTPUT_DIR/json_stdout.txt" 2>&1

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ JSON 测试完成${NC}"
    echo "  结果保存到: $JSON_OUTPUT"
else
    echo -e "${RED}✗ JSON 测试失败${NC}"
    exit 1
fi

echo ""
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}测试完成！${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""

# 解析并显示对比结果
echo -e "${YELLOW}性能对比摘要:${NC}"
echo ""

# 使用 jq 解析结果（如果可用）
if command -v jq &> /dev/null; then
    echo "Protobuf 结果:"
    jq -r '.summary | "  总请求数: \(.total), 成功: \(.successCount), 失败: \(.failureCount)\n  平均延迟: \(.average), 最小: \(.fastest), 最大: \(.slowest)\n  QPS: \(.rps)"' "$PROTO_OUTPUT" 2>/dev/null || echo "  无法解析结果"
    echo ""
    echo "JSON 结果:"
    jq -r '.summary | "  总请求数: \(.total), 成功: \(.successCount), 失败: \(.failureCount)\n  平均延迟: \(.average), 最小: \(.fastest), 最大: \(.slowest)\n  QPS: \(.rps)"' "$JSON_OUTPUT" 2>/dev/null || echo "  无法解析结果"
else
    echo "提示: 安装 jq 可以自动解析结果"
    echo "  brew install jq  (macOS)"
    echo "  apt-get install jq  (Ubuntu/Debian)"
    echo ""
    echo "详细结果请查看:"
    echo "  - Protobuf: $PROTO_OUTPUT"
    echo "  - JSON: $JSON_OUTPUT"
fi

echo ""
echo -e "${YELLOW}详细结果文件:${NC}"
echo "  Protobuf: $PROTO_OUTPUT"
echo "  JSON: $JSON_OUTPUT"
echo ""

