# JSON Codec for gRPC-Go

这个包提供了 JSON 序列化方式的 CodecV2 实现，可以作为 protobuf 的替代方案。

## 使用方法

### 1. 导入 JSON Codec

在客户端和服务器端都需要导入 JSON codec 包（通常使用匿名导入）：

```go
import (
    _ "google.golang.org/grpc/encoding/json" // 注册 JSON codec
)
```

### 2. 客户端使用

#### 方式一：在单个 RPC 调用中指定

```go
import (
    "context"
    "google.golang.org/grpc"
    _ "google.golang.org/grpc/encoding/json"
)

// 在 RPC 调用时指定使用 JSON codec
response, err := client.MyCall(ctx, request, grpc.CallContentSubtype("json"))
```

#### 方式二：为整个客户端连接设置默认 codec

```go
import (
    "google.golang.org/grpc"
    _ "google.golang.org/grpc/encoding/json"
)

// 创建客户端时设置默认使用 JSON codec
conn, err := grpc.NewClient(
    target,
    grpc.WithDefaultCallOptions(grpc.CallContentSubtype("json")),
)
```

### 3. 服务器端使用

服务器端只需要导入 JSON codec 包即可，gRPC 会根据请求的 Content-Type 自动选择相应的 codec：

```go
import (
    "google.golang.org/grpc"
    _ "google.golang.org/grpc/encoding/json"
)

// 服务器会自动根据请求的 content-subtype 使用相应的 codec
s := grpc.NewServer()
// ... 注册服务 ...
```

## 注意事项

1. **性能考虑**：JSON 序列化的性能通常比 protobuf 慢 3-4 倍，数据体积也大约大 30-50%。如果性能是关键考虑因素，建议继续使用 protobuf。

2. **消息类型**：JSON codec 可以序列化任何可以被 `encoding/json` 包序列化的 Go 类型，包括：
   - 结构体（需要 JSON 标签）
   - 基本类型（int, string, bool 等）
   - 切片和映射

3. **兼容性**：客户端和服务器端必须都注册了相同的 codec，否则会导致序列化/反序列化失败。

4. **Content-Type**：使用 JSON codec 时，HTTP/2 请求的 Content-Type 会被设置为 `application/grpc+json`。

## 示例

### 定义消息类型

```go
type Request struct {
    ID    int    `json:"id"`
    Name  string `json:"name"`
    Value []byte `json:"value"`
}

type Response struct {
    Status  int    `json:"status"`
    Message string `json:"message"`
}
```

### 客户端示例

```go
package main

import (
    "context"
    "log"
    
    "google.golang.org/grpc"
    _ "google.golang.org/grpc/encoding/json"
)

func main() {
    conn, err := grpc.NewClient("localhost:50051",
        grpc.WithDefaultCallOptions(grpc.CallContentSubtype("json")),
    )
    if err != nil {
        log.Fatal(err)
    }
    defer conn.Close()
    
    // 使用 JSON codec 进行 RPC 调用
    req := &Request{ID: 1, Name: "test"}
    resp := &Response{}
    err = conn.Invoke(context.Background(), "/service/Method", req, resp)
    // ...
}
```

### 服务器端示例

```go
package main

import (
    "google.golang.org/grpc"
    _ "google.golang.org/grpc/encoding/json"
)

func main() {
    s := grpc.NewServer()
    // 注册服务...
    // 服务器会自动根据请求的 content-subtype 使用 JSON codec
}
```

