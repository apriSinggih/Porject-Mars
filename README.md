<div align="center">

# Mars

**Lightweight, local-first, Git-friendly desktop API client built with Flutter Desktop and Go.**

[![Platform](https://img.shields.io/badge/Platform-Linux%20Desktop-2255D6?style=flat-square&logo=linux&logoColor=white)](#getting-started)
[![Go](https://img.shields.io/badge/Go-1.26-00ADD8?style=flat-square&logo=go&logoColor=white)](./go_engine/go.mod)
[![Dart](https://img.shields.io/badge/Dart-%5E3.13.7-0175C2?style=flat-square&logo=dart&logoColor=white)](./flutter_app/pubspec.yaml)
[![Storage](https://img.shields.io/badge/Storage-Local%20YAML-FF5A1F?style=flat-square)](#yaml-workspace-schema)
[![UI](https://img.shields.io/badge/UI-Neumorphism%20Light%20%2F%20Dark-2255D6?style=flat-square)](#features)

[Features](#features) • [Architecture](#architecture) • [Getting Started](#getting-started) • [YAML Schema](#yaml-workspace-schema) • [Sidecar API](#go-sidecar-api) • [Testing](#testing) • [Roadmap](#roadmap)

</div>

---

## Overview

**Mars** separates desktop presentation from HTTP execution using a two-process architecture:

- **`flutter_app`** provides a responsive Neumorphic desktop workbench for organizing collections, editing requests and YAML environments, and inspecting HTTP responses and timing metrics.
- **`go_engine`** runs as a local loopback (`127.0.0.1`) sidecar process that reads and writes human-readable YAML workspaces on disk, interpolates `{{VARIABLE}}` placeholders, and executes HTTP requests with native Go `net/http/httptrace` instrumentation.

Because every collection, folder, request, and environment lives as plain YAML files on disk, workspaces can be versioned, diffed, and reviewed directly with Git—without proprietary cloud sync or database lock-in.

---

## Features

### Local-First & Git-Friendly Workspaces
- **Plain YAML Storage:** Store collections (`collection.yaml`), environments (`environments/*.yaml`), and individual requests (`requests/**/*.yaml`) cleanly on disk.
- **Multi-Collection & Folder Tree:** Manage root and multi-collection workspaces (`collections/<id>/`), create/rename/delete folders and nested subfolders, and create requests directly inside any collection or folder.
- **Collapsible Navigation:** Collapse and expand both collections and folders from the sidebar to focus on active endpoints.

### Fast Go HTTP Engine
- **Detailed Request Timing:** Inspect `net/http/httptrace` phase timings broken down across **DNS**, **TCP**, **TLS**, **Wait (TTFB)**, and **Transfer**.
- **Environment Variable Interpolation:** Substitute `{{VARIABLE}}` tokens across URLs, query parameters, HTTP headers, and request bodies.
- **Execution Controls:** Configure request timeouts, redirect following, and TLS certificate verification per request.

### Neumorphic Desktop Workbench
- **Light & Dark Themes:** Full dynamic parity between Light and Dark Neumorphism accented with Royal Blue (`#2255D6` / `#5A8BFF`) and Nitro Orange (`#FF5A1F`).
- **Bilingual UI (`EN` / `ID`):** Switch instantly between **English** and **Bahasa Indonesia** from the utility rail.
- **Productive Request & Response Workflow:** Resizable split panes, dirty-state tracking (`Unsaved` indicator), JSON formatting, pretty/raw response switching, copy body/summary actions, and in-session execution history to restore past drafts and responses.

### Localhost-Only Security
- **Loopback Binding:** The Go sidecar binds strictly to `127.0.0.1` on an OS-assigned ephemeral port (`--port 0`).
- **Session Bearer Authentication:** Every `/api/*` endpoint requires `Authorization: Bearer <token>`.
- **Lifecycle Safety:** Automatically handles graceful shutdown on `SIGINT`/`SIGTERM` and stops when the parent desktop process exits.

---

## Architecture

```mermaid
flowchart LR
    UI["Flutter Desktop UI (flutter_app)"] -->|"HTTP IPC (127.0.0.1 + Bearer Token)"| API["Go Sidecar API (go_engine/internal/api)"]
    API --> COL["YAML Workspace Manager (collection)"]
    API --> RUN["HTTP Runner & Trace (runner)"]
    COL -->|"Read / Write YAML"| DISK["Local Workspace (Disk)"]
    RUN -->|"net/http + httptrace"| TARGET["Target HTTP APIs"]
```

### Project Structure

```text
Porject-Mars/
├── go_engine/
│   ├── cmd/engine/main.go             # Sidecar CLI entrypoint, signal handling, ready handshake
│   ├── internal/
│   │   ├── api/                       # Loopback HTTP server, bearer auth, JSON DTO contracts
│   │   ├── collection/                # YAML loader, writer, models, variable interpolation
│   │   └── runner/                    # net/http execution engine & httptrace timing capture
│   ├── sample_workspace/              # Default sample collection, environments, and requests
│   └── go.mod
├── flutter_app/
│   ├── lib/
│   │   ├── core/                      # Sidecar process lifecycle, config, local HTTP client
│   │   ├── features/
│   │   │   ├── environments/          # Environment selector & YAML editor dialog
│   │   │   ├── request_editor/        # Request draft state, URL/params/headers/body editor
│   │   │   ├── response_viewer/       # Response body viewer, headers, timing breakdown bar
│   │   │   └── workspace/             # Workbench layout, sidebar tree, CRUD dialogs, history
│   │   └── shared/                    # Bilingual l10n, DTO models, Light/Dark theme, UI primitives
│   ├── linux/                         # Flutter Linux desktop runner
│   ├── test/                          # Core & widget test suite
│   ├── pubspec.yaml
│   └── README.md
└── scripts/
    └── build_release.sh               # Builds Go sidecar binary + Flutter Linux release bundle
```

---

## Getting Started

### Prerequisites

- **Go** `1.26+`
- **Flutter SDK** with Linux desktop support enabled (**Dart** `^3.13.7`)
- **Git**

### Run in Development

```bash
git clone https://github.com/apriSinggih/Porject-Mars.git
cd Porject-Mars/flutter_app
flutter pub get
flutter run -d linux
```

In development mode, the Flutter desktop app automatically launches the Go sidecar using `go run` from `go_engine/` and loads `go_engine/sample_workspace`.

See [flutter_app/README.md](./flutter_app/README.md) for Flutter module notes.

### Build Linux Release Bundle

Use [scripts/build_release.sh](./scripts/build_release.sh) from the repository root to compile the Go sidecar binary (`go_engine/bin/mars_engine`) and the Flutter Linux release bundle:

```bash
./scripts/build_release.sh
```

The compiled release bundle is generated at:

```text
flutter_app/build/linux/x64/release/bundle
```

### Environment Variables

| Variable | Description | Default / Behavior |
| :--- | :--- | :--- |
| `MARS_WORKSPACE_PATH` | Path to the YAML workspace directory to load. | Defaults to workspace next to executable or `go_engine/sample_workspace`. |
| `MARS_ENGINE_PATH` | Path to a prebuilt `mars_engine` binary. | Uses bundled binary if present, otherwise falls back to `go run`. |
| `MARS_ENGINE_DIR` | Override path to the `go_engine` source checkout when running via `go run`. | Auto-detected from repository layout. |
| `MARS_API_TOKEN` | Bearer token for authenticating local `/api/*` requests to `go_engine`. | Auto-generated in development mode; required in release builds. |

---

## YAML Workspace Schema

A Mars workspace uses plain YAML files so every request and environment stays easy to inspect and commit:

```text
my_workspace/
├── collection.yaml
├── collections/                  # Optional additional collections
│   └── billing-api/
│       ├── collection.yaml
│       └── requests/
├── environments/
│   └── local.yaml
└── requests/
    ├── auth/
    │   └── login.yaml
    └── users/
        └── get-user.yaml
```

### Example `collection.yaml`

```yaml
schema_version: "1"
name: Sample API Collection
description: Local examples for loading and executing collection requests.
defaults:
  headers:
    Accept: application/json
    X-Collection: sample-workspace
  timeout: 3s
```

### Example `environments/local.yaml`

```yaml
schema_version: "1"
name: Local
variables:
  BASE_URL: http://127.0.0.1:8080
  USERNAME: sample-user
  PASSWORD: sample-pass
```

### Example `requests/auth/login.yaml`

```yaml
id: login
name: Login
method: POST
url: "{{BASE_URL}}/api/v1/auth/login"
headers:
  - key: Content-Type
    value: application/json
body:
  type: json
  mode: raw
  raw: '{"username":"{{USERNAME}}","password":"{{PASSWORD}}"}'
```

---

## Go Sidecar API

You can also run `go_engine` standalone for headless testing or custom integrations:

```bash
cd go_engine
go run ./cmd/engine --workspace ./sample_workspace --port 0
```

- By default (`--port 0`), the OS selects an available loopback port on `127.0.0.1` and the engine prints `{"status":"ready","port":<port>}` to `stdout`.
- Pass an explicit token via `-token <value>` or `MARS_API_TOKEN`. Development builds (`api.Version == "dev"`) generate a random session token automatically and log it on startup.
- For release builds, inject a non-dev version to enforce explicit tokens:

```bash
go build -ldflags "-X mars/go_engine/internal/api.Version=1.0.0" ./cmd/engine
```

### Endpoints

| Method & Path | Auth | Description |
| :--- | :--- | :--- |
| `GET /health` | Public | Health check for sidecar readiness |
| `GET /api/workspace` | Bearer Token | Load collections, folder trees, and environments |
| `POST /api/workspace/reload` | Bearer Token | Reload workspace definitions from disk |
| `POST /api/execute` | Bearer Token | Interpolate variables, send HTTP request, return response + trace timings |
| `POST /api/collections` | Bearer Token | Create a new collection in the workspace |
| `PUT /api/collection` | Bearer Token | Update collection metadata (`collection.yaml`) |
| `DELETE /api/collection` | Bearer Token | Delete a collection from disk |
| `POST /api/folders` | Bearer Token | Create a folder inside a collection |
| `PUT /api/folders` | Bearer Token | Rename or move a folder |
| `DELETE /api/folders` | Bearer Token | Delete a folder and its contents |
| `PUT /api/requests` | Bearer Token | Save or rename a request YAML file |
| `DELETE /api/requests` | Bearer Token | Delete a request YAML file |
| `GET /api/environments/{name}` | Bearer Token | Read raw environment YAML definition |
| `PUT /api/environments` | Bearer Token | Save environment YAML changes to disk |

---

## Testing

Run the Go engine unit and integration tests:

```bash
cd go_engine && go test ./...
```

Run Flutter static analysis and widget/core tests:

```bash
cd flutter_app && flutter analyze && flutter test
```

---

## Roadmap

- [x] Loopback Go HTTP sidecar with bearer token auth & ephemeral port handshake
- [x] YAML workspace loader/writer with multi-collection, folder, and request CRUD
- [x] `{{VARIABLE}}` environment interpolation and `httptrace` phase timing breakdown
- [x] Neumorphic Light/Dark desktop UI with bilingual (`EN`/`ID`) support
- [x] Collapsible collections and folders, dirty-state tracking, and in-session history
- [ ] Windows and macOS desktop build targets
- [ ] OpenAPI & cURL import/export
- [ ] Pre-request scripts and automated response assertions
