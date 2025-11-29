#!/bin/bash
# 使用自定义 Go 客户端进行性能对比测试

set -e

echo "=========================================="
echo "gRPC 性能对比测试: Proto vs JSON"
echo "使用自定义 Go 客户端"
echo "=========================================="
echo ""

# 检查服务器
if ! nc -z localhost 50051 2>/dev/null; then
    echo "错误: 服务器未运行"
    echo "请先启动: go run greeter_server/main.go"
    exit 1
fi

# 测试参数
TOTAL=10000
CONCURRENCY=100
DURATION="30s"

echo "测试参数:"
echo "  - 并发数: $CONCURRENCY"
echo "  - 持续时间: $DURATION"
echo ""

# 编译客户端
echo "编译 benchmark 客户端..."
go build -o benchmark_client benchmark_client.go

# 测试 Protobuf
echo ""
echo "=========================================="
echo "[1/2] 测试 Protobuf Codec"
echo "=========================================="
./benchmark_client \
  -addr=localhost:50051 \
  -codec=proto \
  -concurrency=$CONCURRENCY \
  -duration=$DURATION

# 等待一下
sleep 2

# 测试 JSON
echo ""
echo "=========================================="
echo "[2/2] 测试 JSON Codec"
echo "=========================================="
./benchmark_client \
  -addr=localhost:50051 \
  -codec=json \
  -concurrency=$CONCURRENCY \
  -duration=$DURATION

echo ""
echo "=========================================="
echo "测试完成！"
echo "=========================================="
echo ""
echo "提示: 可以多次运行此脚本以获得更准确的结果"
echo "     建议运行 3-5 次并取平均值"

# 清理
rm -f benchmark_client

