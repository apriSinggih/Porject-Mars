package api

import (
	"context"
	"encoding/json"
	"fmt"
	"log"
	"net"
	"net/http"
	"time"
)

// Server exposes the local HTTP IPC interface bound strictly to 127.0.0.1.
type Server struct {
	addr       string
	workspace  string
	httpServer *http.Server
}

// NewServer creates a basic local HTTP server bound to 127.0.0.1 on the given port.
func NewServer(port int, workspace string) *Server {
	s := &Server{
		addr:      fmt.Sprintf("127.0.0.1:%d", port),
		workspace: workspace,
	}

	mux := http.NewServeMux()
	mux.HandleFunc("GET /health", s.handleHealth)

	s.httpServer = &http.Server{
		Addr:              s.addr,
		Handler:           mux,
		ReadHeaderTimeout: 5 * time.Second,
	}

	return s
}

// Start binds to 127.0.0.1 and begins serving requests.
func (s *Server) Start() error {
	ln, err := net.Listen("tcp", s.addr)
	if err != nil {
		return err
	}
	log.Printf("listening on http://%s", ln.Addr().String())
	return s.httpServer.Serve(ln)
}

// Shutdown gracefully stops the HTTP server.
func (s *Server) Shutdown(ctx context.Context) error {
	return s.httpServer.Shutdown(ctx)
}

func (s *Server) handleHealth(w http.ResponseWriter, _ *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	_ = json.NewEncoder(w).Encode(HealthResponse{
		Status:    "ok",
		Workspace: s.workspace,
	})
}
