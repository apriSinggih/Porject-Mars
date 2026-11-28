package collection

import (
	"encoding/base64"
	"fmt"
	"sort"
	"strings"
)

// PrepareRequest applies collection defaults and returns the active environment variables.
func PrepareRequest(defaults CollectionDefaults, request RequestSpec, environment Environment) (RequestSpec, map[string]string, error) {
	prepared := request
	requestHeaders := append([]KeyValue(nil), request.Headers...)
	defaultHeaders := make([]KeyValue, 0, len(defaults.Headers)+1)

	keys := make([]string, 0, len(defaults.Headers))
	for key := range defaults.Headers {
		keys = append(keys, key)
	}
	sort.Strings(keys)
	for _, key := range keys {
		defaultHeaders = append(defaultHeaders, KeyValue{Key: key, Value: defaults.Headers[key]})
	}

	requestOverridesAuth := false
	for _, header := range requestHeaders {
		if strings.EqualFold(header.Key, "Authorization") {
			requestOverridesAuth = true
			break
		}
	}
	if authType := strings.ToLower(strings.TrimSpace(defaults.Auth.Type)); authType != "" && !requestOverridesAuth {
		if authType != "basic" {
			return RequestSpec{}, nil, fmt.Errorf("unsupported default auth type %q", defaults.Auth.Type)
		}
		defaultHeaders = withoutHeader(defaultHeaders, "Authorization")
		credentials := defaults.Auth.Username + ":" + defaults.Auth.Password
		defaultHeaders = append(defaultHeaders, KeyValue{
			Key:   "Authorization",
			Value: "Basic " + base64.StdEncoding.EncodeToString([]byte(credentials)),
		})
	}

	requestHeaderNames := make(map[string]struct{}, len(requestHeaders))
	for _, header := range requestHeaders {
		requestHeaderNames[strings.ToLower(header.Key)] = struct{}{}
	}

	prepared.Headers = make([]KeyValue, 0, len(defaultHeaders)+len(requestHeaders))
	for _, header := range defaultHeaders {
		if _, overridden := requestHeaderNames[strings.ToLower(header.Key)]; !overridden {
			prepared.Headers = append(prepared.Headers, header)
		}
	}
	prepared.Headers = append(prepared.Headers, requestHeaders...)

	if prepared.Options.Timeout == "" {
		prepared.Options.Timeout = defaults.Timeout
	}

	variables := make(map[string]string, len(environment.Variables))
	for key, value := range environment.Variables {
		variables[key] = value
	}
	return prepared, variables, nil
}

func withoutHeader(headers []KeyValue, key string) []KeyValue {
	filtered := headers[:0]
	for _, header := range headers {
		if !strings.EqualFold(header.Key, key) {
			filtered = append(filtered, header)
		}
	}
	return filtered
}
