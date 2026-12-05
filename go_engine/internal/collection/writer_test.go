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

func TestSaveAndDeleteCollectionPreservesDefaultsAndEnvironments(t *testing.T) {
	root := t.TempDir()
	initialCollection := `schema_version: "1"
name: Initial Collection
description: Old desc
defaults:
  headers:
    X-Custom: keep-me
  timeout: 4s
`
	if err := os.WriteFile(filepath.Join(root, "collection.yaml"), []byte(initialCollection), 0o600); err != nil {
		t.Fatalf("write collection.yaml: %v", err)
	}
	if _, err := SaveEnvironment(root, "", Environment{Name: "local", Variables: map[string]string{"A": "1"}}); err != nil {
		t.Fatalf("SaveEnvironment: %v", err)
	}
	if _, err := SaveRequest(root, "requests/users/get.yaml", RequestSpec{Method: "GET", URL: "http://example.test"}); err != nil {
		t.Fatalf("SaveRequest: %v", err)
	}

	if err := SaveCollection(root, Collection{Name: "  Renamed Collection  ", Description: "Updated description"}); err != nil {
		t.Fatalf("SaveCollection() error = %v", err)
	}

	ws, err := LoadWorkspace(root)
	if err != nil {
		t.Fatalf("LoadWorkspace() error = %v", err)
	}
	if !ws.HasCollection || ws.Collection.Name != "Renamed Collection" || ws.Collection.Description != "Updated description" {
		t.Fatalf("updated collection = %+v", ws.Collection)
	}
	if ws.Collection.Defaults.Timeout != "4s" || ws.Collection.Defaults.Headers["X-Custom"] != "keep-me" {
		t.Errorf("collection defaults were not preserved: %+v", ws.Collection.Defaults)
	}

	if err := DeleteCollection(root); err != nil {
		t.Fatalf("DeleteCollection() error = %v", err)
	}

	wsAfter, err := LoadWorkspace(root)
	if err != nil {
		t.Fatalf("LoadWorkspace() after delete error = %v", err)
	}
	if wsAfter.HasCollection {
		t.Errorf("expected HasCollection=false after delete")
	}
	if len(wsAfter.Requests) != 0 {
		t.Errorf("expected 0 requests after delete, got %d", len(wsAfter.Requests))
	}
	if _, ok := wsAfter.Environments["local"]; !ok {
		t.Errorf("expected local environment to be preserved after collection delete")
	}
}

func TestDeleteRequestAndValidation(t *testing.T) {
	root := t.TempDir()
	if _, err := SaveRequest(root, "requests/users/get.yaml", RequestSpec{Name: "Get User", Method: "GET", URL: "http://example.test"}); err != nil {
		t.Fatalf("SaveRequest: %v", err)
	}

	if err := DeleteRequest(root, "requests/../../outside.yaml"); err == nil {
		t.Error("expected traversal error from DeleteRequest")
	}
	if err := DeleteRequest(root, "requests/users/missing.yaml"); err == nil {
		t.Error("expected error when deleting missing request")
	}
	if err := DeleteRequest(root, "requests/users/get.yaml"); err != nil {
		t.Fatalf("DeleteRequest() error = %v", err)
	}

	if _, err := os.Stat(filepath.Join(root, "requests", "users", "get.yaml")); !os.IsNotExist(err) {
		t.Errorf("expected request file to be deleted")
	}
	if _, err := os.Stat(filepath.Join(root, "requests", "users")); err != nil {
		t.Errorf("expected folder requests/users to remain after deleting request: %v", err)
	}
}

