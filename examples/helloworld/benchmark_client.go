/*
 *
 * Copyright 2024 gRPC authors.
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 *
 */

// Package main implements a benchmark client for comparing Proto vs JSON codec performance.
package main

import (
	"context"
	"flag"
	"fmt"
	"log"
	"sort"
	"sync"
	"sync/atomic"
	"time"

	"google.golang.org/grpc"
	"google.golang.org/grpc/credentials/insecure"
	_ "google.golang.org/grpc/encoding/json" // 注册 JSON codec
	pb "google.golang.org/grpc/examples/helloworld/helloworld"
)

var (
	addr        = flag.String("addr", "localhost:50051", "服务器地址")
	codec       = flag.String("codec", "proto", "使用的 codec: proto 或 json")
	total       = flag.Int("total", 10000, "总请求数")
	concurrency = flag.Int("concurrency", 100, "并发数")
	duration    = flag.Duration("duration", 30*time.Second, "测试持续时间")
)

type stats struct {
	totalRequests   int64
	successRequests int64
	failedRequests  int64
	totalLatency    time.Duration
	minLatency      time.Duration
	maxLatency      time.Duration
	latencies       []time.Duration
	mu              sync.Mutex
}

func (s *stats) record(latency time.Duration, err error) {
	s.mu.Lock()
	defer s.mu.Unlock()

	atomic.AddInt64(&s.totalRequests, 1)
	if err != nil {
		atomic.AddInt64(&s.failedRequests, 1)
		return
	}

	atomic.AddInt64(&s.successRequests, 1)
	s.totalLatency += latency
	s.latencies = append(s.latencies, latency)

	if s.minLatency == 0 || latency < s.minLatency {
		s.minLatency = latency
	}
	if latency > s.maxLatency {
		s.maxLatency = latency
	}
}

func (s *stats) print() {
	s.mu.Lock()
	defer s.mu.Unlock()

	total := atomic.LoadInt64(&s.totalRequests)
	success := atomic.LoadInt64(&s.successRequests)
	failed := atomic.LoadInt64(&s.failedRequests)

	if total == 0 {
		return
	}

	avgLatency := s.totalLatency / time.Duration(success)

	// 计算百分位数
	if len(s.latencies) > 0 {
		sortLatencies := make([]time.Duration, len(s.latencies))
		copy(sortLatencies, s.latencies)
		sort.Slice(sortLatencies, func(i, j int) bool {
			return sortLatencies[i] < sortLatencies[j]
		})

		fmt.Println("==========================================")
		fmt.Printf("Codec: %s\n", *codec)
		fmt.Println("==========================================")
		fmt.Printf("总请求数:     %d\n", total)
		fmt.Printf("成功请求:     %d\n", success)
		fmt.Printf("失败请求:     %d\n", failed)
		fmt.Printf("成功率:       %.2f%%\n", float64(success)/float64(total)*100)
		fmt.Printf("平均延迟:     %v\n", avgLatency)
		fmt.Printf("最小延迟:     %v\n", s.minLatency)
		fmt.Printf("最大延迟:     %v\n", s.maxLatency)

		// 计算百分位数
		p50Idx := len(sortLatencies) * 50 / 100
		p90Idx := len(sortLatencies) * 90 / 100
		p95Idx := len(sortLatencies) * 95 / 100
		p99Idx := len(sortLatencies) * 99 / 100

		if p50Idx < len(sortLatencies) {
			fmt.Printf("P50 延迟:     %v\n", sortLatencies[p50Idx])
		}
		if p90Idx < len(sortLatencies) {
			fmt.Printf("P90 延迟:     %v\n", sortLatencies[p90Idx])
		}
		if p95Idx < len(sortLatencies) {
			fmt.Printf("P95 延迟:     %v\n", sortLatencies[p95Idx])
		}
		if p99Idx < len(sortLatencies) {
			fmt.Printf("P99 延迟:     %v\n", sortLatencies[p99Idx])
		}
	} else {
		fmt.Println("==========================================")
		fmt.Printf("Codec: %s\n", *codec)
		fmt.Println("==========================================")
		fmt.Printf("总请求数:     %d\n", total)
		fmt.Printf("成功请求:     %d\n", success)
		fmt.Printf("失败请求:     %d\n", failed)
	}

	fmt.Println("==========================================")
}

func runBenchmark(ctx context.Context, client pb.GreeterClient, stats *stats, wg *sync.WaitGroup) {
	defer wg.Done()

	for {
		select {
		case <-ctx.Done():
			return
		default:
			start := time.Now()
			_, err := client.SayHello(ctx, &pb.HelloRequest{Name: "world"})
			latency := time.Since(start)
			stats.record(latency, err)
		}
	}
}

func main() {
	flag.Parse()

	if *codec != "proto" && *codec != "json" {
		log.Fatalf("无效的 codec: %s，必须是 'proto' 或 'json'", *codec)
	}

	// 设置连接选项
	opts := []grpc.DialOption{
		grpc.WithTransportCredentials(insecure.NewCredentials()),
	}

	// 如果使用 JSON codec，添加 CallContentSubtype
	if *codec == "json" {
		opts = append(opts, grpc.WithDefaultCallOptions(grpc.CallContentSubtype("json")))
	}

	// 连接到服务器
	conn, err := grpc.NewClient(*addr, opts...)
	if err != nil {
		log.Fatalf("连接失败: %v", err)
	}
	defer conn.Close()

	client := pb.NewGreeterClient(conn)

	// 预热
	fmt.Printf("预热中... (codec: %s)\n", *codec)
	for i := 0; i < 10; i++ {
		_, _ = client.SayHello(context.Background(), &pb.HelloRequest{Name: "warmup"})
	}

	// 创建统计对象
	stats := &stats{}

	// 创建上下文
	ctx, cancel := context.WithTimeout(context.Background(), *duration)
	defer cancel()

	// 启动并发 goroutines
	var wg sync.WaitGroup
	startTime := time.Now()

	fmt.Printf("开始性能测试... (codec: %s, 并发数: %d, 持续时间: %v)\n", *codec, *concurrency, *duration)

	for i := 0; i < *concurrency; i++ {
		wg.Add(1)
		go runBenchmark(ctx, client, stats, &wg)
	}

	// 等待所有 goroutines 完成
	wg.Wait()
	endTime := time.Now()

	// 打印结果
	stats.print()

	elapsed := endTime.Sub(startTime)
	success := atomic.LoadInt64(&stats.successRequests)

	if elapsed > 0 && success > 0 {
		qps := float64(success) / elapsed.Seconds()
		fmt.Printf("QPS:          %.2f\n", qps)
		fmt.Printf("测试时长:     %v\n", elapsed)
	}
}
