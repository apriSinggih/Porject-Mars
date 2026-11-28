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
