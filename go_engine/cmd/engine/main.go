package main

import (
	"context"
	"errors"
	"flag"
	"log"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"mars/go_engine/internal/api"
)

func main() {
	port := flag.Int("port", 8080, "local HTTP port to bind on 127.0.0.1 (0 for random available port)")
	workspace := flag.String("workspace", "", "path to workspace directory")
	flag.Parse()

	srv := api.NewServer(*port, *workspace)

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
