package collection

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestSaveRequestAtomicAndReload(t *testing.T) {
	root := t.TempDir()
	if err := os.WriteFile(filepath.Join(root, "collection.yaml"), []byte("name: Test\n"), 0o600); err != nil {
		t.Fatalf("write collection.yaml: %v", err)
	}

	spec := RequestSpec{
		ID:          "update-user",
		Name:        "Update User",
		Method:      "patch",
		URL:         " {{BASE_URL}}/users/1 ",
		QueryParams: []KeyValue{{Key: "notify", Value: "true"}},
		Headers:     []KeyValue{{Key: "Content-Type", Value: "application/json"}},
		Body:        RequestBody{Type: "json", Mode: "raw", Raw: `{"name":"Mars"}`},
		Options:     ExecutionOptions{Timeout: "3s", FollowRedirects: true},
	}

	relPath, err := SaveRequest(root, "requests/users/update.yaml", spec)
	if err != nil {
		t.Fatalf("SaveRequest() error = %v", err)
	}
	if relPath != "requests/users/update.yaml" {
		t.Fatalf("relPath = %q, want requests/users/update.yaml", relPath)
	}

	// Ensure no leftover temp files remain in target directory.
	entries, err := os.ReadDir(filepath.Join(root, "requests", "users"))
	if err != nil {
		t.Fatalf("read requests/users dir: %v", err)
	}
	if len(entries) != 1 || entries[0].Name() != "update.yaml" {
		t.Fatalf("unexpected files in requests/users: %+v", entries)
	}

	ws, err := LoadWorkspace(root)
	if err != nil {
		t.Fatalf("LoadWorkspace() error = %v", err)
	}
	if len(ws.Requests) != 1 {
		t.Fatalf("len(ws.Requests) = %d, want 1", len(ws.Requests))
	}
	loaded := ws.Requests[0]
	if loaded.Method != "PATCH" || loaded.URL != "{{BASE_URL}}/users/1" || loaded.Options.Timeout != "3s" {
		t.Errorf("loaded request = %+v", loaded)
	}
}

func TestSaveRequestValidationRejectsIncompleteInputWithoutCorruptingExistingFile(t *testing.T) {
	root := t.TempDir()
	target := filepath.Join(root, "requests", "users", "get.yaml")
	if err := os.MkdirAll(filepath.Dir(target), 0o755); err != nil {
		t.Fatalf("mkdir: %v", err)
	}
	original := "id: get-user\nmethod: GET\nurl: http://example.test\n"
	if err := os.WriteFile(target, []byte(original), 0o644); err != nil {
		t.Fatalf("write original: %v", err)
	}

	tests := []struct {
		name string
		path string
		spec RequestSpec
	}{
		{
			name: "missing URL",
			path: "requests/users/get.yaml",
			spec: RequestSpec{Method: "GET", URL: "  "},
		},
		{
			name: "invalid method",
			path: "requests/users/get.yaml",
			spec: RequestSpec{Method: "BOGUS", URL: "http://example.test"},
		},
		{
			name: "empty header key",
			path: "requests/users/get.yaml",
			spec: RequestSpec{
				Method:  "GET",
				URL:     "http://example.test",
				Headers: []KeyValue{{Key: " ", Value: "x"}},
			},
		},
		{
			name: "invalid timeout",
			path: "requests/users/get.yaml",
			spec: RequestSpec{
				Method:  "GET",
				URL:     "http://example.test",
				Options: ExecutionOptions{Timeout: "not-a-duration"},
			},
		},
		{
			name: "path traversal",
			path: "requests/../../evil.yaml",
			spec: RequestSpec{Method: "GET", URL: "http://example.test"},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if _, err := SaveRequest(root, tt.path, tt.spec); err == nil {
				t.Fatalf("SaveRequest() error = nil, want validation error")
			}
		})
	}

	after, err := os.ReadFile(target)
	if err != nil {
		t.Fatalf("read target after rejected writes: %v", err)
	}
	if string(after) != original {
		t.Fatalf("existing file was modified on invalid input:\ngot:\n%s\nwant:\n%s", after, original)
	}
}

func TestSaveEnvironmentAtomicAndValidation(t *testing.T) {
	root := t.TempDir()
	if err := os.WriteFile(filepath.Join(root, "collection.yaml"), []byte("name: Test\n"), 0o600); err != nil {
		t.Fatalf("write collection.yaml: %v", err)
	}

	relPath, err := SaveEnvironment(root, "", Environment{
		Name: "Staging API",
		Variables: map[string]string{
			"BASE_URL": "https://staging.example.test",
			"TOKEN":    "secret-value",
		},
	})
	if err != nil {
		t.Fatalf("SaveEnvironment() error = %v", err)
	}
	if relPath != "environments/staging-api.yaml" {
		t.Fatalf("relPath = %q, want environments/staging-api.yaml", relPath)
	}

	ws, err := LoadWorkspace(root)
	if err != nil {
		t.Fatalf("LoadWorkspace() error = %v", err)
	}
	env, ok := ws.Environments["Staging API"]
	if !ok || env.SchemaVersion != "1" || env.Variables["BASE_URL"] != "https://staging.example.test" {
		t.Fatalf("loaded environment = %+v (ok=%t)", env, ok)
	}
	if ws.EnvironmentFiles["Staging API"] != "environments/staging-api.yaml" {
		t.Errorf("EnvironmentFiles = %+v", ws.EnvironmentFiles)
	}

	if _, err := SaveEnvironment(root, "", Environment{Name: ""}); err == nil {
		t.Error("expected error for empty environment name")
	}
	if _, err := SaveEnvironment(root, "", Environment{
		Name:      "bad",
		Variables: map[string]string{"": "v"},
	}); err == nil || !strings.Contains(err.Error(), "empty") {
		t.Errorf("expected error for empty variable key, got %v", err)
	}
}
