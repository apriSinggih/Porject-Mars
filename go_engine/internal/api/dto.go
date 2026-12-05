package api

import (
	"fmt"
	"strings"

	"mars/go_engine/internal/collection"
)

// HealthResponse is returned by GET /health.
type HealthResponse struct {
	Status    string `json:"status"`
	Version   string `json:"version"`
	Workspace string `json:"workspace,omitempty"`
}

// ExecuteRequest accepts either an ad-hoc request or a saved request selection.
type ExecuteRequest struct {
	Request     *RequestDTO `json:"request,omitempty"`
	RequestID   string      `json:"request_id,omitempty"`
	Environment string      `json:"environment,omitempty"`
}

// Validate checks that exactly one supported execution mode was selected.
func (r ExecuteRequest) Validate() error {
	hasRequestID := strings.TrimSpace(r.RequestID) != ""
	switch {
	case r.Request != nil && hasRequestID:
		return fmt.Errorf("request and request_id cannot both be set")
	case r.Request != nil:
		return nil
	case hasRequestID && strings.TrimSpace(r.Environment) != "":
		return nil
	case hasRequestID:
		return fmt.Errorf("environment is required with request_id")
	default:
		return fmt.Errorf("request or request_id is required")
	}
}

// RequestDTO is the JSON representation of a request definition.
type RequestDTO struct {
	ID          string              `json:"id,omitempty"`
	Name        string              `json:"name,omitempty"`
	Method      string              `json:"method"`
	URL         string              `json:"url"`
	QueryParams []KeyValueDTO       `json:"params,omitempty"`
	Headers     []KeyValueDTO       `json:"headers,omitempty"`
	Body        RequestBodyDTO      `json:"body"`
	Options     ExecutionOptionsDTO `json:"options"`
}

// ToCollectionRequestSpec converts the transport request into a collection request.
func (r RequestDTO) ToCollectionRequestSpec() collection.RequestSpec {
	spec := collection.RequestSpec{
		ID:     r.ID,
		Name:   r.Name,
		Method: r.Method,
		URL:    r.URL,
		Body: collection.RequestBody{
			Type: r.Body.Type,
			Mode: r.Body.Mode,
			Raw:  r.Body.Raw,
		},
		Options: collection.ExecutionOptions{
			Timeout:            r.Options.Timeout,
			FollowRedirects:    r.Options.FollowRedirects,
			InsecureSkipVerify: r.Options.InsecureSkipVerify,
		},
	}
	spec.QueryParams = make([]collection.KeyValue, len(r.QueryParams))
	for i, param := range r.QueryParams {
		spec.QueryParams[i] = collection.KeyValue{Key: param.Key, Value: param.Value}
	}
	spec.Headers = make([]collection.KeyValue, len(r.Headers))
	for i, header := range r.Headers {
		spec.Headers[i] = collection.KeyValue{Key: header.Key, Value: header.Value}
	}
	return spec
}

// RequestDTOFromSpec converts a collection RequestSpec into a transport RequestDTO.
func RequestDTOFromSpec(spec collection.RequestSpec) RequestDTO {
	dto := RequestDTO{
		ID:     spec.ID,
		Name:   spec.Name,
		Method: spec.Method,
		URL:    spec.URL,
		Body: RequestBodyDTO{
			Type: spec.Body.Type,
			Mode: spec.Body.Mode,
			Raw:  spec.Body.Raw,
		},
		Options: ExecutionOptionsDTO{
			Timeout:            spec.Options.Timeout,
			FollowRedirects:    spec.Options.FollowRedirects,
			InsecureSkipVerify: spec.Options.InsecureSkipVerify,
		},
	}
	if len(spec.QueryParams) > 0 {
		dto.QueryParams = make([]KeyValueDTO, len(spec.QueryParams))
		for i, param := range spec.QueryParams {
			dto.QueryParams[i] = KeyValueDTO{Key: param.Key, Value: param.Value}
		}
	}
	if len(spec.Headers) > 0 {
		dto.Headers = make([]KeyValueDTO, len(spec.Headers))
		for i, header := range spec.Headers {
			dto.Headers[i] = KeyValueDTO{Key: header.Key, Value: header.Value}
		}
	}
	return dto
}

