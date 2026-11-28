package collection

import (
	"testing"

	"gopkg.in/yaml.v3"
)

func TestYAMLModelUnmarshal(t *testing.T) {
	var collection Collection
	err := yaml.Unmarshal([]byte(`
schema_version: "1"
name: Example API
description: Example collection
defaults:
  headers:
    Accept: application/json
  auth:
    type: basic
    username: user
    password: secret
  timeout: 5s
`), &collection)
	if err != nil {
		t.Fatalf("unmarshal collection: %v", err)
	}
	if collection.SchemaVersion != "1" || collection.Name != "Example API" ||
		collection.Description != "Example collection" ||
		collection.Defaults.Headers["Accept"] != "application/json" ||
		collection.Defaults.Auth.Type != "basic" ||
		collection.Defaults.Auth.Username != "user" ||
		collection.Defaults.Auth.Password != "secret" ||
		collection.Defaults.Timeout != "5s" {
		t.Errorf("unexpected collection model: %+v", collection)
	}

	var environment Environment
	err = yaml.Unmarshal([]byte(`
schema_version: "1"
name: Staging
variables:
  BASE_URL: https://staging.example.test
`), &environment)
	if err != nil {
		t.Fatalf("unmarshal environment: %v", err)
	}
	if environment.SchemaVersion != "1" || environment.Name != "Staging" ||
		environment.Variables["BASE_URL"] != "https://staging.example.test" {
		t.Errorf("unexpected environment model: %+v", environment)
	}

	var request RequestSpec
	err = yaml.Unmarshal([]byte(`
id: get-user
name: Get User
method: GET
url: https://example.test/users
params:
  - key: include
    value: profile
headers:
  - key: Accept
    value: application/json
body:
  type: json
  mode: raw
  raw: '{"active":true}'
options:
  timeout: 2s
  follow_redirects: true
  insecure_skip_verify: false
`), &request)
	if err != nil {
		t.Fatalf("unmarshal request: %v", err)
	}
	if request.ID != "get-user" || request.Name != "Get User" ||
		request.Method != "GET" || request.URL != "https://example.test/users" ||
		len(request.QueryParams) != 1 || request.QueryParams[0].Key != "include" ||
		len(request.Headers) != 1 || request.Headers[0].Key != "Accept" ||
		request.Body.Raw != `{"active":true}` || request.Options.Timeout != "2s" ||
		!request.Options.FollowRedirects {
		t.Errorf("unexpected request model: %+v", request)
	}
}
