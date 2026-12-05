package api

import (
	"context"
	"crypto/rand"
	"crypto/subtle"
	"crypto/x509"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log"
	"net"
	"net/http"
	"net/url"
	"os"
	"path"
	"sort"
	"strings"
	"sync"
	"syscall"
	"time"

	"mars/go_engine/internal/collection"
	"mars/go_engine/internal/runner"
)

var Version = "dev"

// Server exposes the local HTTP IPC interface bound strictly to 127.0.0.1.
type Server struct {
	addr            string
	workspace       string
	token           string
	httpServer      *http.Server
	runner          *runner.Runner
	workspaceMu     sync.RWMutex
	loadedWorkspace *collection.Workspace
}

// NewServer creates a local HTTP server bound to 127.0.0.1 on the given port.
func NewServer(port int, workspace, token string) *Server {
	s := &Server{
		addr:      fmt.Sprintf("127.0.0.1:%d", port),
		workspace: workspace,
		token:     strings.TrimSpace(token),
		runner:    runner.New(),
	}

	mux := http.NewServeMux()
	mux.HandleFunc("GET /health", s.handleHealth)
	apiMux := http.NewServeMux()
	apiMux.HandleFunc("GET /api/workspace", s.handleWorkspace)
	apiMux.HandleFunc("POST /api/execute", s.handleExecute)
	apiMux.HandleFunc("POST /api/workspace/reload", s.handleWorkspaceReload)
	apiMux.HandleFunc("POST /api/collections", s.handleCreateCollection)
	apiMux.HandleFunc("PUT /api/collection", s.handleSaveCollection)
	apiMux.HandleFunc("DELETE /api/collection", s.handleDeleteCollection)
	apiMux.HandleFunc("POST /api/folders", s.handleCreateFolder)
	apiMux.HandleFunc("PUT /api/folders", s.handleRenameFolder)
	apiMux.HandleFunc("DELETE /api/folders", s.handleDeleteFolder)
	apiMux.HandleFunc("PUT /api/requests", s.handleSaveRequest)
	apiMux.HandleFunc("DELETE /api/requests", s.handleDeleteRequest)
	apiMux.HandleFunc("GET /api/environments/{name}", s.handleGetEnvironment)
	apiMux.HandleFunc("PUT /api/environments", s.handleSaveEnvironment)
	mux.Handle("/api/", s.authenticate(apiMux))

	s.httpServer = &http.Server{
		Addr:              s.addr,
		Handler:           mux,
		ReadHeaderTimeout: 5 * time.Second,
	}

	return s
}

// Start binds to 127.0.0.1 and begins serving requests.
func (s *Server) Start() error {
	ln, err := s.Listen()
	if err != nil {
		return err
	}
	return s.Serve(ln)
}

// Listen creates the loopback listener without starting the HTTP server.
func (s *Server) Listen() (net.Listener, error) {
	if len(strings.Fields(s.token)) != 1 {
		return nil, fmt.Errorf("session token is required and must not contain whitespace")
	}
	return net.Listen("tcp", s.addr)
}

// Serve serves HTTP requests using listener.
func (s *Server) Serve(listener net.Listener) error {
	if listener == nil {
		return fmt.Errorf("listener is required")
	}
	if len(strings.Fields(s.token)) != 1 {
		_ = listener.Close()
		return fmt.Errorf("session token is required and must not contain whitespace")
	}
	addr, ok := listener.Addr().(*net.TCPAddr)
	if !ok || !addr.IP.Equal(net.IPv4(127, 0, 0, 1)) {
		_ = listener.Close()
		return fmt.Errorf("listener must be bound to 127.0.0.1")
	}
	log.Printf("listening on http://%s", listener.Addr().String())
	return s.httpServer.Serve(listener)
}

// GenerateSessionToken returns a cryptographically random URL-safe token.
func GenerateSessionToken() (string, error) {
	random := make([]byte, 32)
	if _, err := rand.Read(random); err != nil {
		return "", fmt.Errorf("generate session token: %w", err)
	}
	return base64.RawURLEncoding.EncodeToString(random), nil
}

// Shutdown gracefully stops the HTTP server.
func (s *Server) Shutdown(ctx context.Context) error {
	return s.httpServer.Shutdown(ctx)
}

