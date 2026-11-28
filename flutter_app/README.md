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
by the application integration layer.
