package collection

import (
	"encoding/base64"
	"strings"
	"testing"
)

func TestPrepareRequestMergesCollectionDefaults(t *testing.T) {
	defaults := CollectionDefaults{
		Headers: map[string]string{
			"Accept":        "application/json",
			"X-Environment": "collection",
		},
		Auth:    AuthConfig{Type: "basic", Username: "api-user", Password: "secret"},
		Timeout: "15s",
	}
	request := RequestSpec{
		Headers: []KeyValue{
			{Key: "accept", Value: "text/plain"},
			{Key: "X-Request", Value: "request"},
		},
		Options: ExecutionOptions{Timeout: "3s"},
	}
	environment := Environment{Variables: map[string]string{"BASE_URL": "https://local.test"}}

	prepared, variables, err := PrepareRequest(defaults, request, environment)
	if err != nil {
		t.Fatalf("PrepareRequest() error = %v", err)
	}
	if prepared.Options.Timeout != "3s" {
		t.Errorf("timeout = %q, want request timeout %q", prepared.Options.Timeout, "3s")
	}
	if got := headerValue(prepared.Headers, "Accept"); got != "text/plain" {
		t.Errorf("Accept = %q, want request override %q", got, "text/plain")
	}
	if got := headerValue(prepared.Headers, "X-Environment"); got != "collection" {
		t.Errorf("X-Environment = %q, want collection default", got)
	}
	if got := headerValue(prepared.Headers, "X-Request"); got != "request" {
		t.Errorf("X-Request = %q, want request value", got)
	}
	if got, want := headerValue(prepared.Headers, "Authorization"), "Basic "+base64.StdEncoding.EncodeToString([]byte("api-user:secret")); got != want {
		t.Errorf("Authorization = %q, want %q", got, want)
	}
	if variables["BASE_URL"] != "https://local.test" {
		t.Errorf("environment variables = %v, want BASE_URL", variables)
	}

	if len(request.Headers) != 2 || request.Headers[0].Key != "accept" {
		t.Errorf("PrepareRequest mutated the input request headers: %+v", request.Headers)
	}
}

func TestPrepareRequestUsesDefaultsAndRequestAuthorization(t *testing.T) {
	defaults := CollectionDefaults{
		Headers: map[string]string{"Authorization": "default-header"},
		Auth:    AuthConfig{Type: "basic", Username: "user", Password: "pass"},
		Timeout: "10s",
	}
	request := RequestSpec{Headers: []KeyValue{{Key: "authorization", Value: "Bearer token"}}}

	prepared, _, err := PrepareRequest(defaults, request, Environment{})
	if err != nil {
		t.Fatalf("PrepareRequest() error = %v", err)
	}
	if prepared.Options.Timeout != "10s" {
		t.Errorf("timeout = %q, want collection default %q", prepared.Options.Timeout, "10s")
	}
	if got := headerValue(prepared.Headers, "Authorization"); got != "Bearer token" {
		t.Errorf("Authorization = %q, want request override", got)
	}
	if strings.Contains(strings.Join(headerValues(prepared.Headers, "Authorization"), ","), "default-header") {
		t.Errorf("default authorization was not overridden: %+v", prepared.Headers)
	}
}

func TestPrepareRequestRejectsUnsupportedDefaultAuth(t *testing.T) {
	_, _, err := PrepareRequest(
		CollectionDefaults{Auth: AuthConfig{Type: "bearer"}},
		RequestSpec{},
		Environment{},
	)
	if err == nil {
		t.Fatal("PrepareRequest() error = nil, want unsupported auth error")
	}
}

func TestPrepareRequestRequestAuthOverridesCollectionAuth(t *testing.T) {
	prepared, _, err := PrepareRequest(
		CollectionDefaults{Auth: AuthConfig{Type: "unsupported"}},
		RequestSpec{Headers: []KeyValue{{Key: "Authorization", Value: "Bearer token"}}},
		Environment{},
	)
	if err != nil {
		t.Fatalf("PrepareRequest() error = %v", err)
	}
	if got := headerValue(prepared.Headers, "Authorization"); got != "Bearer token" {
		t.Errorf("Authorization = %q, want request override", got)
	}
}

func headerValue(headers []KeyValue, key string) string {
	values := headerValues(headers, key)
	if len(values) == 0 {
		return ""
	}
	return values[0]
}

func headerValues(headers []KeyValue, key string) []string {
	var values []string
	for _, header := range headers {
		if strings.EqualFold(header.Key, key) {
			values = append(values, header.Value)
		}
	}
	return values
}