func (s *Server) authenticate(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		fields := strings.Fields(r.Header.Get("Authorization"))
		if len(fields) != 2 || !strings.EqualFold(fields[0], "Bearer") ||
			subtle.ConstantTimeCompare([]byte(fields[1]), []byte(s.token)) != 1 {
			w.Header().Set("WWW-Authenticate", "Bearer")
			writeError(w, http.StatusUnauthorized, "unauthorized", "missing or invalid bearer token")
			return
		}
		next.ServeHTTP(w, r)
	})
}

func (s *Server) handleHealth(w http.ResponseWriter, _ *http.Request) {
	writeJSON(w, http.StatusOK, HealthResponse{
		Status:    "ok",
		Version:   Version,
		Workspace: s.workspace,
	})
}

func (s *Server) handleWorkspace(w http.ResponseWriter, _ *http.Request) {
	workspace, err := s.getWorkspace()
	if err != nil {
		writeError(w, http.StatusServiceUnavailable, "workspace_unavailable", err.Error())
		return
	}
	writeJSON(w, http.StatusOK, APIResponse[WorkspaceDTO]{
		Success: true,
		Data:    workspaceDTO(workspace),
	})
}

func (s *Server) handleWorkspaceReload(w http.ResponseWriter, _ *http.Request) {
	workspace, err := s.loadWorkspace()
	if err != nil {
		writeError(w, http.StatusServiceUnavailable, "workspace_reload_failed", err.Error())
		return
	}
	s.workspaceMu.Lock()
	s.loadedWorkspace = workspace
	s.workspaceMu.Unlock()

	writeJSON(w, http.StatusOK, APIResponse[WorkspaceDTO]{
		Success: true,
		Data:    workspaceDTO(workspace),
	})
}

func (s *Server) handleSaveRequest(w http.ResponseWriter, r *http.Request) {
	var payload SaveRequestPayload
	if err := decodeJSON(w, r, &payload); err != nil {
		writeError(w, http.StatusBadRequest, "invalid_json", err.Error())
		return
	}

	if strings.TrimSpace(s.workspace) == "" {
		writeError(w, http.StatusServiceUnavailable, "workspace_unavailable", "workspace path is not configured")
		return
	}

	spec := payload.Request.ToCollectionRequestSpec()
	if err := collection.ValidateRequestSpec(&spec); err != nil {
		writeError(w, http.StatusBadRequest, "invalid_request_spec", err.Error())
		return
	}

	s.workspaceMu.Lock()
	defer s.workspaceMu.Unlock()

	savedPath, err := collection.SaveRequestAt(s.workspace, payload.CollectionID, payload.FolderPath, payload.Path, spec)
	if err != nil {
		writeError(w, http.StatusBadRequest, "save_request_failed", err.Error())
		return
	}

	workspace, err := s.loadWorkspace()
	if err != nil {
		writeError(w, http.StatusInternalServerError, "workspace_reload_failed", err.Error())
		return
	}
	s.loadedWorkspace = workspace

	writeJSON(w, http.StatusOK, APIResponse[SaveRequestResponse]{
		Success: true,
		Data: &SaveRequestResponse{
			Path:      savedPath,
			Workspace: *workspaceDTO(workspace),
		},
	})
}

func (s *Server) handleCreateCollection(w http.ResponseWriter, r *http.Request) {
	var payload CreateCollectionPayload
	if err := decodeJSON(w, r, &payload); err != nil {
		writeError(w, http.StatusBadRequest, "invalid_json", err.Error())
		return
	}
	if strings.TrimSpace(s.workspace) == "" {
		writeError(w, http.StatusServiceUnavailable, "workspace_unavailable", "workspace path is not configured")
		return
	}

	col := collection.Collection{
		SchemaVersion: payload.SchemaVersion,
		Name:          payload.Name,
		Description:   payload.Description,
	}
	if err := collection.ValidateCollection(&col); err != nil {
		writeError(w, http.StatusBadRequest, "invalid_collection", err.Error())
		return
	}

	s.workspaceMu.Lock()
	defer s.workspaceMu.Unlock()

	collectionID, err := collection.CreateCollection(s.workspace, col)
	if err != nil {
		writeError(w, http.StatusBadRequest, "create_collection_failed", err.Error())
		return
	}

	workspace, err := s.loadWorkspace()
	if err != nil {
		writeError(w, http.StatusInternalServerError, "workspace_reload_failed", err.Error())
		return
	}
	s.loadedWorkspace = workspace

	writeJSON(w, http.StatusOK, APIResponse[CreateCollectionResponse]{
		Success: true,
		Data: &CreateCollectionResponse{
			CollectionID: collectionID,
			Workspace:    *workspaceDTO(workspace),
		},
	})
}

