package collection

import (
	"bytes"
	"fmt"
	"os"
	"path/filepath"

	"gopkg.in/yaml.v3"
)

// Loader reads collection metadata from a workspace directory.
type Loader struct {
	WorkspaceDir string
}

// NewLoader creates a Loader for the given workspace path.
func NewLoader(workspaceDir string) *Loader {
	return &Loader{WorkspaceDir: workspaceDir}
}

// Load reads collection metadata from collection.yaml.
func (l *Loader) Load() (*Collection, error) {
	path := filepath.Join(l.WorkspaceDir, "collection.yaml")
	data, err := os.ReadFile(path)
	if err != nil {
		return nil, fmt.Errorf("read collection file %q: %w", path, err)
	}

	var collection Collection
	decoder := yaml.NewDecoder(bytes.NewReader(data))
	decoder.KnownFields(true)
	if err := decoder.Decode(&collection); err != nil {
		return nil, fmt.Errorf("parse collection file %q: %w", path, err)
	}
	return &collection, nil
}
