package main

import (
	"context"
	"encoding/json"
	"errors"
	"flag"
	"log"
	"net"
	"net/http"
	"os"
	"os/signal"
	"strings"
	"syscall"
	"time"

	"mars/go_engine/internal/api"
)

func main() {
	port := flag.Int("port", 0, "local HTTP port to bind on 127.0.0.1 (0 for random available port)")
	workspace := flag.String("workspace", "", "path to workspace directory")
	token := flag.String("token", os.Getenv("MARS_API_TOKEN"), "API session token (or set MARS_API_TOKEN)")
	flag.Parse()

	sessionToken := strings.TrimSpace(*token)
	if sessionToken == "" {
		if api.Version != "dev" {
			log.Fatal("API session token is required; set -token or MARS_API_TOKEN")
		}
		generated, err := api.GenerateSessionToken()
		if err != nil {
			log.Fatalf("generate API session token: %v", err)
		}
		sessionToken = generated
		log.Printf("development API session token: %s", sessionToken)
	}

	srv := api.NewServer(*port, *workspace, sessionToken)

	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()

	shutdownDone := make(chan struct{})
	go func() {
		defer close(shutdownDone)
		<-ctx.Done()
		shutdownCtx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
		defer cancel()
		if err := srv.Shutdown(shutdownCtx); err != nil {
			log.Printf("server shutdown error: %v", err)
		}
	}()

	parentPID := os.Getppid()
	go monitorParent(ctx, parentPID, stop)

	log.Printf("starting go_engine (workspace=%q)", *workspace)
	listener, err := srv.Listen()
	if err != nil {
		stop()
		<-shutdownDone
		log.Fatalf("server error: %v", err)
	}
	if ctx.Err() != nil {
		_ = listener.Close()
		<-shutdownDone
		return
	}

	tcpAddr, ok := listener.Addr().(*net.TCPAddr)
	if !ok {
		_ = listener.Close()
		stop()
		<-shutdownDone
		log.Fatalf("unexpected listener address type %T", listener.Addr())
	}
	if err := json.NewEncoder(os.Stdout).Encode(struct {
		Status string `json:"status"`
		Port   int    `json:"port"`
	}{Status: "ready", Port: tcpAddr.Port}); err != nil {
		_ = listener.Close()
		stop()
		<-shutdownDone
		log.Fatalf("write ready message: %v", err)
	}

	err = srv.Serve(listener)
	if err != nil && !errors.Is(err, http.ErrServerClosed) {
		stop()
		<-shutdownDone
		log.Fatalf("server error: %v", err)
	}
	if ctx.Err() == nil {
		stop()
	}
	<-shutdownDone
}

func monitorParent(ctx context.Context, parentPID int, stop context.CancelFunc) {
	if parentPID <= 1 {
		return
	}
	ticker := time.NewTicker(200 * time.Millisecond)
	defer ticker.Stop()

	for {
		select {
		case <-ctx.Done():
			return
		case <-ticker.C:
			if os.Getppid() != parentPID {
				log.Printf("parent process %d exited; shutting down", parentPID)
				stop()
				return
			}
		}
	}
}
