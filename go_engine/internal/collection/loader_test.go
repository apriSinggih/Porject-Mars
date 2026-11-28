package collection

import (
	"os"
	"path/filepath"
	"testing"
)

func TestLoaderLoadCollection(t *testing.T) {
	workspace := t.TempDir()
	path := filepath.Join(workspace, "collection.yaml")
	if err := os.WriteFile(path, []byte("name: Local API\n"), 0o600); err != nil {
		t.Fatal(err)
	}

	got, err := NewLoader(workspace).Load()
	if err != nil {
		t.Fatalf("Load() error = %v", err)
	}
	if got.Name != "Local API" {
		t.Errorf("Load().Name = %q, want %q", got.Name, "Local API")
	}
}

func TestLoaderLoadCollectionErrors(t *testing.T) {
	tests := []struct {
		name string
		data string
	}{
		{name: "unknown field", data: "name: Local API\nunknown: value\n"},
		{name: "invalid YAML", data: "name: [unterminated\n"},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			workspace := t.TempDir()
			path := filepath.Join(workspace, "collection.yaml")
			if err := os.WriteFile(path, []byte(tt.data), 0o600); err != nil {
				t.Fatal(err)
			}
			if _, err := NewLoader(workspace).Load(); err == nil {
				t.Fatal("Load() succeeded, want a YAML parsing error")
			}
		})
	}
}

func TestLoadWorkspace(t *testing.T) {
	root := t.TempDir()
	files := map[string]string{
		"collection.yaml": `
schema_version: "1"
name: Test API
`,
		"environments/local.yml": `
schema_version: "1"
name: Local
variables:
  BASE_URL: http://127.0.0.1:8080
`,
		"environments/staging.yaml": `
schema_version: "1"
name: Staging
variables:
  BASE_URL: https://staging.example.test
`,
		"requests/auth/login.yaml": `
id: login
name: Login
method: POST
url: "{{BASE_URL}}/auth/login"
params:
  - key: source
    value: web
`,
		"requests/users/get-user.yml": `
id: get-user
name: Get User
method: GET
url: "{{BASE_URL}}/users/1"
`,
	}
	for name, content := range files {
		path := filepath.Join(root, name)
		if err := os.MkdirAll(filepath.Dir(path), 0o700); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(path, []byte(content), 0o600); err != nil {
			t.Fatal(err)
		}
	}

	workspace, err := LoadWorkspace(root)
	if err != nil {
		t.Fatalf("LoadWorkspace() error = %v", err)
	}
	if workspace.Collection.Name != "Test API" {
		t.Errorf("collection name = %q, want %q", workspace.Collection.Name, "Test API")
	}
	if got := workspace.Environments["Local"].Variables["BASE_URL"]; got != "http://127.0.0.1:8080" {
		t.Errorf("Local BASE_URL = %q, want %q", got, "http://127.0.0.1:8080")
	}
	if got := workspace.Environments["Staging"].Variables["BASE_URL"]; got != "https://staging.example.test" {
		t.Errorf("Staging BASE_URL = %q, want %q", got, "https://staging.example.test")
	}
	if len(workspace.Requests) != 2 {
		t.Fatalf("request count = %d, want 2", len(workspace.Requests))
	}
	if got := workspace.Requests[0].RelativePath; got != "requests/auth/login.yaml" {
		t.Errorf("first request path = %q, want %q", got, "requests/auth/login.yaml")
	}
	if got := workspace.Requests[0].ID; got != "login" {
		t.Errorf("first request ID = %q, want %q", got, "login")
	}
	if len(workspace.Requests[0].QueryParams) != 1 || workspace.Requests[0].QueryParams[0].Key != "source" {
		t.Errorf("first request params = %+v, want source param", workspace.Requests[0].QueryParams)
	}
	if got := workspace.Requests[1].RelativePath; got != "requests/users/get-user.yml" {
		t.Errorf("second request path = %q, want %q", got, "requests/users/get-user.yml")
	}
}
