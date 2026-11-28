# Feature modules

Feature-specific screens and state belong in their own folders here. Keep Go
process and HTTP concerns in `core/`, and share only transport models through
`shared/models/`.

Planned modules:

- `workspace/` for the collection and request tree.
- `request_editor/` for composing ad-hoc execution payloads.
- `response_viewer/` for response details and timing.
- `environments/` for selecting the active environment.
