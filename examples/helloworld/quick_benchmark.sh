#!/bin/bash
# 快速性能对比测试 - 简化版本

set -e

echo "=========================================="
echo "快速性能对比: Proto vs JSON"
echo "=========================================="
echo ""

# 检查服务器
if ! nc -z localhost 50051 2>/dev/null; then
    echo "错误: 服务器未运行"
    echo "请先启动: go run greeter_server/main.go"
    exit 1
fi

# 测试参数
TOTAL=1000
CONCURRENCY=10

echo "测试参数: 总请求=$TOTAL, 并发=$CONCURRENCY"
echo ""

# Protobuf 测试
echo "[1/2] 测试 Protobuf..."
ghz \
  --proto=helloworld/helloworld.proto \
  --call=helloworld.Greeter.SayHello \
  --insecure \
  --data='{"name":"world"}' \
  --total=$TOTAL \
  --concurrency=$CONCURRENCY \
  localhost:50051

echo ""
echo "[2/2] 测试 JSON..."
echo "注意: 如果看到 'no codec registered' 错误，说明 ghz 可能不支持通过 metadata 设置 codec"
echo ""

# JSON 测试 - 尝试不同的 metadata 格式
ghz \
  --proto=helloworld/helloworld.proto \
  --call=helloworld.Greeter.SayHello \
  --insecure \
  --data='{"name":"world"}' \
  --total=$TOTAL \
  --concurrency=$CONCURRENCY \
  --metadata='content-type:application/grpc+json' \
  localhost:50051 2>&1 || {
    echo ""
    echo "提示: 如果上述方法不工作，可能需要使用自定义客户端来测试 JSON codec"
    echo "可以修改 greeter_client/main.go 来使用 JSON codec"
}

echo ""
echo "测试完成！"

