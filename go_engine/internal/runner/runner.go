package runner

import (
	"context"
	"crypto/tls"
	"fmt"
	"io"
	"net/http"
	"net/http/httptrace"
	"net/url"
	"strings"
	"sync"
	"time"

	"mars/go_engine/internal/collection"
)

// Runner executes HTTP requests.
type Runner struct {
	client      *http.Client
	transportMu sync.Mutex
	transports  map[bool]*http.Transport
}

// New creates a Runner with a default HTTP client.
func New() *Runner {
	return &Runner{
		client:     &http.Client{},
		transports: make(map[bool]*http.Transport),
	}
}

// Execute interpolates and executes a request, returning its response and timing metrics.
func (r *Runner) Execute(spec collection.RequestSpec, variables map[string]string) (*collection.ResponseResult, error) {
	rawURL := collection.InterpolateVariables(spec.URL, variables)
	parsedURL, err := url.Parse(rawURL)
	if err != nil {
		return nil, fmt.Errorf("parse request URL: %w", err)
	}

	query, err := url.ParseQuery(parsedURL.RawQuery)
	if err != nil {
		return nil, fmt.Errorf("parse request query: %w", err)
	}
	for _, param := range spec.QueryParams {
		key := collection.InterpolateVariables(param.Key, variables)
		value := collection.InterpolateVariables(param.Value, variables)
		query.Add(key, value)
	}
	parsedURL.RawQuery = query.Encode()

	ctx := context.Background()
	var cancel context.CancelFunc = func() {}
	if spec.Options.Timeout != "" {
		timeout, err := time.ParseDuration(spec.Options.Timeout)
		if err != nil {
			return nil, fmt.Errorf("parse request timeout %q: %w", spec.Options.Timeout, err)
		}
		if timeout < 0 {
			return nil, fmt.Errorf("request timeout must not be negative: %q", spec.Options.Timeout)
		}
		ctx, cancel = context.WithTimeout(ctx, timeout)
	}
	defer cancel()

	recorder := &timingRecorder{}
	trace := &httptrace.ClientTrace{
		DNSStart: func(httptrace.DNSStartInfo) {
			recorder.start(&recorder.dns)
		},
		DNSDone: func(httptrace.DNSDoneInfo) {
			recorder.finish(&recorder.dns)
		},
		ConnectStart: func(string, string) {
			recorder.start(&recorder.tcp)
		},
		ConnectDone: func(string, string, error) {
			recorder.finish(&recorder.tcp)
		},
		TLSHandshakeStart: func() {
			recorder.start(&recorder.tls)
		},
		TLSHandshakeDone: func(tls.ConnectionState, error) {
			recorder.finish(&recorder.tls)
		},
		GotFirstResponseByte: func() {
			recorder.firstByte(time.Now())
		},
	}
	ctx = httptrace.WithClientTrace(ctx, trace)

	headers := make([]collection.KeyValue, len(spec.Headers))
	for i, header := range spec.Headers {
		headers[i] = collection.KeyValue{
			Key:   collection.InterpolateVariables(header.Key, variables),
			Value: collection.InterpolateVariables(header.Value, variables),
		}
	}
	body := collection.InterpolateVariables(spec.Body.Raw, variables)
	var requestBody io.Reader
	if body != "" {
		requestBody = strings.NewReader(body)
	}
	req, err := http.NewRequestWithContext(ctx, spec.Method, parsedURL.String(), requestBody)
	if err != nil {
		return nil, fmt.Errorf("create HTTP request: %w", err)
	}
	for _, header := range headers {
		req.Header.Add(header.Key, header.Value)
	}

	transport, err := r.transport(spec.Options.InsecureSkipVerify)
	if err != nil {
		return nil, err
	}
	client := *r.client
	client.Transport = transport
	if spec.Options.FollowRedirects {
		client.CheckRedirect = nil
	} else {
		client.CheckRedirect = func(*http.Request, []*http.Request) error {
			return http.ErrUseLastResponse
		}
	}

	start := time.Now()
	resp, err := client.Do(req)
	if err != nil {
		if resp != nil {
			_ = resp.Body.Close()
		}
		return nil, fmt.Errorf("execute HTTP request: %w", err)
	}
	defer resp.Body.Close()

	responseBody, err := io.ReadAll(resp.Body)
	if err != nil {
		return nil, fmt.Errorf("read response body: %w", err)
	}
	end := time.Now()

	finalURL := parsedURL.String()
	if resp.Request != nil && resp.Request.URL != nil {
		finalURL = resp.Request.URL.String()
	}

	return &collection.ResponseResult{
		Status:        resp.StatusCode,
		StatusText:    http.StatusText(resp.StatusCode),
		FinalURL:      finalURL,
		Headers:       resp.Header.Clone(),
		Body:          string(responseBody),
		BodySizeBytes: int64(len(responseBody)),
		TimingMetrics: recorder.metrics(start, end),
	}, nil
}

func (r *Runner) transport(insecureSkipVerify bool) (*http.Transport, error) {
	r.transportMu.Lock()
	defer r.transportMu.Unlock()

	if transport, ok := r.transports[insecureSkipVerify]; ok {
		return transport, nil
	}

	defaultTransport, ok := http.DefaultTransport.(*http.Transport)
	if !ok {
		return nil, fmt.Errorf("default HTTP transport %T cannot be cloned", http.DefaultTransport)
	}
	transport := defaultTransport.Clone()
	tlsConfig := &tls.Config{}
	if transport.TLSClientConfig != nil {
		tlsConfig = transport.TLSClientConfig.Clone()
	}
	tlsConfig.InsecureSkipVerify = insecureSkipVerify
	transport.TLSClientConfig = tlsConfig

	r.transports[insecureSkipVerify] = transport
	return transport, nil
}

type timingPhase struct {
	start time.Time
	end   time.Time
}

type timingRecorder struct {
	mu          sync.Mutex
	dns         timingPhase
	tcp         timingPhase
	tls         timingPhase
	firstByteAt time.Time
}

func (r *timingRecorder) start(phase *timingPhase) {
	r.mu.Lock()
	defer r.mu.Unlock()
	if phase.start.IsZero() {
		phase.start = time.Now()
	}
}

func (r *timingRecorder) finish(phase *timingPhase) {
	r.mu.Lock()
	defer r.mu.Unlock()
	if phase.end.IsZero() {
		phase.end = time.Now()
	}
}

func (r *timingRecorder) firstByte(at time.Time) {
	r.mu.Lock()
	defer r.mu.Unlock()
	if r.firstByteAt.IsZero() {
		r.firstByteAt = at
	}
}

func (r *timingRecorder) metrics(start, end time.Time) collection.TimingMetrics {
	r.mu.Lock()
	defer r.mu.Unlock()

	metrics := collection.TimingMetrics{
		TotalTime:     milliseconds(end.Sub(start)),
		DNSLookup:     milliseconds(r.dns.end.Sub(r.dns.start)),
		TCPConnection: milliseconds(r.tcp.end.Sub(r.tcp.start)),
		TLSHandshake:  milliseconds(r.tls.end.Sub(r.tls.start)),
	}
	if !r.firstByteAt.IsZero() {
		metrics.TTFB = milliseconds(r.firstByteAt.Sub(start))
		metrics.ContentTransfer = milliseconds(end.Sub(r.firstByteAt))
	}
	return metrics
}

func milliseconds(duration time.Duration) float64 {
	return float64(duration) / float64(time.Millisecond)
}