func (s *Server) handleSaveCollection(w http.ResponseWriter, r *http.Request) {
	var payload SaveCollectionPayload
	if err := decodeJSON(w, r, &payload); err != nil {
		writeError(w, http.StatusBadRequest, "invalid_json", err.Error())
		return
	}

	if strings.TrimSpace(s.workspace) == "" {
		writeError(w, http.StatusServiceUnavailable, "workspace_unavailable", "workspace path is not configured")
		return
	}

	col := collection.Collection{
		SchemaVersion: payload.SchemaVersion,
		Name:          payload.Name,
		Description:   payload.Description,
	}
	if err := collection.ValidateCollection(&col); err != nil {
		writeError(w, http.StatusBadRequest, "invalid_collection", err.Error())
		return
	}

	s.workspaceMu.Lock()
	defer s.workspaceMu.Unlock()

	if err := collection.SaveCollectionByID(s.workspace, payload.ID, collection.Collection{
		SchemaVersion: payload.SchemaVersion,
		Name:          payload.Name,
		Description:   payload.Description,
	}); err != nil {
		writeError(w, http.StatusBadRequest, "save_collection_failed", err.Error())
		return
	}

	workspace, err := s.loadWorkspace()
	if err != nil {
		writeError(w, http.StatusInternalServerError, "workspace_reload_failed", err.Error())
		return
	}
	s.loadedWorkspace = workspace

	writeJSON(w, http.StatusOK, APIResponse[SaveCollectionResponse]{
		Success: true,
		Data: &SaveCollectionResponse{
			Workspace: *workspaceDTO(workspace),
		},
	})
}

func (s *Server) handleDeleteCollection(w http.ResponseWriter, r *http.Request) {
	if strings.TrimSpace(s.workspace) == "" {
		writeError(w, http.StatusServiceUnavailable, "workspace_unavailable", "workspace path is not configured")
		return
	}

	id := strings.TrimSpace(r.URL.Query().Get("id"))

	s.workspaceMu.Lock()
	defer s.workspaceMu.Unlock()

	if err := collection.DeleteCollectionByID(s.workspace, id); err != nil {
		if errors.Is(err, os.ErrNotExist) {
			writeError(w, http.StatusNotFound, "collection_not_found", err.Error())
			return
		}
		writeError(w, http.StatusBadRequest, "delete_collection_failed", err.Error())
		return
	}

	workspace, err := s.loadWorkspace()
	if err != nil {
		writeError(w, http.StatusInternalServerError, "workspace_reload_failed", err.Error())
		return
	}
	s.loadedWorkspace = workspace

	writeJSON(w, http.StatusOK, APIResponse[DeleteCollectionResponse]{
		Success: true,
		Data: &DeleteCollectionResponse{
			Workspace: *workspaceDTO(workspace),
		},
	})
}

func (s *Server) handleCreateFolder(w http.ResponseWriter, r *http.Request) {
	var payload CreateFolderPayload
	if err := decodeJSON(w, r, &payload); err != nil {
		writeError(w, http.StatusBadRequest, "invalid_json", err.Error())
		return
	}
	if strings.TrimSpace(s.workspace) == "" {
		writeError(w, http.StatusServiceUnavailable, "workspace_unavailable", "workspace path is not configured")
		return
	}

	s.workspaceMu.Lock()
	defer s.workspaceMu.Unlock()

	folderPath, err := collection.CreateFolder(s.workspace, payload.CollectionID, payload.ParentPath, payload.Name)
	if err != nil {
		writeError(w, http.StatusBadRequest, "create_folder_failed", err.Error())
		return
	}

	workspace, err := s.loadWorkspace()
	if err != nil {
		writeError(w, http.StatusInternalServerError, "workspace_reload_failed", err.Error())
		return
	}
	s.loadedWorkspace = workspace

	writeJSON(w, http.StatusOK, APIResponse[CreateFolderResponse]{
		Success: true,
		Data: &CreateFolderResponse{
			Path:      folderPath,
			Workspace: *workspaceDTO(workspace),
		},
	})
}

