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

package json

import (
	"bytes"
	"sync"
	"testing"

	"google.golang.org/grpc/encoding"
	"google.golang.org/grpc/internal/grpctest"
)

type testMessage struct {
	ID    int    `json:"id"`
	Name  string `json:"name"`
	Value []byte `json:"value"`
}

func marshalAndUnmarshal(t *testing.T, codec encoding.CodecV2, msg *testMessage) {
	marshalledBytes, err := codec.Marshal(msg)
	if err != nil {
		t.Fatalf("codec.Marshal(_) returned an error: %v", err)
	}
	defer marshalledBytes.Free()

	result := &testMessage{}
	if err := codec.Unmarshal(marshalledBytes, result); err != nil {
		t.Fatalf("codec.Unmarshal(_) returned an error: %v", err)
	}

	if result.ID != msg.ID {
		t.Errorf("Unexpected ID; got %d; want %d", result.ID, msg.ID)
	}
	if result.Name != msg.Name {
		t.Errorf("Unexpected Name; got %s; want %s", result.Name, msg.Name)
	}
	if !bytes.Equal(result.Value, msg.Value) {
		t.Errorf("Unexpected Value; got %v; want %v", result.Value, msg.Value)
	}
}

type s struct {
	grpctest.Tester
}

func Test(t *testing.T) {
	grpctest.RunSubTests(t, s{})
}

func (s) TestBasicJSONCodecMarshalAndUnmarshal(t *testing.T) {
	msg := &testMessage{
		ID:    123,
		Name:  "test",
		Value: []byte{1, 2, 3},
	}
	marshalAndUnmarshal(t, &codecV2{}, msg)
}

func (s) TestConcurrentUsage(t *testing.T) {
	const (
		numGoRoutines   = 100
		numMarshUnmarsh = 1000
	)

	testMessages := []*testMessage{
		{ID: 1, Name: "one", Value: []byte("one")},
		{ID: 2, Name: "two", Value: []byte("two")},
		{ID: 3, Name: "three", Value: []byte("three")},
		{ID: 4, Name: "four", Value: []byte("four")},
		{ID: 5, Name: "five", Value: []byte("five")},
	}

	var wg sync.WaitGroup
	codec := &codecV2{}

	for i := 0; i < numGoRoutines; i++ {
		wg.Add(1)
		go func() {
			defer wg.Done()
			for k := 0; k < numMarshUnmarsh; k++ {
				marshalAndUnmarshal(t, codec, testMessages[k%len(testMessages)])
			}
		}()
	}

	wg.Wait()
}

func (s) TestCodecName(t *testing.T) {
	codec := &codecV2{}
	if codec.Name() != Name {
		t.Errorf("codec.Name() = %s; want %s", codec.Name(), Name)
	}
}
