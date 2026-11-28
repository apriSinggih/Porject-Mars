package api

import (
	"bytes"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestHealthAndWorkspaceEndpoints(t *testing.T) {
	workspacePath := createWorkspace(t, "http://example.test")
	server := NewServer(0, workspacePath)

	healthResponse := serve(t, server, http.MethodGet, "/health", nil)
	if healthResponse.Code != http.StatusOK {
		t.Fatalf("GET /health status = %d, want %d", healthResponse.Code, http.StatusOK)
	}
	var health HealthResponse
	if err := json.Unmarshal(healthResponse.Body.Bytes(), &health); err != nil {
		t.Fatalf("decode health response: %v", err)
	}
	if health.Status != "ok" || health.Version != Version || health.Workspace != workspacePath {
		t.Errorf("health response = %+v", health)
	}

	workspaceResponse := serve(t, server, http.MethodGet, "/api/workspace", nil)
	if workspaceResponse.Code != http.StatusOK {
		t.Fatalf("GET /api/workspace status = %d, want %d: %s", workspaceResponse.Code, http.StatusOK, workspaceResponse.Body)
	}
	var result APIResponse[WorkspaceDTO]
	if err := json.Unmarshal(workspaceResponse.Body.Bytes(), &result); err != nil {
		t.Fatalf("decode workspace response: %v", err)
	}
	if !result.Success || len(result.Data.Collections) != 1 {
		t.Fatalf("workspace response = %+v", result)
	}
	collection := result.Data.Collections[0]
	if collection.Name != "Test Collection" || len(collection.Environments) != 1 ||
		collection.Environments[0].Name != "local" {
		t.Errorf("collection summary = %+v", collection)
	}
	if len(collection.RequestTree) != 1 || collection.RequestTree[0].Name != "users" ||
		len(collection.RequestTree[0].Children) != 1 ||
		collection.RequestTree[0].Children[0].RequestID != "saved-get" {
		t.Errorf("request tree = %+v", collection.RequestTree)
	}
	if strings.Contains(workspaceResponse.Body.String(), "not-for-sidebar") {
		t.Error("workspace response exposed environment variable values")
	}
}

func TestExecuteEndpointAdHocAndSavedRequest(t *testing.T) {
	upstream := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/items" || r.Method != http.MethodGet {
			t.Errorf("upstream request = %s %s", r.Method, r.URL.Path)
		}
		if r.URL.Query().Get("q") != "hello" {
			t.Errorf("q = %q, want %q", r.URL.Query().Get("q"), "hello")
		}
		if r.Header.Get("X-Collection") != "test" {
			t.Errorf("X-Collection = %q, want %q", r.Header.Get("X-Collection"), "test")
		}
		_, _ = io.WriteString(w, `{"ok":true}`)
	}))
	defer upstream.Close()

	server := NewServer(0, createWorkspace(t, upstream.URL))
	requests := []ExecuteRequest{
		{
			Request: &RequestDTO{
				Method:      http.MethodGet,
				URL:         "{{BASE_URL}}/items",
				QueryParams: []KeyValueDTO{{Key: "q", Value: "{{QUERY}}"}},
			},
			Environment: "local",
		},
		{RequestID: "saved-get", Environment: "local"},
	}
	for _, request := range requests {
		response := serve(t, server, http.MethodPost, "/api/execute", request)
		if response.Code != http.StatusOK {
			t.Fatalf("POST /api/execute status = %d, want %d: %s", response.Code, http.StatusOK, response.Body)
		}
		var result ResponseWrapper
		if err := json.Unmarshal(response.Body.Bytes(), &result); err != nil {
			t.Fatalf("decode execute response: %v", err)
		}
		if !result.Success || result.Data == nil || result.Data.Status != http.StatusOK ||
			result.Data.Body != `{"ok":true}` || result.Data.TimingMetrics.TotalTime <= 0 {
			t.Errorf("execute response = %+v", result)
		}
	}
}

func TestWorkspaceReloadAndStructuredExecuteError(t *testing.T) {
	workspacePath := createWorkspace(t, "http://example.test")
	server := NewServer(0, workspacePath)

	_ = serve(t, server, http.MethodGet, "/api/workspace", nil)
	collectionPath := filepath.Join(workspacePath, "collection.yaml")
	if err := os.WriteFile(collectionPath, []byte("name: Reloaded Collection\n"), 0o600); err != nil {
		t.Fatalf("update collection file: %v", err)
	}
	reloadResponse := serve(t, server, http.MethodPost, "/api/workspace/reload", nil)
	if reloadResponse.Code != http.StatusOK {
		t.Fatalf("POST /api/workspace/reload status = %d: %s", reloadResponse.Code, reloadResponse.Body)
	}
	var reloaded APIResponse[WorkspaceDTO]
	if err := json.Unmarshal(reloadResponse.Body.Bytes(), &reloaded); err != nil {
		t.Fatalf("decode reload response: %v", err)
	}
	if got := reloaded.Data.Collections[0].Name; got != "Reloaded Collection" {
		t.Errorf("reloaded collection name = %q", got)
	}

	errorResponse := serve(t, server, http.MethodPost, "/api/execute", ExecuteRequest{
		Request:     &RequestDTO{Method: http.MethodGet, URL: "http://example.test"},
		Environment: "missing",
	})
	if errorResponse.Code != http.StatusBadRequest {
		t.Fatalf("POST /api/execute with missing environment status = %d", errorResponse.Code)
	}
	var failure ResponseWrapper
	if err := json.Unmarshal(errorResponse.Body.Bytes(), &failure); err != nil {
		t.Fatalf("decode error response: %v", err)
	}
	if failure.Success || failure.Error == nil || failure.Error.Code != "environment_not_found" {
		t.Errorf("error response = %+v", failure)
	}
}

func createWorkspace(t *testing.T, baseURL string) string {
	t.Helper()
	root := t.TempDir()
	for _, directory := range []string{"environments", "requests/users"} {
		if err := os.MkdirAll(filepath.Join(root, directory), 0o700); err != nil {
			t.Fatalf("create workspace directory: %v", err)
		}
	}

	files := map[string]string{
		"collection.yaml": `schema_version: "1"
name: Test Collection
description: Test workspace
defaults:
  headers:
    X-Collection: test
`,
		"environments/local.yaml": fmt.Sprintf(`schema_version: "1"
name: local
variables:
  BASE_URL: %q
  QUERY: hello
  SECRET: not-for-sidebar
`, baseURL),
		"requests/users/get.yaml": `id: saved-get
name: Saved Get
method: GET
url: "{{BASE_URL}}/items"
params:
  - key: q
    value: "{{QUERY}}"
`,
	}
	for name, contents := range files {
		if err := os.WriteFile(filepath.Join(root, name), []byte(contents), 0o600); err != nil {
			t.Fatalf("write workspace file %q: %v", name, err)
		}
	}
	return root
}

func serve(t *testing.T, server *Server, method, target string, payload any) *httptest.ResponseRecorder {
	t.Helper()
	var body io.Reader
	if payload != nil {
		encoded, err := json.Marshal(payload)
		if err != nil {
			t.Fatalf("encode request payload: %v", err)
		}
		body = bytes.NewReader(encoded)
	}
	request := httptest.NewRequest(method, target, body)
	response := httptest.NewRecorder()
	server.httpServer.Handler.ServeHTTP(response, request)
	return response
}
