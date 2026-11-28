package runner

import "testing"

func TestNewRunner(t *testing.T) {
	r := New()
	if r == nil || r.client == nil {
		t.Fatal("expected initialized Runner and HTTP client")
	}
}