func (s *Server) handleRenameFolder(w http.ResponseWriter, r *http.Request) {
	var payload RenameFolderPayload
	if err := decodeJSON(w, r, &payload); err != nil {
		writeError(w, http.StatusBadRequest, "invalid_json", err.Error())
		return
	}
	if strings.TrimSpace(s.workspace) == "" {
		writeError(w, http.StatusServiceUnavailable, "workspace_unavailable", "workspace path is not configured")
		return
	}

	s.workspaceMu.Lock()
	defer s.workspaceMu.Unlock()

	newPath, err := collection.RenameFolder(s.workspace, payload.Path, payload.NewName)
	if err != nil {
		if errors.Is(err, os.ErrNotExist) {
			writeError(w, http.StatusNotFound, "folder_not_found", err.Error())
			return
		}
		writeError(w, http.StatusBadRequest, "rename_folder_failed", err.Error())
		return
	}

	workspace, err := s.loadWorkspace()
	if err != nil {
		writeError(w, http.StatusInternalServerError, "workspace_reload_failed", err.Error())
		return
	}
	s.loadedWorkspace = workspace

	writeJSON(w, http.StatusOK, APIResponse[RenameFolderResponse]{
		Success: true,
		Data: &RenameFolderResponse{
			OldPath:   payload.Path,
			Path:      newPath,
			Workspace: *workspaceDTO(workspace),
		},
	})
}

func (s *Server) handleDeleteFolder(w http.ResponseWriter, r *http.Request) {
	folderPath := strings.TrimSpace(r.URL.Query().Get("path"))
	if folderPath == "" {
		writeError(w, http.StatusBadRequest, "invalid_folder_path", "folder path is required")
		return
	}
	if strings.TrimSpace(s.workspace) == "" {
		writeError(w, http.StatusServiceUnavailable, "workspace_unavailable", "workspace path is not configured")
		return
	}

	s.workspaceMu.Lock()
	defer s.workspaceMu.Unlock()

	if err := collection.DeleteFolder(s.workspace, folderPath); err != nil {
		if errors.Is(err, os.ErrNotExist) {
			writeError(w, http.StatusNotFound, "folder_not_found", err.Error())
			return
		}
		writeError(w, http.StatusBadRequest, "delete_folder_failed", err.Error())
		return
	}

	workspace, err := s.loadWorkspace()
	if err != nil {
		writeError(w, http.StatusInternalServerError, "workspace_reload_failed", err.Error())
		return
	}
	s.loadedWorkspace = workspace

	writeJSON(w, http.StatusOK, APIResponse[DeleteFolderResponse]{
		Success: true,
		Data: &DeleteFolderResponse{
			Path:      folderPath,
			Workspace: *workspaceDTO(workspace),
		},
	})
}

func (s *Server) handleDeleteRequest(w http.ResponseWriter, r *http.Request) {
	reqPath := strings.TrimSpace(r.URL.Query().Get("path"))
	if reqPath == "" {
		writeError(w, http.StatusBadRequest, "invalid_request_path", "request path is required")
		return
	}

	if strings.TrimSpace(s.workspace) == "" {
		writeError(w, http.StatusServiceUnavailable, "workspace_unavailable", "workspace path is not configured")
		return
	}

	s.workspaceMu.Lock()
	defer s.workspaceMu.Unlock()

	if err := collection.DeleteRequest(s.workspace, reqPath); err != nil {
		if errors.Is(err, os.ErrNotExist) {
			writeError(w, http.StatusNotFound, "request_not_found", err.Error())
			return
		}
		writeError(w, http.StatusBadRequest, "delete_request_failed", err.Error())
		return
	}

	workspace, err := s.loadWorkspace()
	if err != nil {
		writeError(w, http.StatusInternalServerError, "workspace_reload_failed", err.Error())
		return
	}
	s.loadedWorkspace = workspace

	writeJSON(w, http.StatusOK, APIResponse[DeleteRequestResponse]{
		Success: true,
		Data: &DeleteRequestResponse{
			Path:      reqPath,
			Workspace: *workspaceDTO(workspace),
		},
	})
}

func (s *Server) handleGetEnvironment(w http.ResponseWriter, r *http.Request) {
	name := strings.TrimSpace(r.PathValue("name"))
	if name == "" {
		writeError(w, http.StatusBadRequest, "invalid_environment", "environment name is required")
		return
	}

	workspace, err := s.getWorkspace()
	if err != nil {
		writeError(w, http.StatusServiceUnavailable, "workspace_unavailable", err.Error())
		return
	}

	env, ok := workspace.Environments[name]
	if !ok {
		writeError(w, http.StatusNotFound, "environment_not_found", fmt.Sprintf("environment %q was not found", name))
		return
	}

	vars := make(map[string]string, len(env.Variables))
	for k, v := range env.Variables {
		vars[k] = v
	}

	writeJSON(w, http.StatusOK, APIResponse[EnvironmentDTO]{
		Success: true,
		Data: &EnvironmentDTO{
			Name:          env.Name,
			SchemaVersion: env.SchemaVersion,
			Variables:     vars,
		},
	})
}

