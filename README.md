# Porject-Mars

## Go sidecar API

The Go engine binds only to `127.0.0.1`. `/health` is public; every `/api/*`
route requires `Authorization: Bearer <token>`.

Pass a token with `-token` or `MARS_API_TOKEN`. Development builds generate a
random token when neither is provided and print it at startup. Non-development
builds require an explicitly configured token; set the release version at build
time with `-ldflags "-X mars/go_engine/internal/api.Version=1.0.0"` to disable
development-mode token generation.