type KeyValueDTO struct {
	Key   string `json:"key"`
	Value string `json:"value"`
}

type RequestBodyDTO struct {
	Type string `json:"type,omitempty"`
	Mode string `json:"mode,omitempty"`
	Raw  string `json:"raw,omitempty"`
}

type ExecutionOptionsDTO struct {
	Timeout            string `json:"timeout,omitempty"`
	FollowRedirects    bool   `json:"follow_redirects,omitempty"`
	InsecureSkipVerify bool   `json:"insecure_skip_verify,omitempty"`
}

// ResponseWrapper is the common envelope for API responses.
type APIResponse[T any] struct {
	Success bool      `json:"success"`
	Data    *T        `json:"data,omitempty"`
	Error   *ErrorDTO `json:"error,omitempty"`
}

type ResponseWrapper = APIResponse[ResponseDTO]

// ResponseDTO contains the executed HTTP response and its timing metrics.
type ResponseDTO struct {
	Status        int                 `json:"status"`
	StatusText    string              `json:"status_text"`
	FinalURL      string              `json:"final_url,omitempty"`
	Headers       map[string][]string `json:"headers"`
	Body          string              `json:"body"`
	BodySizeBytes int64               `json:"body_size_bytes"`
	TimingMetrics TimingMetricsDTO    `json:"timing_metrics"`
}

type TimingMetricsDTO struct {
	TotalTime        float64 `json:"total_ms"`
	DNSLookup        float64 `json:"dns_lookup_ms"`
	TCPConnection    float64 `json:"tcp_connection_ms"`
	TLSHandshake     float64 `json:"tls_handshake_ms"`
	TTFB             float64 `json:"ttfb_ms"`
	ServerProcessing float64 `json:"server_processing_ms"`
	ContentTransfer  float64 `json:"content_transfer_ms"`
}

type ErrorDTO struct {
	Code    string `json:"code"`
	Message string `json:"message"`
}

// WorkspaceDTO contains the collection metadata needed to render a workspace sidebar.
type WorkspaceDTO struct {
	Collections []CollectionDTO `json:"collections"`
}

type CollectionDTO struct {
	ID            string             `json:"id,omitempty"`
	Name          string             `json:"name"`
	Description   string             `json:"description,omitempty"`
	SchemaVersion string             `json:"schema_version,omitempty"`
	RequestTree   []WorkspaceNodeDTO `json:"request_tree"`
	Environments  []EnvironmentDTO   `json:"environments"`
}

type EnvironmentDTO struct {
	Name          string            `json:"name"`
	SchemaVersion string            `json:"schema_version,omitempty"`
	Variables     map[string]string `json:"variables,omitempty"`
}

// SaveRequestPayload is the JSON body for PUT /api/requests.
type SaveRequestPayload struct {
	CollectionID string     `json:"collection_id,omitempty"`
	FolderPath   string     `json:"folder_path,omitempty"`
	Path         string     `json:"path,omitempty"`
	Request      RequestDTO `json:"request"`
}

// SaveRequestResponse returns the saved request path and refreshed workspace tree.
type SaveRequestResponse struct {
	Path      string       `json:"path"`
	Workspace WorkspaceDTO `json:"workspace"`
}

// DeleteRequestResponse returns the deleted request path and refreshed workspace tree.
type DeleteRequestResponse struct {
	Path      string       `json:"path"`
	Workspace WorkspaceDTO `json:"workspace"`
}

// CreateCollectionPayload is the JSON body for POST /api/collections.
type CreateCollectionPayload struct {
	Name          string `json:"name"`
	Description   string `json:"description,omitempty"`
	SchemaVersion string `json:"schema_version,omitempty"`
}