func (s *Server) handleSaveEnvironment(w http.ResponseWriter, r *http.Request) {
	var payload SaveEnvironmentPayload
	if err := decodeJSON(w, r, &payload); err != nil {
		writeError(w, http.StatusBadRequest, "invalid_json", err.Error())
		return
	}

	if strings.TrimSpace(s.workspace) == "" {
		writeError(w, http.StatusServiceUnavailable, "workspace_unavailable", "workspace path is not configured")
		return
	}

	env := collection.Environment{
		SchemaVersion: payload.SchemaVersion,
		Name:          payload.Name,
		Variables:     payload.Variables,
	}
	if err := collection.ValidateEnvironment(&env); err != nil {
		writeError(w, http.StatusBadRequest, "invalid_environment", err.Error())
		return
	}

	s.workspaceMu.Lock()
	defer s.workspaceMu.Unlock()

	if s.loadedWorkspace == nil {
		loaded, err := s.loadWorkspace()
		if err != nil {
			writeError(w, http.StatusServiceUnavailable, "workspace_unavailable", err.Error())
			return
		}
		s.loadedWorkspace = loaded
	}

	existingPath := s.loadedWorkspace.EnvironmentFiles[env.Name]
	savedPath, err := collection.SaveEnvironment(s.workspace, existingPath, env)
	if err != nil {
		writeError(w, http.StatusBadRequest, "save_environment_failed", err.Error())
		return
	}

	workspace, err := s.loadWorkspace()
	if err != nil {
		writeError(w, http.StatusInternalServerError, "workspace_reload_failed", err.Error())
		return
	}
	s.loadedWorkspace = workspace

	savedEnv := workspace.Environments[env.Name]
	vars := make(map[string]string, len(savedEnv.Variables))
	for k, v := range savedEnv.Variables {
		vars[k] = v
	}

	writeJSON(w, http.StatusOK, APIResponse[SaveEnvironmentResponse]{
		Success: true,
		Data: &SaveEnvironmentResponse{
			Path: savedPath,
			Environment: EnvironmentDTO{
				Name:          savedEnv.Name,
				SchemaVersion: savedEnv.SchemaVersion,
				Variables:     vars,
			},
			Workspace: *workspaceDTO(workspace),
		},
	})
}

func (s *Server) handleExecute(w http.ResponseWriter, r *http.Request) {
	var payload ExecuteRequest
	if err := decodeJSON(w, r, &payload); err != nil {
		writeError(w, http.StatusBadRequest, "invalid_json", err.Error())
		return
	}
	if err := payload.Validate(); err != nil {
		writeError(w, http.StatusBadRequest, "invalid_execute_request", err.Error())
		return
	}

	workspace, err := s.getWorkspace()
	if err != nil {
		writeError(w, http.StatusServiceUnavailable, "workspace_unavailable", err.Error())
		return
	}

	var spec collection.RequestSpec
	defaults := workspace.Collection.Defaults
	if payload.Request != nil {
		spec = payload.Request.ToCollectionRequestSpec()
	} else {
		spec, defaults, err = findRequestAndDefaults(workspace, strings.TrimSpace(payload.RequestID))
		if err != nil {
			writeError(w, http.StatusNotFound, "request_not_found", err.Error())
			return
		}
	}

	var environment collection.Environment
	if name := strings.TrimSpace(payload.Environment); name != "" {
		var ok bool
		environment, ok = workspace.Environments[name]
		if !ok {
			writeError(w, http.StatusBadRequest, "environment_not_found", fmt.Sprintf("environment %q was not found", name))
			return
		}
	}

	prepared, variables, err := collection.PrepareRequest(defaults, spec, environment)
	if err != nil {
		writeError(w, http.StatusBadRequest, "request_preparation_failed", err.Error())
		return
	}
	result, err := s.runner.Execute(prepared, variables)
	if err != nil {
		status, code, message := classifyExecutionError(err)
		writeError(w, status, code, message)
		return
	}

	data := ResponseFromResult(*result)
	writeJSON(w, http.StatusOK, ResponseWrapper{
		Success: true,
		Data:    &data,
	})
}

