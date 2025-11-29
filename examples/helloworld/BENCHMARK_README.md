# gRPC 性能对比测试指南 - Proto vs JSON

本指南介绍如何使用 `ghz` 工具对比 Protobuf 和 JSON 序列化方式的性能差异。

## 前置要求

### 1. 安装 ghz

```bash
# 使用 Go 安装
go install github.com/bojand/ghz/cmd/ghz@latest

# 或使用 Homebrew (macOS)
brew install ghz

# 或下载预编译二进制文件
# https://github.com/bojand/ghz/releases
```

### 2. 安装 jq (可选，用于结果解析)

```bash
# macOS
brew install jq

# Ubuntu/Debian
apt-get install jq

# 或使用 Go 安装
go install github.com/itchyny/gojq/cmd/gojq@latest
```

### 3. 安装 bc (用于计算，通常系统自带)

```bash
# macOS (通常已安装)
# Ubuntu/Debian
apt-get install bc
```

## 使用步骤

### 步骤 1: 启动服务器

在一个终端窗口中启动 gRPC 服务器：

```bash
cd examples/helloworld
go run greeter_server/main.go
```

服务器将在 `localhost:50051` 上运行。

### 步骤 2: 运行性能测试

在另一个终端窗口中运行测试脚本：

```bash
cd examples/helloworld
./benchmark_proto_vs_json.sh
```

这个脚本会：
1. 使用 Protobuf codec 运行性能测试
2. 使用 JSON codec 运行性能测试
3. 将结果保存到 `benchmark_results/` 目录

### 步骤 3: 查看对比结果

运行结果对比脚本：

```bash
./compare_results.sh
```

这将显示详细的性能对比表格，包括：
- 总请求数、成功/失败数
- 平均延迟、最小/最大延迟
- QPS (每秒请求数)
- 延迟分布 (P50, P90, P95, P99)

## 测试参数配置

你可以编辑 `benchmark_proto_vs_json.sh` 来修改测试参数：

```bash
TOTAL=10000        # 总请求数
CONCURRENCY=100    # 并发数
DURATION="30s"     # 测试持续时间
```

## 手动运行 ghz 测试

如果你想手动运行单个测试，可以使用以下命令：

### Protobuf 测试

```bash
ghz \
  --proto=helloworld/helloworld.proto \
  --call=helloworld.Greeter.SayHello \
  --insecure \
  --data='{"name":"world"}' \
  --total=10000 \
  --concurrency=100 \
  --duration=30s \
  --format=json \
  --output=proto_result.json \
  localhost:50051
```

### JSON 测试

```bash
ghz \
  --proto=helloworld/helloworld.proto \
  --call=helloworld.Greeter.SayHello \
  --insecure \
  --data='{"name":"world"}' \
  --total=10000 \
  --concurrency=100 \
  --duration=30s \
  --format=json \
  --metadata='{"content-type":"application/grpc+json"}' \
  --output=json_result.json \
  localhost:50051
```

**注意**: 关键区别在于 JSON 测试使用了 `--metadata='{"content-type":"application/grpc+json"}'` 参数，这会告诉 gRPC 使用 JSON codec。

## 结果文件说明

测试完成后，会在 `benchmark_results/` 目录下生成以下文件：

- `proto_result.json` - Protobuf 测试的详细结果 (JSON 格式)
- `json_result.json` - JSON 测试的详细结果 (JSON 格式)
- `proto_stdout.txt` - Protobuf 测试的标准输出
- `json_stdout.txt` - JSON 测试的标准输出

## 预期性能差异

根据一般经验，Protobuf 相比 JSON 通常有以下优势：

| 指标 | Protobuf 优势 |
|------|--------------|
| 序列化速度 | 快 3-5 倍 |
| 反序列化速度 | 快 3-5 倍 |
| 数据体积 | 小 30-50% |
| CPU 使用 | 低 2-3 倍 |
| 内存使用 | 低 2-3 倍 |

实际结果可能因消息大小、网络条件等因素而有所不同。

## 故障排除

### 1. "no codec registered for content-subtype json"

**原因**: 服务器未导入 JSON codec 包

**解决**: 确保 `greeter_server/main.go` 中导入了 JSON codec：
```go
import _ "google.golang.org/grpc/encoding/json"
```

### 2. ghz 无法连接到服务器

**原因**: 服务器未运行或端口不正确

**解决**: 
- 检查服务器是否在运行: `lsof -i :50051`
- 确认服务器监听地址正确

### 3. 测试结果差异不明显

**可能原因**:
- 消息太小，序列化开销不明显
- 网络延迟占主导地位
- 测试参数设置不当

**建议**:
- 增加消息大小
- 增加并发数
- 延长测试时间
- 在本地网络环境测试以减少网络延迟影响

## 高级用法

### 自定义测试数据

编辑 `ghz_test.json` 来使用不同的测试数据：

```json
{
  "name": "performance_test_user"
}
```

### 生成性能报告

使用 ghz 的 HTML 报告功能：

```bash
ghz \
  --proto=helloworld/helloworld.proto \
  --call=helloworld.Greeter.SayHello \
  --insecure \
  --data='{"name":"world"}' \
  --total=10000 \
  --concurrency=100 \
  --format=html \
  --output=report.html \
  localhost:50051
```

### 压力测试不同消息大小

可以创建多个测试脚本来测试不同大小的消息：

```bash
# 小消息 (100 bytes)
# 中消息 (1 KB)
# 大消息 (10 KB)
# 超大消息 (100 KB)
```

## 参考资源

- [ghz 官方文档](https://ghz.sh/)
- [gRPC 性能最佳实践](https://grpc.io/docs/guides/performance/)
- [Protocol Buffers vs JSON](https://developers.google.com/protocol-buffers/docs/overview)

