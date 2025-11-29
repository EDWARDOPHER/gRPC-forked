a#!/bin/bash
# gRPC 压力测试脚本 - 使用 ghz

# 基本测试 - 100 个请求，10 个并发
echo "=== 基本压力测试 ==="
ghz \
  --proto=helloworld/helloworld.proto \
  --call=helloworld.Greeter.SayHello \
  --insecure \
  --data='{"name":"world"}' \
  --total=100 \
  --concurrency=10 \
  localhost:50051

echo ""
echo "=== 中等压力测试 ==="
# 中等压力 - 1000 个请求，50 个并发
ghz \
  --proto=helloworld/helloworld.proto \
  --call=helloworld.Greeter.SayHello \
  --insecure \
  --data='{"name":"world"}' \
  --total=1000 \
  --concurrency=50 \
  --duration=30s \
  localhost:50051

echo ""
echo "=== 高压力测试 ==="
# 高压力 - 5000 个请求，100 个并发
ghz \
  --proto=helloworld/helloworld.proto \
  --call=helloworld.Greeter.SayHello \
  --insecure \
  --data='{"name":"world"}' \
  --total=5000 \
  --concurrency=100 \
  --duration=60s \
  localhost:50051