func (s *Server) getWorkspace() (*collection.Workspace, error) {
	s.workspaceMu.RLock()
	workspace := s.loadedWorkspace
	s.workspaceMu.RUnlock()
	if workspace != nil {
		return workspace, nil
	}

	s.workspaceMu.Lock()
	defer s.workspaceMu.Unlock()
	if s.loadedWorkspace == nil {
		loaded, err := s.loadWorkspace()
		if err != nil {
			return nil, err
		}
		s.loadedWorkspace = loaded
	}
	return s.loadedWorkspace, nil
}

func (s *Server) loadWorkspace() (*collection.Workspace, error) {
	if strings.TrimSpace(s.workspace) == "" {
		return nil, fmt.Errorf("workspace path is not configured")
	}
	workspace, err := collection.LoadWorkspace(s.workspace)
	if err != nil {
		return nil, err
	}
	return workspace, nil
}

func findRequestAndDefaults(workspace *collection.Workspace, id string) (collection.RequestSpec, collection.CollectionDefaults, error) {
	var found *collection.RequestSpec
	var foundDefaults collection.CollectionDefaults
	for ci := range workspace.Collections {
		col := &workspace.Collections[ci]
		for ri := range col.Requests {
			if col.Requests[ri].ID != id {
				continue
			}
			if found != nil {
				return collection.RequestSpec{}, collection.CollectionDefaults{}, fmt.Errorf("request id %q is ambiguous", id)
			}
			found = &col.Requests[ri].RequestSpec
			foundDefaults = col.Collection.Defaults
		}
	}
	if found == nil {
		return collection.RequestSpec{}, collection.CollectionDefaults{}, fmt.Errorf("request id %q was not found", id)
	}
	return *found, foundDefaults, nil
}

func workspaceDTO(workspace *collection.Workspace) *WorkspaceDTO {
	if len(workspace.Collections) == 0 {
		return &WorkspaceDTO{
			Collections: []CollectionDTO{},
		}
	}

	environments := make([]EnvironmentDTO, 0, len(workspace.Environments))
	for _, environment := range workspace.Environments {
		environments = append(environments, EnvironmentDTO{
			Name:          environment.Name,
			SchemaVersion: environment.SchemaVersion,
		})
	}
	sort.Slice(environments, func(i, j int) bool {
		return environments[i].Name < environments[j].Name
	})

	collections := make([]CollectionDTO, 0, len(workspace.Collections))
	for _, wc := range workspace.Collections {
		prefix := "requests"
		if wc.ID != "" {
			prefix = path.Join("collections", wc.ID, "requests")
		}
		collections = append(collections, CollectionDTO{
			ID:            wc.ID,
			Name:          wc.Collection.Name,
			Description:   wc.Collection.Description,
			SchemaVersion: wc.Collection.SchemaVersion,
			RequestTree:   requestTree(prefix, wc.Folders, wc.Requests),
			Environments:  environments,
		})
	}

	return &WorkspaceDTO{
		Collections: collections,
	}
}

type workspaceTreeNode struct {
	node     WorkspaceNodeDTO
	children map[string]*workspaceTreeNode
}

func ensureFolderChain(root map[string]*workspaceTreeNode, requestsPrefix string, parts []string) map[string]*workspaceTreeNode {
	nodes := root
	folderPath := requestsPrefix
	for _, folder := range parts {
		if folder == "" {
			continue
		}
		folderPath = path.Join(folderPath, folder)
		key := "folder:" + folderPath
		node := nodes[key]
		if node == nil {
			node = &workspaceTreeNode{
				node:     WorkspaceNodeDTO{Type: "folder", Name: folder, Path: folderPath},
				children: make(map[string]*workspaceTreeNode),
			}
			nodes[key] = node
		}
		nodes = node.children
	}
	return nodes
}

