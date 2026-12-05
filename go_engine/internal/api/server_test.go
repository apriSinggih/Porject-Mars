package api

import (
	"bytes"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

const testSessionToken = "test-session-token"

func TestHealthAndWorkspaceEndpoints(t *testing.T) {
	workspacePath := createWorkspace(t, "http://example.test")
	server := NewServer(0, workspacePath, testSessionToken)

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
	savedNode := collection.RequestTree[0].Children[0]
	if savedNode.Request == nil || savedNode.Request.URL != "{{BASE_URL}}/items" ||
		len(savedNode.Request.QueryParams) != 1 || savedNode.Request.QueryParams[0].Key != "q" {
		t.Errorf("request node spec = %+v", savedNode.Request)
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

	server := NewServer(0, createWorkspace(t, upstream.URL), testSessionToken)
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
			result.Data.Body != `{"ok":true}` || result.Data.TimingMetrics.TotalTime <= 0 ||
			result.Data.FinalURL != upstream.URL+"/items?q=hello" {
			t.Errorf("execute response = %+v", result)
		}
	}
}

func TestWorkspaceReloadAndStructuredExecuteError(t *testing.T) {
	workspacePath := createWorkspace(t, "http://example.test")
	server := NewServer(0, workspacePath, testSessionToken)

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

func TestAPIRoutesRequireBearerToken(t *testing.T) {
	server := NewServer(0, t.TempDir(), testSessionToken)
	for _, token := range []string{"", "wrong-token"} {
		response := serveWithToken(t, server, http.MethodGet, "/api/workspace", nil, token)
		if response.Code != http.StatusUnauthorized {
			t.Errorf("GET /api/workspace with token %q status = %d, want %d", token, response.Code, http.StatusUnauthorized)
		}
		if got := response.Header().Get("WWW-Authenticate"); got != "Bearer" {
			t.Errorf("WWW-Authenticate = %q, want %q", got, "Bearer")
		}
	}

	healthResponse := serveWithToken(t, server, http.MethodGet, "/health", nil, "")
	if healthResponse.Code != http.StatusOK {
		t.Errorf("unauthenticated GET /health status = %d, want %d", healthResponse.Code, http.StatusOK)
	}
}

func TestStartRequiresSessionToken(t *testing.T) {
	server := NewServer(0, "", "")
	if err := server.Start(); err == nil {
		t.Fatal("Start() error = nil, want missing token error")
	}
}

func TestServerBindsToLoopback(t *testing.T) {
	server := NewServer(0, "", testSessionToken)
	listener, err := server.Listen()
	if err != nil {
		t.Fatalf("Listen() error = %v", err)
	}
	defer listener.Close()

	addr, ok := listener.Addr().(*net.TCPAddr)
	if !ok {
		t.Fatalf("listener address type = %T, want *net.TCPAddr", listener.Addr())
	}
	if addr.Port == 0 {
		t.Fatal("listener port = 0, want OS-assigned ephemeral port")
	}
	host, _, err := net.SplitHostPort(listener.Addr().String())
	if err != nil {
		t.Fatalf("parse listener address %q: %v", listener.Addr(), err)
	}
	if host != "127.0.0.1" {
		t.Fatalf("server host = %q, want 127.0.0.1", host)
	}
}

func TestServeRejectsNonLoopbackListener(t *testing.T) {
	listener := listenerWithAddr{
		addr: &net.TCPAddr{IP: net.IPv4zero, Port: 12345},
	}
	err := NewServer(0, "", testSessionToken).Serve(listener)
	if err == nil || err.Error() != "listener must be bound to 127.0.0.1" {
		t.Fatalf("Serve() error = %v, want non-loopback listener error", err)
	}
}

func TestGenerateSessionToken(t *testing.T) {
	first, err := GenerateSessionToken()
	if err != nil {
		t.Fatalf("GenerateSessionToken() error = %v", err)
	}
	second, err := GenerateSessionToken()
	if err != nil {
		t.Fatalf("GenerateSessionToken() error = %v", err)
	}
	if len(first) != 43 || first == second || strings.ContainsAny(first, "+/=") {
		t.Errorf("generated token is not a unique URL-safe 256-bit token: %q / %q", first, second)
	}
}

func TestSaveRequestAndEnvironmentEndpoints(t *testing.T) {
	workspacePath := createWorkspace(t, "http://example.test")
	server := NewServer(0, workspacePath, testSessionToken)

	// Unauthenticated save must be rejected.
	unauth := serveWithToken(t, server, http.MethodPut, "/api/requests", SaveRequestPayload{
		Path:    "requests/users/get.yaml",
		Request: RequestDTO{Method: "GET", URL: "{{BASE_URL}}/updated"},
	}, "")
	if unauth.Code != http.StatusUnauthorized {
		t.Fatalf("unauthenticated PUT /api/requests status = %d, want 401", unauth.Code)
	}

	// Invalid request spec must return 400 and leave existing file intact.
	invalid := serve(t, server, http.MethodPut, "/api/requests", SaveRequestPayload{
		Path:    "requests/users/get.yaml",
		Request: RequestDTO{Method: "GET", URL: ""},
	})
	if invalid.Code != http.StatusBadRequest {
		t.Fatalf("invalid PUT /api/requests status = %d, want 400", invalid.Code)
	}

	// Valid request save persists to YAML and updates workspace cache.
	saveReq := serve(t, server, http.MethodPut, "/api/requests", SaveRequestPayload{
		Path: "requests/users/get.yaml",
		Request: RequestDTO{
			ID:     "saved-get",
			Name:   "Saved Get Updated",
			Method: "POST",
			URL:    "{{BASE_URL}}/items/new",
			Body:   RequestBodyDTO{Type: "json", Mode: "raw", Raw: `{"ok":true}`},
		},
	})
	if saveReq.Code != http.StatusOK {
		t.Fatalf("PUT /api/requests status = %d: %s", saveReq.Code, saveReq.Body)
	}
	var savedReqResp APIResponse[SaveRequestResponse]
	if err := json.Unmarshal(saveReq.Body.Bytes(), &savedReqResp); err != nil {
		t.Fatalf("decode save request response: %v", err)
	}
	if !savedReqResp.Success || savedReqResp.Data == nil || savedReqResp.Data.Path != "requests/users/get.yaml" {
		t.Fatalf("save request response = %+v", savedReqResp)
	}
	updatedNode := savedReqResp.Data.Workspace.Collections[0].RequestTree[0].Children[0]
	if updatedNode.Name != "Saved Get Updated" || updatedNode.Method != "POST" || updatedNode.Request == nil || updatedNode.Request.URL != "{{BASE_URL}}/items/new" {
		t.Errorf("updated node = %+v", updatedNode)
	}

	// Fetch environment with variables.
	getEnv := serve(t, server, http.MethodGet, "/api/environments/local", nil)
	if getEnv.Code != http.StatusOK {
		t.Fatalf("GET /api/environments/local status = %d: %s", getEnv.Code, getEnv.Body)
	}
	var envResp APIResponse[EnvironmentDTO]
	if err := json.Unmarshal(getEnv.Body.Bytes(), &envResp); err != nil {
		t.Fatalf("decode get environment response: %v", err)
	}
	if envResp.Data == nil || envResp.Data.Variables["BASE_URL"] != "http://example.test" {
		t.Fatalf("environment response = %+v", envResp)
	}

	// Update existing environment atomically.
	saveEnv := serve(t, server, http.MethodPut, "/api/environments", SaveEnvironmentPayload{
		Name: "local",
		Variables: map[string]string{
			"BASE_URL": "http://127.0.0.1:9090",
			"QUERY":    "updated",
		},
	})
	if saveEnv.Code != http.StatusOK {
		t.Fatalf("PUT /api/environments status = %d: %s", saveEnv.Code, saveEnv.Body)
	}
	var savedEnvResp APIResponse[SaveEnvironmentResponse]
	if err := json.Unmarshal(saveEnv.Body.Bytes(), &savedEnvResp); err != nil {
		t.Fatalf("decode save environment response: %v", err)
	}
	if savedEnvResp.Data == nil || savedEnvResp.Data.Path != "environments/local.yaml" ||
		savedEnvResp.Data.Environment.Variables["BASE_URL"] != "http://127.0.0.1:9090" {
		t.Fatalf("save environment response = %+v", savedEnvResp)
	}
}

func TestCollectionAndRequestDeleteEndpoints(t *testing.T) {
	workspacePath := createWorkspace(t, "http://example.test")
	server := NewServer(0, workspacePath, testSessionToken)

	// Unauthenticated collection save & delete must be rejected.
	if res := serveWithToken(t, server, http.MethodPut, "/api/collection", SaveCollectionPayload{Name: "X"}, ""); res.Code != http.StatusUnauthorized {
		t.Fatalf("unauthenticated PUT /api/collection status = %d, want 401", res.Code)
	}
	if res := serveWithToken(t, server, http.MethodDelete, "/api/requests?path=requests/users/get.yaml", nil, ""); res.Code != http.StatusUnauthorized {
		t.Fatalf("unauthenticated DELETE /api/requests status = %d, want 401", res.Code)
	}

	// Update / rename collection via PUT /api/collection.
	updateCol := serve(t, server, http.MethodPut, "/api/collection", SaveCollectionPayload{
		Name:        "Renamed Collection",
		Description: "Updated API notes",
	})
	if updateCol.Code != http.StatusOK {
		t.Fatalf("PUT /api/collection status = %d: %s", updateCol.Code, updateCol.Body)
	}
	var saveColResp APIResponse[SaveCollectionResponse]
	if err := json.Unmarshal(updateCol.Body.Bytes(), &saveColResp); err != nil {
		t.Fatalf("decode save collection response: %v", err)
	}
	if len(saveColResp.Data.Workspace.Collections) != 1 ||
		saveColResp.Data.Workspace.Collections[0].Name != "Renamed Collection" ||
		saveColResp.Data.Workspace.Collections[0].Description != "Updated API notes" {
		t.Fatalf("unexpected collection after PUT: %+v", saveColResp.Data.Workspace.Collections)
	}

	// Path traversal on DELETE /api/requests must return 400.
	traversalDel := serve(t, server, http.MethodDelete, "/api/requests?path=requests/../../collection.yaml", nil)
	if traversalDel.Code != http.StatusBadRequest {
		t.Fatalf("traversal DELETE /api/requests status = %d, want 400", traversalDel.Code)
	}

	// Missing request must return 404.
	missingDel := serve(t, server, http.MethodDelete, "/api/requests?path=requests/users/missing.yaml", nil)
	if missingDel.Code != http.StatusNotFound {
		t.Fatalf("missing DELETE /api/requests status = %d, want 404", missingDel.Code)
	}

	// Valid DELETE /api/requests removes request from workspace tree.
	delReq := serve(t, server, http.MethodDelete, "/api/requests?path=requests/users/get.yaml", nil)
	if delReq.Code != http.StatusOK {
		t.Fatalf("DELETE /api/requests status = %d: %s", delReq.Code, delReq.Body)
	}
	var delReqResp APIResponse[DeleteRequestResponse]
	if err := json.Unmarshal(delReq.Body.Bytes(), &delReqResp); err != nil {
		t.Fatalf("decode delete request response: %v", err)
	}
	if len(delReqResp.Data.Workspace.Collections[0].RequestTree) != 1 ||
		len(delReqResp.Data.Workspace.Collections[0].RequestTree[0].Children) != 0 {
		t.Fatalf("expected empty users folder after deleting request, got %+v", delReqResp.Data.Workspace.Collections[0].RequestTree)
	}

	// DELETE /api/collection removes collection & requests cleanly.
	delCol := serve(t, server, http.MethodDelete, "/api/collection", nil)
	if delCol.Code != http.StatusOK {
		t.Fatalf("DELETE /api/collection status = %d: %s", delCol.Code, delCol.Body)
	}
	wsAfter := serve(t, server, http.MethodGet, "/api/workspace", nil)
	if wsAfter.Code != http.StatusOK {
		t.Fatalf("GET /api/workspace after collection delete status = %d: %s", wsAfter.Code, wsAfter.Body)
	}
	var wsResp APIResponse[WorkspaceDTO]
	if err := json.Unmarshal(wsAfter.Body.Bytes(), &wsResp); err != nil {
		t.Fatalf("decode workspace after delete: %v", err)
	}
	if len(wsResp.Data.Collections) != 0 {
		t.Fatalf("expected 0 collections after delete, got %+v", wsResp.Data.Collections)
	}
}

func TestMultiCollectionFolderAndRequestCRUD(t *testing.T) {
	workspacePath := createWorkspace(t, "http://example.test")
	server := NewServer(0, workspacePath, testSessionToken)

	// 1. Create a second collection via POST /api/collections.
	createCol := serve(t, server, http.MethodPost, "/api/collections", CreateCollectionPayload{
		Name:        "Payments Service",
		Description: "Stripe & billing endpoints",
	})
	if createCol.Code != http.StatusOK {
		t.Fatalf("POST /api/collections status = %d: %s", createCol.Code, createCol.Body)
	}
	var createColResp APIResponse[CreateCollectionResponse]
	if err := json.Unmarshal(createCol.Body.Bytes(), &createColResp); err != nil {
		t.Fatalf("decode create collection response: %v", err)
	}
	subColID := createColResp.Data.CollectionID
	if subColID != "payments-service" || len(createColResp.Data.Workspace.Collections) != 2 {
		t.Fatalf("create collection resp = %+v", createColResp.Data)
	}

	// 2. Rename / edit second collection via PUT /api/collection with id.
	editSubCol := serve(t, server, http.MethodPut, "/api/collection", SaveCollectionPayload{
		ID:          subColID,
		Name:        "Billing Core",
		Description: "Updated billing desc",
	})
	if editSubCol.Code != http.StatusOK {
		t.Fatalf("PUT /api/collection with id status = %d: %s", editSubCol.Code, editSubCol.Body)
	}

	// 3. Create folder inside second collection.
	createFolder := serve(t, server, http.MethodPost, "/api/folders", CreateFolderPayload{
		CollectionID: subColID,
		Name:         "invoices",
	})
	if createFolder.Code != http.StatusOK {
		t.Fatalf("POST /api/folders status = %d: %s", createFolder.Code, createFolder.Body)
	}
	var createFolderResp APIResponse[CreateFolderResponse]
	if err := json.Unmarshal(createFolder.Body.Bytes(), &createFolderResp); err != nil {
		t.Fatalf("decode create folder resp: %v", err)
	}
	folderPath := createFolderResp.Data.Path
	if folderPath != "collections/payments-service/requests/invoices" {
		t.Fatalf("folderPath = %q", folderPath)
	}

	// 4. Save a new request directly inside that folder via collection_id & folder_path.
	createReq := serve(t, server, http.MethodPut, "/api/requests", SaveRequestPayload{
		CollectionID: subColID,
		FolderPath:   folderPath,
		Request: RequestDTO{
			Name:   "Create Invoice",
			Method: "POST",
			URL:    "{{BASE_URL}}/invoices",
		},
	})
	if createReq.Code != http.StatusOK {
		t.Fatalf("PUT /api/requests in folder status = %d: %s", createReq.Code, createReq.Body)
	}

	// 5. Rename folder via PUT /api/folders.
	renameFolder := serve(t, server, http.MethodPut, "/api/folders", RenameFolderPayload{
		Path:    folderPath,
		NewName: "ledger",
	})
	if renameFolder.Code != http.StatusOK {
		t.Fatalf("PUT /api/folders status = %d: %s", renameFolder.Code, renameFolder.Body)
	}
	var renameFolderResp APIResponse[RenameFolderResponse]
	if err := json.Unmarshal(renameFolder.Body.Bytes(), &renameFolderResp); err != nil {
		t.Fatalf("decode rename folder resp: %v", err)
	}
	newFolderPath := renameFolderResp.Data.Path
	if newFolderPath != "collections/payments-service/requests/ledger" {
		t.Fatalf("renamed folderPath = %q", newFolderPath)
	}

	// 6. Delete folder via DELETE /api/folders?path=...
	delFolder := serve(t, server, http.MethodDelete, "/api/folders?path="+newFolderPath, nil)
	if delFolder.Code != http.StatusOK {
		t.Fatalf("DELETE /api/folders status = %d: %s", delFolder.Code, delFolder.Body)
	}

	// 7. Delete second collection via DELETE /api/collection?id=...
	delSubCol := serve(t, server, http.MethodDelete, "/api/collection?id="+subColID, nil)
	if delSubCol.Code != http.StatusOK {
		t.Fatalf("DELETE /api/collection?id status = %d: %s", delSubCol.Code, delSubCol.Body)
	}
	var delSubColResp APIResponse[DeleteCollectionResponse]
	if err := json.Unmarshal(delSubCol.Body.Bytes(), &delSubColResp); err != nil {
		t.Fatalf("decode delete sub-collection resp: %v", err)
	}
	if len(delSubColResp.Data.Workspace.Collections) != 1 {
		t.Fatalf("expected 1 remaining collection, got %d", len(delSubColResp.Data.Workspace.Collections))
	}
}

func TestExecuteClassifiesNetworkAndTargetHTTPErrorsSeparately(t *testing.T) {
	// Target server returning HTTP 404 and 500 must come back as normal HTTP responses (success=true).
	upstream := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/missing" {
			http.Error(w, `{"detail":"not found"}`, http.StatusNotFound)
			return
		}
		http.Error(w, `{"detail":"server boom"}`, http.StatusInternalServerError)
	}))
	defer upstream.Close()

	server := NewServer(0, createWorkspace(t, upstream.URL), testSessionToken)

	for _, tc := range []struct {
		path       string
		wantStatus int
	}{
		{path: "/missing", wantStatus: http.StatusNotFound},
		{path: "/boom", wantStatus: http.StatusInternalServerError},
	} {
		resp := serve(t, server, http.MethodPost, "/api/execute", ExecuteRequest{
			Request: &RequestDTO{Method: http.MethodGet, URL: upstream.URL + tc.path},
		})
		if resp.Code != http.StatusOK {
			t.Fatalf("POST /api/execute (%s) HTTP status = %d, want 200", tc.path, resp.Code)
		}
		var wrapper ResponseWrapper
		if err := json.Unmarshal(resp.Body.Bytes(), &wrapper); err != nil {
			t.Fatalf("decode response: %v", err)
		}
		if !wrapper.Success || wrapper.Data == nil || wrapper.Data.Status != tc.wantStatus {
			t.Errorf("target %s response = %+v, want success=true status=%d", tc.path, wrapper, tc.wantStatus)
		}
	}

	// Invalid URL must be classified as 400 invalid_url.
	invalidURL := serve(t, server, http.MethodPost, "/api/execute", ExecuteRequest{
		Request: &RequestDTO{Method: http.MethodGet, URL: "not-a-valid-url"},
	})
	if invalidURL.Code != http.StatusBadRequest {
		t.Fatalf("invalid URL status = %d, want 400", invalidURL.Code)
	}
	var invalidWrapper ResponseWrapper
	if err := json.Unmarshal(invalidURL.Body.Bytes(), &invalidWrapper); err != nil {
		t.Fatalf("decode invalid URL error: %v", err)
	}
	if invalidWrapper.Success || invalidWrapper.Error == nil || invalidWrapper.Error.Code != "invalid_url" {
		t.Errorf("invalid URL error = %+v, want code=invalid_url", invalidWrapper)
	}

	// Invalid timeout must be classified as 400 invalid_timeout.
	invalidTimeout := serve(t, server, http.MethodPost, "/api/execute", ExecuteRequest{
		Request: &RequestDTO{
			Method:  http.MethodGet,
			URL:     upstream.URL,
			Options: ExecutionOptionsDTO{Timeout: "abc"},
		},
	})
	if invalidTimeout.Code != http.StatusBadRequest {
		t.Fatalf("invalid timeout status = %d, want 400", invalidTimeout.Code)
	}
	var timeoutWrapper ResponseWrapper
	if err := json.Unmarshal(invalidTimeout.Body.Bytes(), &timeoutWrapper); err != nil {
		t.Fatalf("decode invalid timeout error: %v", err)
	}
	if timeoutWrapper.Success || timeoutWrapper.Error == nil || timeoutWrapper.Error.Code != "invalid_timeout" {
		t.Errorf("invalid timeout error = %+v, want code=invalid_timeout", timeoutWrapper)
	}
}

type listenerWithAddr struct {
	addr net.Addr
}

func (l listenerWithAddr) Accept() (net.Conn, error) {
	return nil, errors.New("unexpected Accept")
}

func (listenerWithAddr) Close() error {
	return nil
}

func (l listenerWithAddr) Addr() net.Addr {
	return l.addr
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
	return serveWithToken(t, server, method, target, payload, testSessionToken)
}

func serveWithToken(t *testing.T, server *Server, method, target string, payload any, token string) *httptest.ResponseRecorder {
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
	if token != "" {
		request.Header.Set("Authorization", "Bearer "+token)
	}
	response := httptest.NewRecorder()
	server.httpServer.Handler.ServeHTTP(response, request)
	return response
}
