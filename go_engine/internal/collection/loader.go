package collection

import (
	"bytes"
	"fmt"
	"os"
	"path/filepath"
	"sort"
	"strings"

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
	var collection Collection
	if err := readYAML(path, &collection); err != nil {
		return nil, err
	}
	return &collection, nil
}

// LoadWorkspace reads collection.yaml, environments/*.yaml, and requests/**/*.yaml.
func LoadWorkspace(workspaceDir string) (*Workspace, error) {
	return NewLoader(workspaceDir).LoadWorkspace()
}

// LoadWorkspace reads all collection data from the loader's workspace directory.
func (l *Loader) LoadWorkspace() (*Workspace, error) {
	collection, err := l.Load()
	if err != nil {
		return nil, err
	}

	workspace := &Workspace{
		Collection:       *collection,
		Environments:     make(map[string]Environment),
		EnvironmentFiles: make(map[string]string),
	}

	environmentFiles, err := yamlFiles(filepath.Join(l.WorkspaceDir, "environments"))
	if err != nil {
		return nil, fmt.Errorf("scan environment files: %w", err)
	}
	for _, path := range environmentFiles {
		var environment Environment
		if err := readYAML(path, &environment); err != nil {
			return nil, err
		}
		if environment.Name == "" {
			return nil, fmt.Errorf("environment file %q has no name", path)
		}
		if _, exists := workspace.Environments[environment.Name]; exists {
			return nil, fmt.Errorf("duplicate environment name %q in file %q", environment.Name, path)
		}
		relativePath, err := filepath.Rel(l.WorkspaceDir, path)
		if err != nil {
			return nil, fmt.Errorf("make environment path relative for %q: %w", path, err)
		}
		workspace.Environments[environment.Name] = environment
		workspace.EnvironmentFiles[environment.Name] = filepath.ToSlash(relativePath)
	}

	requestFiles, err := yamlFiles(filepath.Join(l.WorkspaceDir, "requests"))
	if err != nil {
		return nil, fmt.Errorf("scan request files: %w", err)
	}
	for _, path := range requestFiles {
		var request RequestSpec
		if err := readYAML(path, &request); err != nil {
			return nil, err
		}
		relativePath, err := filepath.Rel(l.WorkspaceDir, path)
		if err != nil {
			return nil, fmt.Errorf("make request path relative for %q: %w", path, err)
		}
		workspace.Requests = append(workspace.Requests, WorkspaceRequest{
			RequestSpec:  request,
			RelativePath: filepath.ToSlash(relativePath),
		})
	}

	return workspace, nil
}

func readYAML(path string, target any) error {
	data, err := os.ReadFile(path)
	if err != nil {
		return fmt.Errorf("read YAML file %q: %w", path, err)
	}

	decoder := yaml.NewDecoder(bytes.NewReader(data))
	decoder.KnownFields(true)
	if err := decoder.Decode(target); err != nil {
		return fmt.Errorf("parse YAML file %q: %w", path, err)
	}
	return nil
}

func yamlFiles(root string) ([]string, error) {
	info, err := os.Stat(root)
	if os.IsNotExist(err) {
		return nil, nil
	}
	if err != nil {
		return nil, fmt.Errorf("inspect %q: %w", root, err)
	}
	if !info.IsDir() {
		return nil, fmt.Errorf("%q is not a directory", root)
	}

	var files []string
	err = filepath.WalkDir(root, func(path string, entry os.DirEntry, walkErr error) error {
		if walkErr != nil {
			return walkErr
		}
		if entry.IsDir() {
			return nil
		}
		switch strings.ToLower(filepath.Ext(path)) {
		case ".yaml", ".yml":
			files = append(files, path)
		}
		return nil
	})
	if err != nil {
		return nil, fmt.Errorf("walk %q: %w", root, err)
	}
	sort.Strings(files)
	return files, nil
}