func requestTree(requestsPrefix string, folders []string, requests []collection.WorkspaceRequest) []WorkspaceNodeDTO {
	root := make(map[string]*workspaceTreeNode)
	prefixSlash := requestsPrefix + "/"

	for _, folderRel := range folders {
		if !strings.HasPrefix(folderRel, prefixSlash) {
			continue
		}
		trimmed := strings.TrimPrefix(folderRel, prefixSlash)
		ensureFolderChain(root, requestsPrefix, strings.Split(trimmed, "/"))
	}

	for _, request := range requests {
		if !strings.HasPrefix(request.RelativePath, prefixSlash) {
			continue
		}
		relativePath := strings.TrimPrefix(request.RelativePath, prefixSlash)
		parts := strings.Split(relativePath, "/")
		if len(parts) == 0 || parts[0] == "" {
			continue
		}

		nodes := ensureFolderChain(root, requestsPrefix, parts[:len(parts)-1])

		name := request.Name
		if name == "" {
			name = request.ID
		}
		if name == "" {
			name = strings.TrimSuffix(parts[len(parts)-1], path.Ext(parts[len(parts)-1]))
		}
		reqDTO := RequestDTOFromSpec(request.RequestSpec)
		nodes["request:"+request.RelativePath] = &workspaceTreeNode{
			node: WorkspaceNodeDTO{
				Type:      "request",
				Name:      name,
				Path:      request.RelativePath,
				RequestID: request.ID,
				Method:    request.Method,
				Request:   &reqDTO,
			},
		}
	}
	return sortedTree(root)
}

func sortedTree(nodes map[string]*workspaceTreeNode) []WorkspaceNodeDTO {
	items := make([]WorkspaceNodeDTO, 0, len(nodes))
	for _, node := range nodes {
		item := node.node
		if len(node.children) > 0 {
			item.Children = sortedTree(node.children)
		}
		items = append(items, item)
	}
	sort.Slice(items, func(i, j int) bool {
		if items[i].Name == items[j].Name {
			return items[i].Type < items[j].Type
		}
		return items[i].Name < items[j].Name
	})
	return items
}

func decodeJSON(w http.ResponseWriter, r *http.Request, target any) error {
	r.Body = http.MaxBytesReader(w, r.Body, 1<<20)
	decoder := json.NewDecoder(r.Body)
	decoder.DisallowUnknownFields()
	if err := decoder.Decode(target); err != nil {
		return err
	}
	if err := decoder.Decode(&struct{}{}); err != io.EOF {
		if err == nil {
			return fmt.Errorf("request body must contain one JSON value")
		}
		return err
	}
	return nil
}

func writeError(w http.ResponseWriter, status int, code, message string) {
	writeJSON(w, status, APIResponse[ResponseDTO]{
		Success: false,
		Error:   &ErrorDTO{Code: code, Message: message},
	})
}

func classifyExecutionError(err error) (int, string, string) {
	msg := err.Error()
	lower := strings.ToLower(msg)

	if errors.Is(err, context.DeadlineExceeded) {
		return http.StatusGatewayTimeout, "request_timeout", msg
	}
	var netErr net.Error
	if errors.As(err, &netErr) && netErr.Timeout() {
		return http.StatusGatewayTimeout, "request_timeout", msg
	}
	if errors.Is(err, syscall.ECONNREFUSED) || strings.Contains(lower, "connection refused") {
		return http.StatusBadGateway, "connection_refused", msg
	}
	var dnsErr *net.DNSError
	if errors.As(err, &dnsErr) {
		return http.StatusBadGateway, "dns_lookup_failed", msg
	}
	var unknownAuthErr x509.UnknownAuthorityError
	var certInvalidErr x509.CertificateInvalidError
	var hostErr x509.HostnameError
	if errors.As(err, &unknownAuthErr) || errors.As(err, &certInvalidErr) || errors.As(err, &hostErr) ||
		strings.Contains(lower, "x509:") || strings.Contains(lower, "tls:") {
		return http.StatusBadGateway, "tls_error", msg
	}
	if strings.Contains(lower, "parse request timeout") || strings.Contains(lower, "request timeout must not be negative") {
		return http.StatusBadRequest, "invalid_timeout", msg
	}
	var urlErr *url.Error
	if strings.Contains(lower, "parse request url") ||
		strings.Contains(lower, "unsupported protocol scheme") ||
		strings.Contains(lower, "missing protocol scheme") ||
		(errors.As(err, &urlErr) && strings.Contains(strings.ToLower(urlErr.Err.Error()), "no host in request url")) {
		return http.StatusBadRequest, "invalid_url", msg
	}

	return http.StatusBadGateway, "execution_failed", msg
}

func writeJSON(w http.ResponseWriter, status int, value any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	if err := json.NewEncoder(w).Encode(value); err != nil {
		log.Printf("encode API response: %v", err)
	}
}
