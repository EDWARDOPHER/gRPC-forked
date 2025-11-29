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

// Package json defines the JSON codec. Importing this package will
// register the codec.
package json

import (
	"encoding/json"
	"fmt"

	"google.golang.org/grpc/encoding"
	"google.golang.org/grpc/mem"
	"google.golang.org/protobuf/encoding/protojson"
	"google.golang.org/protobuf/proto"
	"google.golang.org/protobuf/protoadapt"
)

// Name is the name registered for the JSON codec.
const Name = "json"

func init() {
	encoding.RegisterCodecV2(&codecV2{})
}

// codecV2 is a CodecV2 implementation with JSON. It can be used as an
// alternative to the default proto codec.
type codecV2 struct{}

func (c *codecV2) Marshal(v any) (data mem.BufferSlice, err error) {
	var buf []byte

	// Check if v is a protobuf message
	if msg := messageV2Of(v); msg != nil {
		// Use protojson for protobuf messages
		marshalOptions := protojson.MarshalOptions{
			UseProtoNames:   true,
			EmitUnpopulated: false,
		}
		buf, err = marshalOptions.Marshal(msg)
		if err != nil {
			return nil, fmt.Errorf("json: failed to marshal proto message: %w", err)
		}
	} else {
		// Use standard JSON for other types
		buf, err = json.Marshal(v)
		if err != nil {
			return nil, fmt.Errorf("json: failed to marshal: %w", err)
		}
	}

	// Use buffer pooling for large data, similar to proto codec
	size := len(buf)
	if mem.IsBelowBufferPoolingThreshold(size) {
		// For small data, use SliceBuffer directly
		data = append(data, mem.SliceBuffer(buf))
	} else {
		// For large data, use buffer pool
		pool := mem.DefaultBufferPool()
		poolBuf := pool.Get(size)
		copy(*poolBuf, buf)
		*poolBuf = (*poolBuf)[:size]
		data = append(data, mem.NewBuffer(poolBuf, pool))
	}

	return data, nil
}

func (c *codecV2) Unmarshal(data mem.BufferSlice, v any) error {
	// Materialize the buffer slice to a single contiguous buffer
	buf := data.MaterializeToBuffer(mem.DefaultBufferPool())
	defer buf.Free()

	// Check if v is a protobuf message
	if msg := messageV2Of(v); msg != nil {
		// Use protojson for protobuf messages
		unmarshalOptions := protojson.UnmarshalOptions{
			DiscardUnknown: false,
		}
		if err := unmarshalOptions.Unmarshal(buf.ReadOnlyData(), msg); err != nil {
			return fmt.Errorf("json: failed to unmarshal proto message: %w", err)
		}
	} else {
		// Use standard JSON for other types
		if err := json.Unmarshal(buf.ReadOnlyData(), v); err != nil {
			return fmt.Errorf("json: failed to unmarshal: %w", err)
		}
	}

	return nil
}

// messageV2Of converts v to a proto.Message if possible.
func messageV2Of(v any) proto.Message {
	switch v := v.(type) {
	case protoadapt.MessageV1:
		return protoadapt.MessageV2Of(v)
	case protoadapt.MessageV2:
		return v
	}
	// Try direct proto.Message check as fallback
	if msg, ok := v.(proto.Message); ok {
		return msg
	}
	return nil
}

func (c *codecV2) Name() string {
	return Name
}
