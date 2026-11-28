package collection

import "testing"

func TestInterpolateVariables(t *testing.T) {
	tests := []struct {
		name      string
		text      string
		variables map[string]string
		want      string
	}{
		{
			name:      "replaces placeholders including spaced names",
			text:      "{{BASE_URL}}/users/{{ ID }}",
			variables: map[string]string{"BASE_URL": "https://example.test", "ID": "42"},
			want:      "https://example.test/users/42",
		},
		{
			name:      "keeps undefined placeholders",
			text:      "GET {{ MISSING }}",
			variables: map[string]string{},
			want:      "GET {{ MISSING }}",
		},
		{
			name:      "uses replacement values literally",
			text:      "{{VALUE}}",
			variables: map[string]string{"VALUE": "$1"},
			want:      "$1",
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := InterpolateVariables(tt.text, tt.variables); got != tt.want {
				t.Fatalf("InterpolateVariables() = %q, want %q", got, tt.want)
			}
		})
	}
}
