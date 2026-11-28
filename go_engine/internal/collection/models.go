package collection

// Collection represents basic collection metadata in collection.yaml.
type Collection struct {
	Name string `yaml:"name"`
}

// Environment represents an environment variable set in environments/*.yaml.
type Environment struct {
	Name      string            `yaml:"name"`
	Variables map[string]string `yaml:"variables"`
}

// RequestSpec represents a saved HTTP request definition.
type RequestSpec struct {
	Name        string           `yaml:"name"`
	Method      string           `yaml:"method"`
	URL         string           `yaml:"url"`
	QueryParams []KeyValue       `yaml:"query_params"`
	Headers     []KeyValue       `yaml:"headers"`
	Body        RequestBody      `yaml:"body"`
	Options     ExecutionOptions `yaml:"options"`
}

// KeyValue represents one query parameter or HTTP header.
type KeyValue struct {
	Key   string `yaml:"key"`
	Value string `yaml:"value"`
}

// RequestBody describes the body format, mode, and raw content.
type RequestBody struct {
	Type string `yaml:"type"`
	Mode string `yaml:"mode"`
	Raw  string `yaml:"raw"`
}

// ExecutionOptions configures how a request is sent.
type ExecutionOptions struct {
	Timeout            string `yaml:"timeout"`
	FollowRedirects    bool   `yaml:"follow_redirects"`
	InsecureSkipVerify bool   `yaml:"insecure_skip_verify"`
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
	Headers       map[string][]string `json:"headers"`
	Body          string              `json:"body"`
	BodySizeBytes int64               `json:"body_size_bytes"`
	TimingMetrics TimingMetrics       `json:"timing_metrics"`
}