// CreateCollectionResponse returns the created collection ID and refreshed workspace tree.
type CreateCollectionResponse struct {
	CollectionID string       `json:"collection_id"`
	Workspace    WorkspaceDTO `json:"workspace"`
}

// SaveCollectionPayload is the JSON body for PUT /api/collection.
type SaveCollectionPayload struct {
	ID            string `json:"id,omitempty"`
	Name          string `json:"name"`
	Description   string `json:"description,omitempty"`
	SchemaVersion string `json:"schema_version,omitempty"`
}

// SaveCollectionResponse returns the refreshed workspace tree after updating collection.yaml.
type SaveCollectionResponse struct {
	Workspace WorkspaceDTO `json:"workspace"`
}

// DeleteCollectionResponse returns the refreshed workspace tree after deleting the collection.
type DeleteCollectionResponse struct {
	Workspace WorkspaceDTO `json:"workspace"`
}

// CreateFolderPayload is the JSON body for POST /api/folders.
type CreateFolderPayload struct {
	CollectionID string `json:"collection_id,omitempty"`
	ParentPath   string `json:"parent_path,omitempty"`
	Name         string `json:"name"`
}

// CreateFolderResponse returns the created folder path and refreshed workspace tree.
type CreateFolderResponse struct {
	Path      string       `json:"path"`
	Workspace WorkspaceDTO `json:"workspace"`
}

// RenameFolderPayload is the JSON body for PUT /api/folders.
type RenameFolderPayload struct {
	Path    string `json:"path"`
	NewName string `json:"new_name"`
}

// RenameFolderResponse returns old/new paths and refreshed workspace tree.
type RenameFolderResponse struct {
	OldPath   string       `json:"old_path"`
	Path      string       `json:"path"`
	Workspace WorkspaceDTO `json:"workspace"`
}

// DeleteFolderResponse returns the deleted folder path and refreshed workspace tree.
type DeleteFolderResponse struct {
	Path      string       `json:"path"`
	Workspace WorkspaceDTO `json:"workspace"`
}

// SaveEnvironmentPayload is the JSON body for PUT /api/environments.
type SaveEnvironmentPayload struct {
	Name          string            `json:"name"`
	SchemaVersion string            `json:"schema_version,omitempty"`
	Variables     map[string]string `json:"variables"`
}

// SaveEnvironmentResponse returns the saved environment and refreshed workspace tree.
type SaveEnvironmentResponse struct {
	Path        string         `json:"path"`
	Environment EnvironmentDTO `json:"environment"`
	Workspace   WorkspaceDTO   `json:"workspace"`
}

type WorkspaceNodeDTO struct {
	Type      string             `json:"type"`
	Name      string             `json:"name"`
	Path      string             `json:"path"`
	RequestID string             `json:"request_id,omitempty"`
	Method    string             `json:"method,omitempty"`
	Request   *RequestDTO        `json:"request,omitempty"`
	Children  []WorkspaceNodeDTO `json:"children,omitempty"`
}

// ResponseFromResult converts the runner's HTTP response into the API DTO.
func ResponseFromResult(result collection.ResponseResult) ResponseDTO {
	metrics := result.TimingMetrics
	return ResponseDTO{
		Status:        result.Status,
		StatusText:    result.StatusText,
		FinalURL:      result.FinalURL,
		Headers:       result.Headers,
		Body:          result.Body,
		BodySizeBytes: result.BodySizeBytes,
		TimingMetrics: TimingMetricsDTO{
			TotalTime:        metrics.TotalTime,
			DNSLookup:        metrics.DNSLookup,
			TCPConnection:    metrics.TCPConnection,
			TLSHandshake:     metrics.TLSHandshake,
			TTFB:             metrics.TTFB,
			ServerProcessing: metrics.ServerProcessing,
			ContentTransfer:  metrics.ContentTransfer,
		},
	}
}
