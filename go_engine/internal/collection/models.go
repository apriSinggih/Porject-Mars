package collection

// Collection represents collection.yaml metadata and defaults.
type Collection struct {
	SchemaVersion string             `yaml:"schema_version"`
	Name          string             `yaml:"name"`
	Description   string             `yaml:"description"`
	Defaults      CollectionDefaults `yaml:"defaults"`
}

// CollectionDefaults contains request settings inherited from the collection.
type CollectionDefaults struct {
	Headers map[string]string `yaml:"headers"`
	Auth    AuthConfig        `yaml:"auth"`
	Timeout string            `yaml:"timeout"`
}

// AuthConfig describes basic authentication credentials.
type AuthConfig struct {
	Type     string `yaml:"type"`
	Username string `yaml:"username"`
	Password string `yaml:"password"`
}

// Environment represents an environment variable set in environments/*.yaml.
type Environment struct {
	SchemaVersion string            `yaml:"schema_version,omitempty"`
	Name          string            `yaml:"name"`
	Variables     map[string]string `yaml:"variables,omitempty"`
}

// WorkspaceCollection represents one collection (root or collections/<id>) and its folder/request inventory.
type WorkspaceCollection struct {
	ID         string
	Collection Collection
	Folders    []string
	Requests   []WorkspaceRequest
}

// Workspace is the collection configuration and all request definitions in a workspace.
type Workspace struct {
	HasCollection    bool
	Collection       Collection
	Collections      []WorkspaceCollection
	Environments     map[string]Environment
	EnvironmentFiles map[string]string
	Requests         []WorkspaceRequest
}

// WorkspaceRequest associates a request definition with its workspace-relative file path.
type WorkspaceRequest struct {
	RequestSpec
	RelativePath string
}

// RequestSpec represents a saved HTTP request definition.
type RequestSpec struct {
	ID          string           `yaml:"id,omitempty"`
	Name        string           `yaml:"name,omitempty"`
	Method      string           `yaml:"method"`
	URL         string           `yaml:"url"`
	QueryParams []KeyValue       `yaml:"params,omitempty"`
	Headers     []KeyValue       `yaml:"headers,omitempty"`
	Body        RequestBody      `yaml:"body,omitempty"`
	Options     ExecutionOptions `yaml:"options,omitempty"`
}

// KeyValue represents one query parameter or HTTP header.
type KeyValue struct {
	Key   string `yaml:"key"`
	Value string `yaml:"value"`
}

// RequestBody describes the body format, mode, and raw content.
type RequestBody struct {
	Type string `yaml:"type,omitempty"`
	Mode string `yaml:"mode,omitempty"`
	Raw  string `yaml:"raw,omitempty"`
}

// ExecutionOptions configures how a request is sent.
type ExecutionOptions struct {
	Timeout            string `yaml:"timeout,omitempty"`
	FollowRedirects    bool   `yaml:"follow_redirects,omitempty"`
	InsecureSkipVerify bool   `yaml:"insecure_skip_verify,omitempty"`
}

// TimingMetrics stores request phase durations in milliseconds.
type TimingMetrics struct {
	TotalTime        float64 `json:"total_ms"`
	DNSLookup        float64 `json:"dns_lookup_ms"`
	TCPConnection    float64 `json:"tcp_connection_ms"`
	TLSHandshake     float64 `json:"tls_handshake_ms"`
	TTFB             float64 `json:"ttfb_ms"`
	ServerProcessing float64 `json:"server_processing_ms"`
	ContentTransfer  float64 `json:"content_transfer_ms"`
}

type ResponseResult struct {
	Status        int                 `json:"status"`
	StatusText    string              `json:"status_text"`
	FinalURL      string              `json:"final_url,omitempty"`
	Headers       map[string][]string `json:"headers"`
	Body          string              `json:"body"`
	BodySizeBytes int64               `json:"body_size_bytes"`
	TimingMetrics TimingMetrics       `json:"timing_metrics"`
}
