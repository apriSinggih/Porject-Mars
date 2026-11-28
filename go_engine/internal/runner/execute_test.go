package runner

import (
	"context"
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"mars/go_engine/internal/collection"
)

func TestInterpolateVariablesWithUnknownPlaceholder(t *testing.T) {
	got := collection.InterpolateVariables(
		"https://{{ HOST }}/{{ PATH }}?missing={{ UNKNOWN }}",
		map[string]string{"HOST": "api.example.test", "PATH": "users"},
	)
	want := "https://api.example.test/users?missing={{ UNKNOWN }}"
	if got != want {
		t.Fatalf("InterpolateVariables() = %q, want %q", got, want)
	}
}

func TestExecuteGETQueryParamsAndHeaders(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodGet {
			t.Errorf("method = %q, want %q", r.Method, http.MethodGet)
		}
		if got := r.URL.Query().Get("filter"); got != "a b&c" {
			t.Errorf("filter query = %q, want %q", got, "a b&c")
		}
		if got := r.URL.Query().Get("page"); got != "2" {
			t.Errorf("page query = %q, want %q", got, "2")
		}
		if got := r.Header.Get("X-API-Key"); got != "secret" {
			t.Errorf("X-API-Key = %q, want %q", got, "secret")
		}
		_, _ = io.WriteString(w, "ok")
	}))
	defer server.Close()

	_, err := New().Execute(collection.RequestSpec{
		Method: http.MethodGet,
		URL:    server.URL + "/items",
		QueryParams: []collection.KeyValue{
			{Key: "filter", Value: "{{ FILTER }}"},
			{Key: "page", Value: "2"},
		},
		Headers: []collection.KeyValue{{
			Key:   "X-API-Key",
			Value: "{{ API_KEY }}",
		}},
	}, map[string]string{
		"FILTER":  "a b&c",
		"API_KEY": "secret",
	})
	if err != nil {
		t.Fatalf("Execute() error = %v", err)
	}
}

func TestExecutePOSTJSONAndTimingMetrics(t *testing.T) {
	const requestBody = `{"name":"{{ NAME }}","active":true}`
	const expandedBody = `{"name":"Ada","active":true}`
	responseBody := []byte(`{"accepted":true}`)
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodPost {
			t.Errorf("method = %q, want %q", r.Method, http.MethodPost)
		}
		if got := r.Header.Get("Content-Type"); got != "application/json" {
			t.Errorf("Content-Type = %q, want %q", got, "application/json")
		}
		body, err := io.ReadAll(r.Body)
		if err != nil {
			t.Errorf("read request body: %v", err)
		}
		if got := string(body); got != expandedBody {
			t.Errorf("request body = %q, want %q", got, expandedBody)
		}
		w.WriteHeader(http.StatusCreated)
		_, _ = w.Write(responseBody)
	}))
	defer server.Close()

	result, err := New().Execute(collection.RequestSpec{
		Method: http.MethodPost,
		URL:    server.URL,
		Headers: []collection.KeyValue{{
			Key:   "Content-Type",
			Value: "application/json",
		}},
		Body: collection.RequestBody{Type: "json", Mode: "raw", Raw: requestBody},
	}, map[string]string{"NAME": "Ada"})
	if err != nil {
		t.Fatalf("Execute() error = %v", err)
	}
	if result.Body != string(responseBody) || result.BodySizeBytes != int64(len(responseBody)) {
		t.Errorf("response body/size = %q/%d, want %q/%d", result.Body, result.BodySizeBytes, responseBody, len(responseBody))
	}

	encodedMetrics, err := json.Marshal(result.TimingMetrics)
	if err != nil {
		t.Fatalf("marshal timing metrics: %v", err)
	}
	var metrics map[string]float64
	if err := json.Unmarshal(encodedMetrics, &metrics); err != nil {
		t.Fatalf("unmarshal timing metrics: %v", err)
	}
	ttfb, hasTTFB := metrics["ttfb_ms"]
	total, hasTotal := metrics["total_ms"]
	if !hasTTFB || !hasTotal || ttfb <= 0 || total < ttfb || total > 10_000 {
		t.Errorf("unexpected timing metrics: %s", encodedMetrics)
	}
}

func TestExecuteRedirectOption(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/start" {
			http.Redirect(w, r, "/target", http.StatusFound)
			return
		}
		_, _ = io.WriteString(w, "target")
	}))
	defer server.Close()

	r := New()
	spec := collection.RequestSpec{Method: http.MethodGet, URL: server.URL + "/start"}

	stopped, err := r.Execute(spec, nil)
	if err != nil {
		t.Fatalf("Execute() without redirects error = %v", err)
	}
	if stopped.Status != http.StatusFound {
		t.Errorf("status without redirects = %d, want %d", stopped.Status, http.StatusFound)
	}

	spec.Options.FollowRedirects = true
	followed, err := r.Execute(spec, nil)
	if err != nil {
		t.Fatalf("Execute() with redirects error = %v", err)
	}
	if followed.Status != http.StatusOK || followed.Body != "target" {
		t.Errorf("followed response = %d %q, want %d %q", followed.Status, followed.Body, http.StatusOK, "target")
	}
}

func TestExecuteTLSVerificationOption(t *testing.T) {
	server := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		_, _ = io.WriteString(w, "ok")
	}))
	defer server.Close()

	r := New()
	spec := collection.RequestSpec{Method: http.MethodGet, URL: server.URL}
	if _, err := r.Execute(spec, nil); err == nil {
		t.Fatal("Execute() without InsecureSkipVerify succeeded with an untrusted certificate")
	}

	spec.Options.InsecureSkipVerify = true
	result, err := r.Execute(spec, nil)
	if err != nil {
		t.Fatalf("Execute() with InsecureSkipVerify error = %v", err)
	}
	if result.Body != "ok" || result.TimingMetrics.TLSHandshake <= 0 {
		t.Errorf("unexpected TLS response or timing metrics: %+v", result)
	}
}

func TestExecuteTimeout(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		time.Sleep(100 * time.Millisecond)
		_, _ = io.WriteString(w, "late")
	}))
	defer server.Close()

	_, err := New().Execute(collection.RequestSpec{
		Method:  http.MethodGet,
		URL:     server.URL,
		Options: collection.ExecutionOptions{Timeout: "10ms"},
	}, nil)
	if !errors.Is(err, context.DeadlineExceeded) {
		t.Fatalf("Execute() error = %v, want context deadline exceeded", err)
	}
}
