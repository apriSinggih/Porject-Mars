# Mars Flutter Desktop

Flutter desktop client scaffold targeting Linux. Run from this directory:

```sh
flutter run -d linux
```

Build a runnable Linux desktop bundle with:

```sh
flutter build linux
```

## Source layout

- `lib/core/`: Go sidecar lifecycle and authenticated HTTP client.
- `lib/shared/models/`: Dart JSON models matching `go_engine/internal/api` DTOs.
- `lib/features/`: feature-owned screens and state; see its README for planned
  modules.

The Go executable path and workspace are supplied to `EngineProcess.start()`
by the application integration layer. `main.dart` starts the sidecar on launch:
it uses `MARS_ENGINE_PATH` for a compiled binary, or `go run` from the detected
source checkout in development. Set `MARS_ENGINE_DIR` to override the Go
checkout directory and `MARS_WORKSPACE_PATH` to select the collection workspace.
The process manager waits for the ready-port line and `/health` before showing
the engine as ready, then sends `SIGTERM` and force-kills after a timeout during
app disposal.
