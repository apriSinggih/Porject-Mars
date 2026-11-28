package collection

import (
	"bytes"
	"fmt"
	"os"
	"path"
	"path/filepath"
	"strings"
	"time"
	"unicode"

	"gopkg.in/yaml.v3"
)

var allowedHTTPMethods = map[string]struct{}{
	"GET":     {},
	"POST":    {},
	"PUT":     {},
	"PATCH":   {},
	"DELETE":  {},
	"HEAD":    {},
	"OPTIONS": {},
}

// ValidateRequestSpec checks that a request definition is complete and safe to write to YAML.
func ValidateRequestSpec(spec *RequestSpec) error {
	if spec == nil {
		return fmt.Errorf("request is required")
	}

	spec.ID = strings.TrimSpace(spec.ID)
	spec.Name = strings.TrimSpace(spec.Name)
	spec.Method = strings.ToUpper(strings.TrimSpace(spec.Method))
	spec.URL = strings.TrimSpace(spec.URL)

	if spec.Method == "" {
		return fmt.Errorf("request method is required")
	}
	if _, ok := allowedHTTPMethods[spec.Method]; !ok {
		return fmt.Errorf("unsupported HTTP method %q", spec.Method)
	}
	if spec.URL == "" {
		return fmt.Errorf("request URL is required")
	}

	for i := range spec.QueryParams {
		spec.QueryParams[i].Key = strings.TrimSpace(spec.QueryParams[i].Key)
		if spec.QueryParams[i].Key == "" {
			return fmt.Errorf("query parameter at index %d has an empty key", i)
		}
	}
	for i := range spec.Headers {
		spec.Headers[i].Key = strings.TrimSpace(spec.Headers[i].Key)
		if spec.Headers[i].Key == "" {
			return fmt.Errorf("header at index %d has an empty key", i)
		}
	}

	spec.Body.Type = strings.ToLower(strings.TrimSpace(spec.Body.Type))
	spec.Body.Mode = strings.ToLower(strings.TrimSpace(spec.Body.Mode))
	if spec.Body.Type == "none" || spec.Body.Mode == "none" {
		spec.Body = RequestBody{}
	}
	switch spec.Body.Type {
	case "", "text", "json", "raw":
	default:
		return fmt.Errorf("unsupported request body type %q", spec.Body.Type)
	}
	switch spec.Body.Mode {
	case "", "raw", "json", "text":
	default:
		return fmt.Errorf("unsupported request body mode %q", spec.Body.Mode)
	}

	spec.Options.Timeout = strings.TrimSpace(spec.Options.Timeout)
	if spec.Options.Timeout != "" {
		timeout, err := time.ParseDuration(spec.Options.Timeout)
		if err != nil {
			return fmt.Errorf("invalid request timeout %q: %w", spec.Options.Timeout, err)
		}
		if timeout < 0 {
			return fmt.Errorf("request timeout must not be negative: %q", spec.Options.Timeout)
		}
	}

	return nil
}

