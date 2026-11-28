#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GO_ENGINE_DIR="$ROOT_DIR/go_engine"
FLUTTER_APP_DIR="$ROOT_DIR/flutter_app"

mkdir -p "$GO_ENGINE_DIR/bin"

echo "Building Go sidecar binary..."
(
  cd "$GO_ENGINE_DIR"
  go build -trimpath -ldflags="-s -w" -o "$GO_ENGINE_DIR/bin/mars_engine" ./cmd/engine
)
chmod +x "$GO_ENGINE_DIR/bin/mars_engine"

echo "Building Flutter Linux release bundle..."
(
  cd "$FLUTTER_APP_DIR"
  flutter build linux --release
)

BUNDLE_DIR="$FLUTTER_APP_DIR/build/linux/x64/release/bundle"
echo "Release bundle ready at: $BUNDLE_DIR"