func TestMultiCollectionAndFolderCRUD(t *testing.T) {
	root := t.TempDir()

	// Creating first collection uses root collection.yaml (id "").
	id1, err := CreateCollection(root, Collection{Name: "Primary API", Description: "Root collection"})
	if err != nil || id1 != "" {
		t.Fatalf("first CreateCollection() = (%q, %v), want ('', nil)", id1, err)
	}

	// Creating second collection allocates collections/billing-api.
	id2, err := CreateCollection(root, Collection{Name: "Billing API", Description: "Payments"})
	if err != nil || id2 != "billing-api" {
		t.Fatalf("second CreateCollection() = (%q, %v), want ('billing-api', nil)", id2, err)
	}

	// Create folder and nested folder inside second collection.
	folderPath, err := CreateFolder(root, id2, "", "invoices")
	if err != nil || folderPath != "collections/billing-api/requests/invoices" {
		t.Fatalf("CreateFolder() = (%q, %v)", folderPath, err)
	}
	nestedPath, err := CreateFolder(root, id2, folderPath, "webhooks")
	if err != nil || nestedPath != "collections/billing-api/requests/invoices/webhooks" {
		t.Fatalf("CreateFolder(nested) = (%q, %v)", nestedPath, err)
	}

	// Save multiple new requests in nested folder -> unique filenames generated.
	reqPath1, err := SaveRequestAt(root, id2, nestedPath, "", RequestSpec{Name: "Hook", Method: "POST", URL: "{{BASE_URL}}/hooks"})
	if err != nil || reqPath1 != "collections/billing-api/requests/invoices/webhooks/hook.yaml" {
		t.Fatalf("SaveRequestAt #1 = (%q, %v)", reqPath1, err)
	}
	reqPath2, err := SaveRequestAt(root, id2, nestedPath, "", RequestSpec{Name: "Hook", Method: "GET", URL: "{{BASE_URL}}/hooks"})
	if err != nil || reqPath2 != "collections/billing-api/requests/invoices/webhooks/hook-2.yaml" {
		t.Fatalf("SaveRequestAt #2 = (%q, %v)", reqPath2, err)
	}

	// Empty folder in root collection persists via LoadWorkspace.
	emptyRootFolder, err := CreateFolder(root, "", "", "empty-dir")
	if err != nil || emptyRootFolder != "requests/empty-dir" {
		t.Fatalf("CreateFolder(root empty) = (%q, %v)", emptyRootFolder, err)
	}

	ws, err := LoadWorkspace(root)
	if err != nil {
		t.Fatalf("LoadWorkspace() error = %v", err)
	}
	if len(ws.Collections) != 2 {
		t.Fatalf("loaded %d collections, want 2", len(ws.Collections))
	}
	if len(ws.Collections[0].Folders) != 1 || ws.Collections[0].Folders[0] != "requests/empty-dir" {
		t.Errorf("root collection folders = %+v", ws.Collections[0].Folders)
	}
	if len(ws.Collections[1].Requests) != 2 {
		t.Errorf("billing collection requests = %d, want 2", len(ws.Collections[1].Requests))
	}

	// Rename folder moves nested requests.
	renamedFolder, err := RenameFolder(root, folderPath, "charges")
	if err != nil || renamedFolder != "collections/billing-api/requests/charges" {
		t.Fatalf("RenameFolder() = (%q, %v)", renamedFolder, err)
	}
	if _, err := os.Stat(filepath.Join(root, "collections", "billing-api", "requests", "charges", "webhooks", "hook.yaml")); err != nil {
		t.Errorf("expected nested request inside renamed folder: %v", err)
	}

	// Delete folder removes nested contents, leaving root collection intact.
	if err := DeleteFolder(root, renamedFolder); err != nil {
		t.Fatalf("DeleteFolder() error = %v", err)
	}
	if _, err := os.Stat(filepath.Join(root, "collections", "billing-api", "requests", "charges")); !os.IsNotExist(err) {
		t.Errorf("expected deleted folder to be removed")
	}

	// Delete second collection cleanly.
	if err := DeleteCollectionByID(root, id2); err != nil {
		t.Fatalf("DeleteCollectionByID() error = %v", err)
	}
	wsAfter, err := LoadWorkspace(root)
	if err != nil {
		t.Fatalf("LoadWorkspace() after delete error = %v", err)
	}
	if len(wsAfter.Collections) != 1 || wsAfter.Collections[0].Collection.Name != "Primary API" {
		t.Errorf("collections after deleting sub-collection = %+v", wsAfter.Collections)
	}
}