// ValidateEnvironment checks that an environment definition is valid before writing to YAML.
func ValidateEnvironment(env *Environment) error {
	if env == nil {
		return fmt.Errorf("environment is required")
	}

	env.Name = strings.TrimSpace(env.Name)
	env.SchemaVersion = strings.TrimSpace(env.SchemaVersion)
	if env.Name == "" {
		return fmt.Errorf("environment name is required")
	}
	if strings.ContainsAny(env.Name, `/\`) {
		return fmt.Errorf("environment name %q must not contain path separators", env.Name)
	}
	if env.SchemaVersion == "" {
		env.SchemaVersion = "1"
	}

	cleaned := make(map[string]string, len(env.Variables))
	for rawKey, value := range env.Variables {
		key := strings.TrimSpace(rawKey)
		if key == "" {
			return fmt.Errorf("environment variable name must not be empty")
		}
		if strings.Contains(key, "{{") || strings.Contains(key, "}}") {
			return fmt.Errorf("environment variable name %q must not contain template delimiters", key)
		}
		cleaned[key] = value
	}
	env.Variables = cleaned
	return nil
}

// SaveRequest validates and atomically writes a request YAML file under workspaceDir/requests/.
func SaveRequest(workspaceDir, relativePath string, spec RequestSpec) (string, error) {
	if err := ValidateRequestSpec(&spec); err != nil {
		return "", err
	}

	rel := strings.TrimSpace(relativePath)
	if rel == "" {
		baseName := slugify(spec.ID)
		if baseName == "" {
			baseName = slugify(spec.Name)
		}
		if baseName == "" {
			baseName = "request"
		}
		rel = path.Join("requests", baseName+".yaml")
	}

	cleanRel, targetPath, err := resolveSubdirYAMLPath(workspaceDir, "requests", rel)
	if err != nil {
		return "", err
	}

	encoded, err := encodeYAML(spec)
	if err != nil {
		return "", fmt.Errorf("encode request YAML: %w", err)
	}
	if err := writeFileAtomic(targetPath, encoded, 0o644); err != nil {
		return "", fmt.Errorf("write request file %q: %w", cleanRel, err)
	}
	return cleanRel, nil
}

// SaveEnvironment validates and atomically writes an environment YAML file under workspaceDir/environments/.
func SaveEnvironment(workspaceDir, relativePath string, env Environment) (string, error) {
	if err := ValidateEnvironment(&env); err != nil {
		return "", err
	}

	rel := strings.TrimSpace(relativePath)
	if rel == "" {
		baseName := slugify(env.Name)
		if baseName == "" {
			return "", fmt.Errorf("cannot derive filename from environment name %q", env.Name)
		}
		rel = path.Join("environments", baseName+".yaml")
	}

	cleanRel, targetPath, err := resolveSubdirYAMLPath(workspaceDir, "environments", rel)
	if err != nil {
		return "", err
	}

	encoded, err := encodeYAML(env)
	if err != nil {
		return "", fmt.Errorf("encode environment YAML: %w", err)
	}
	if err := writeFileAtomic(targetPath, encoded, 0o600); err != nil {
		return "", fmt.Errorf("write environment file %q: %w", cleanRel, err)
	}
	return cleanRel, nil
}

func resolveSubdirYAMLPath(workspaceDir, subdir, relativePath string) (string, string, error) {
	if strings.TrimSpace(workspaceDir) == "" {
		return "", "", fmt.Errorf("workspace directory is required")
	}
	normalized := strings.ReplaceAll(strings.TrimSpace(relativePath), `\`, "/")
	if normalized == "" || strings.HasPrefix(normalized, "/") {
		return "", "", fmt.Errorf("invalid workspace-relative path %q", relativePath)
	}
	cleanRel := path.Clean(normalized)
	if cleanRel == "." || cleanRel == ".." || strings.HasPrefix(cleanRel, "../") {
		return "", "", fmt.Errorf("path %q escapes workspace directory", relativePath)
	}
	prefix := subdir + "/"
	if !strings.HasPrefix(cleanRel, prefix) || cleanRel == subdir {
		return "", "", fmt.Errorf("path %q must reside inside %s/", relativePath, subdir)
	}
	switch strings.ToLower(path.Ext(cleanRel)) {
	case ".yaml", ".yml":
	default:
		return "", "", fmt.Errorf("path %q must have a .yaml or .yml extension", relativePath)
	}

	absWorkspace, err := filepath.Abs(workspaceDir)
	if err != nil {
		return "", "", fmt.Errorf("resolve workspace directory: %w", err)
	}
	targetPath := filepath.Join(absWorkspace, filepath.FromSlash(cleanRel))
	absSubdir := filepath.Join(absWorkspace, subdir)
	relCheck, err := filepath.Rel(absSubdir, targetPath)
	if err != nil || relCheck == ".." || strings.HasPrefix(relCheck, ".."+string(filepath.Separator)) {
		return "", "", fmt.Errorf("path %q escapes %s/", relativePath, subdir)
	}

	return cleanRel, targetPath, nil
}

func encodeYAML(value any) ([]byte, error) {
	var buf bytes.Buffer
	encoder := yaml.NewEncoder(&buf)
	encoder.SetIndent(2)
	if err := encoder.Encode(value); err != nil {
		_ = encoder.Close()
		return nil, err
	}
	if err := encoder.Close(); err != nil {
		return nil, err
	}
	return buf.Bytes(), nil
}

func writeFileAtomic(targetPath string, data []byte, perm os.FileMode) error {
	dir := filepath.Dir(targetPath)
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return fmt.Errorf("create parent directory: %w", err)
	}

	tmpFile, err := os.CreateTemp(dir, ".mars-write-*.tmp")
	if err != nil {
		return fmt.Errorf("create temporary file: %w", err)
	}
	tmpPath := tmpFile.Name()
	cleanup := true
	defer func() {
		if cleanup {
			_ = os.Remove(tmpPath)
		}
	}()

	if err := tmpFile.Chmod(perm); err != nil {
		_ = tmpFile.Close()
		return fmt.Errorf("set temporary file permissions: %w", err)
	}
	if _, err := tmpFile.Write(data); err != nil {
		_ = tmpFile.Close()
		return fmt.Errorf("write temporary file: %w", err)
	}
	if err := tmpFile.Sync(); err != nil {
		_ = tmpFile.Close()
		return fmt.Errorf("sync temporary file: %w", err)
	}
	if err := tmpFile.Close(); err != nil {
		return fmt.Errorf("close temporary file: %w", err)
	}
	if err := os.Rename(tmpPath, targetPath); err != nil {
		return fmt.Errorf("replace target file: %w", err)
	}
	cleanup = false
	return nil
}

func slugify(value string) string {
	var b strings.Builder
	lastDash := false
	for _, r := range strings.ToLower(strings.TrimSpace(value)) {
		switch {
		case unicode.IsLetter(r) || unicode.IsDigit(r):
			b.WriteRune(r)
			lastDash = false
		case r == '-' || r == '_' || unicode.IsSpace(r):
			if b.Len() > 0 && !lastDash {
				b.WriteByte('-')
				lastDash = true
			}
		}
	}
	return strings.Trim(b.String(), "-")
}
