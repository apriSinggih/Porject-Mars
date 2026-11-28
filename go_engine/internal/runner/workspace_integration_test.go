package runner

import (
	"io"
	"net/http"
	"net/http/httptest"
	"path/filepath"
	"runtime"
	"strings"
	"testing"

	"mars/go_engine/internal/collection"
)

func TestSampleWorkspaceLoadsPreparesAndExecutes(t *testing.T) {
	_, sourceFile, _, ok := runtime.Caller(0)
	if !ok {
		t.Fatal("could not locate integration test source file")
	}
	workspaceDir := filepath.Join(filepath.Dir(sourceFile), "..", "..", "sample_workspace")
	workspace, err := collection.LoadWorkspace(workspaceDir)
	if err != nil {
		t.Fatalf("LoadWorkspace() error = %v", err)
	}
	if len(workspace.Environments) != 1 || len(workspace.Requests) != 2 {
		t.Fatalf("loaded %d environments and %d requests, want 1 and 2", len(workspace.Environments), len(workspace.Requests))
	}

	requests := make(map[string]collection.WorkspaceRequest, len(workspace.Requests))
	for _, request := range workspace.Requests {
		requests[request.ID] = request
	}
	if requests["login"].RelativePath != "requests/auth/login.yaml" ||
		requests["get-user"].RelativePath != "requests/users/get-user.yaml" {
		t.Fatalf("nested request paths not preserved: %+v", requests)
	}
	environment, ok := workspace.Environments["Local"]
	if !ok {
		t.Fatal("Local environment was not loaded")
	}

	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.Path {
		case "/api/v1/users/1":
			if r.Method != http.MethodGet {
				t.Errorf("user request method = %q, want GET", r.Method)
			}
			if got := r.URL.Query().Get("include"); got != "profile" {
				t.Errorf("include query = %q, want profile", got)
			}
			if got := r.Header.Get("Accept"); got != "application/vnd.sample.user+json" {
				t.Errorf("GET Accept = %q, want request override", got)
			}
			if got := r.Header.Get("X-Collection"); got != "sample-workspace" {
				t.Errorf("GET X-Collection = %q, want collection default", got)
			}
			if got := r.Header.Get("X-Request"); got != "get-user" {
				t.Errorf("GET X-Request = %q, want get-user", got)
			}
			_, _ = io.WriteString(w, `{"id":1}`)
		case "/api/v1/auth/login":
			if r.Method != http.MethodPost {
				t.Errorf("login request method = %q, want POST", r.Method)
			}
			if got := r.Header.Get("Accept"); got != "application/json" {
				t.Errorf("POST Accept = %q, want collection default", got)
			}
			if got := r.Header.Get("Content-Type"); got != "application/json" {
				t.Errorf("POST Content-Type = %q, want application/json", got)
			}
			body, err := io.ReadAll(r.Body)
			if err != nil {
				t.Errorf("read login request body: %v", err)
			}
			if got, want := string(body), `{"username":"sample-user","password":"sample-pass"}`; got != want {
				t.Errorf("login body = %q, want %q", got, want)
			}
			w.WriteHeader(http.StatusCreated)
			_, _ = io.WriteString(w, `{"authenticated":true}`)
		default:
			http.NotFound(w, r)
		}
	}))
	defer server.Close()
	environment.Variables["BASE_URL"] = server.URL

	for _, requestID := range []string{"get-user", "login"} {
		t.Run(requestID, func(t *testing.T) {
			loaded := requests[requestID]
			prepared, variables, err := collection.PrepareRequest(workspace.Collection.Defaults, loaded.RequestSpec, environment)
			if err != nil {
				t.Fatalf("PrepareRequest() error = %v", err)
			}

			if requestID == "get-user" && prepared.Options.Timeout != "1s" {
				t.Errorf("request timeout = %q, want request override 1s", prepared.Options.Timeout)
			}
			if requestID == "login" && prepared.Options.Timeout != "3s" {
				t.Errorf("request timeout = %q, want collection default 3s", prepared.Options.Timeout)
			}

			result, err := New().Execute(prepared, variables)
			if err != nil {
				t.Fatalf("Execute() error = %v", err)
			}
			wantStatus := http.StatusOK
			wantBody := `{"id":1}`
			if requestID == "login" {
				wantStatus = http.StatusCreated
				wantBody = `{"authenticated":true}`
			}
			if result.Status != wantStatus || result.Body != wantBody {
				t.Errorf("response = %d %q, want %d %q", result.Status, result.Body, wantStatus, wantBody)
			}
			if result.TimingMetrics.TTFB <= 0 ||
				result.TimingMetrics.TotalTime < result.TimingMetrics.TTFB ||
				result.TimingMetrics.TotalTime > 10_000 {
				t.Errorf("invalid timing metrics: %+v", result.TimingMetrics)
			}
			if !strings.HasPrefix(variables["BASE_URL"], "http://127.0.0.1:") {
				t.Errorf("BASE_URL = %q, want local httptest URL", variables["BASE_URL"])
			}
		})
	}
}
