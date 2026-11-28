package api

import (
	"encoding/json"
	"testing"
)

func TestExecuteRequestValidateModes(t *testing.T) {
	tests := []struct {
		name    string
		request ExecuteRequest
		wantErr bool
	}{
		{name: "ad hoc", request: ExecuteRequest{Request: &RequestDTO{Method: "GET"}}},
		{name: "saved request", request: ExecuteRequest{RequestID: "get-user", Environment: "local"}},
		{name: "ad hoc with environment", request: ExecuteRequest{Request: &RequestDTO{}, Environment: "local"}},
		{name: "missing request", wantErr: true},
		{name: "saved request without environment", request: ExecuteRequest{RequestID: "get-user"}, wantErr: true},
		{name: "both modes", request: ExecuteRequest{Request: &RequestDTO{}, RequestID: "get-user", Environment: "local"}, wantErr: true},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			err := tt.request.Validate()
			if (err != nil) != tt.wantErr {
				t.Fatalf("Validate() error = %v, wantErr %t", err, tt.wantErr)
			}
		})
	}
}

func TestExecuteRequestJSONContract(t *testing.T) {
	const payload = `{
		"request": {
			"method": "POST",
			"url": "{{ BASE_URL }}/users",
			"params": [{"key":"expand","value":"profile"}],
			"headers": [{"key":"Content-Type","value":"application/json"}],
			"body": {"type":"json","mode":"raw","raw":"{}"},
			"options": {"timeout":"2s","follow_redirects":true}
		}
	}`

	var request ExecuteRequest
	if err := json.Unmarshal([]byte(payload), &request); err != nil {
		t.Fatalf("Unmarshal() error = %v", err)
	}
	if err := request.Validate(); err != nil {
		t.Fatalf("Validate() error = %v", err)
	}

	spec := request.Request.ToCollectionRequestSpec()
	if spec.Method != "POST" || spec.URL != "{{ BASE_URL }}/users" ||
		spec.QueryParams[0].Key != "expand" || spec.Headers[0].Key != "Content-Type" ||
		spec.Body.Raw != "{}" || spec.Options.Timeout != "2s" || !spec.Options.FollowRedirects {
		t.Errorf("ToCollectionRequestSpec() = %+v", spec)
	}
}

func TestResponseWrapperJSONContract(t *testing.T) {
	response := ResponseWrapper{
		Success: true,
		Data: &ResponseDTO{
			Status:        201,
			StatusText:    "Created",
			Headers:       map[string][]string{"Content-Type": {"application/json"}},
			Body:          `{"id":1}`,
			BodySizeBytes: 8,
			TimingMetrics: TimingMetricsDTO{TotalTime: 12.5, TTFB: 4.2},
		},
	}

	encoded, err := json.Marshal(response)
	if err != nil {
		t.Fatalf("Marshal() error = %v", err)
	}
	var decoded map[string]any
	if err := json.Unmarshal(encoded, &decoded); err != nil {
		t.Fatalf("Unmarshal() error = %v", err)
	}
	data := decoded["data"].(map[string]any)
	metrics := data["timing_metrics"].(map[string]any)
	if decoded["success"] != true || data["status"] != float64(201) ||
		metrics["total_ms"] != 12.5 || metrics["ttfb_ms"] != 4.2 {
		t.Errorf("response JSON = %s", encoded)
	}

	failure, err := json.Marshal(ResponseWrapper{
		Error: &ErrorDTO{Code: "invalid_request", Message: "request is required"},
	})
	if err != nil {
		t.Fatalf("Marshal() error = %v", err)
	}
	if string(failure) != `{"success":false,"error":{"code":"invalid_request","message":"request is required"}}` {
		t.Errorf("error response JSON = %s", failure)
	}
}
