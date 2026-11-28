package api

// HealthResponse is returned by GET /health.
type HealthResponse struct {
	Status    string `json:"status"`
	Workspace string `json:"workspace,omitempty"`
}
