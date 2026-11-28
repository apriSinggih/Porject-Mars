package main

import (
	"context"
	"errors"
	"flag"
	"log"
	"net/http"
	"os"
	"os/signal"
	"strings"
	"syscall"
	"time"

	"mars/go_engine/internal/api"
)

func main() {
	port := flag.Int("port", 8080, "local HTTP port to bind on 127.0.0.1 (0 for random available port)")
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

	go func() {
		<-ctx.Done()
		shutdownCtx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
		defer cancel()
		if err := srv.Shutdown(shutdownCtx); err != nil {
			log.Printf("server shutdown error: %v", err)
		}
	}()

	log.Printf("starting go_engine (workspace=%q)", *workspace)
	if err := srv.Start(); err != nil && !errors.Is(err, http.ErrServerClosed) {
		log.Fatalf("server error: %v", err)
	}
}
