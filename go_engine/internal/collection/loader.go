package collection

import (
	"bytes"
	"errors"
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
	workspace := &Workspace{
		Environments:     make(map[string]Environment),
		EnvironmentFiles: make(map[string]string),
	}

	col, err := l.Load()
	if err != nil {
		if !errors.Is(err, os.ErrNotExist) {
			return nil, err
		}
	} else {
		workspace.HasCollection = true
		workspace.Collection = *col
		rootFolders, rootReqs, scanErr := l.scanRequestsDir(filepath.Join(l.WorkspaceDir, "requests"))
		if scanErr != nil {
			return nil, scanErr
		}
		workspace.Collections = append(workspace.Collections, WorkspaceCollection{
			ID:         "",
			Collection: *col,
			Folders:    rootFolders,
			Requests:   rootReqs,
		})
		workspace.Requests = append(workspace.Requests, rootReqs...)
	}

	if err := l.loadSubCollections(workspace); err != nil {
		return nil, err
	}

	if !workspace.HasCollection && len(workspace.Collections) > 0 {
		workspace.HasCollection = true
		workspace.Collection = workspace.Collections[0].Collection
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

	return workspace, nil
}

func (l *Loader) loadSubCollections(workspace *Workspace) error {
	collectionsDir := filepath.Join(l.WorkspaceDir, "collections")
	info, err := os.Stat(collectionsDir)
	if os.IsNotExist(err) {
		return nil
	}
	if err != nil {
		return fmt.Errorf("inspect %q: %w", collectionsDir, err)
	}
	if !info.IsDir() {
		return fmt.Errorf("%q is not a directory", collectionsDir)
	}

	entries, err := os.ReadDir(collectionsDir)
	if err != nil {
		return fmt.Errorf("read collections directory: %w", err)
	}

	var dirs []string
	for _, entry := range entries {
		if entry.IsDir() {
			dirs = append(dirs, entry.Name())
		}
	}
	sort.Strings(dirs)

	for _, id := range dirs {
		colDir := filepath.Join(collectionsDir, id)
		colFile := filepath.Join(colDir, "collection.yaml")
		if _, statErr := os.Stat(colFile); os.IsNotExist(statErr) {
			continue
		}
		var subCol Collection
		if err := readYAML(colFile, &subCol); err != nil {
			return err
		}
		subFolders, subReqs, err := l.scanRequestsDir(filepath.Join(colDir, "requests"))
		if err != nil {
			return err
		}
		workspace.Collections = append(workspace.Collections, WorkspaceCollection{
			ID:         id,
			Collection: subCol,
			Folders:    subFolders,
			Requests:   subReqs,
		})
		workspace.Requests = append(workspace.Requests, subReqs...)
	}
	return nil
}

func (l *Loader) scanRequestsDir(requestsRoot string) ([]string, []WorkspaceRequest, error) {
	info, err := os.Stat(requestsRoot)
	if os.IsNotExist(err) {
		return nil, nil, nil
	}
	if err != nil {
		return nil, nil, fmt.Errorf("inspect %q: %w", requestsRoot, err)
	}
	if !info.IsDir() {
		return nil, nil, fmt.Errorf("%q is not a directory", requestsRoot)
	}

	var folders []string
	var files []string
	err = filepath.WalkDir(requestsRoot, func(current string, entry os.DirEntry, walkErr error) error {
		if walkErr != nil {
			return walkErr
		}
		if current == requestsRoot {
			return nil
		}
		if entry.IsDir() {
			rel, relErr := filepath.Rel(l.WorkspaceDir, current)
			if relErr != nil {
				return fmt.Errorf("make folder path relative for %q: %w", current, relErr)
			}
			folders = append(folders, filepath.ToSlash(rel))
			return nil
		}
		switch strings.ToLower(filepath.Ext(current)) {
		case ".yaml", ".yml":
			files = append(files, current)
		}
		return nil
	})
	if err != nil {
		return nil, nil, fmt.Errorf("walk %q: %w", requestsRoot, err)
	}
	sort.Strings(folders)
	sort.Strings(files)

	requests := make([]WorkspaceRequest, 0, len(files))
	for _, filePath := range files {
		var request RequestSpec
		if err := readYAML(filePath, &request); err != nil {
			return nil, nil, err
		}
		rel, err := filepath.Rel(l.WorkspaceDir, filePath)
		if err != nil {
			return nil, nil, fmt.Errorf("make request path relative for %q: %w", filePath, err)
		}
		requests = append(requests, WorkspaceRequest{
			RequestSpec:  request,
			RelativePath: filepath.ToSlash(rel),
		})
	}
	return folders, requests, nil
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
