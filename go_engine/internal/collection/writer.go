package collection

import (
	"bytes"
	"errors"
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

// ValidateCollection checks that a collection definition is valid before writing collection.yaml.
func ValidateCollection(col *Collection) error {
	if col == nil {
		return fmt.Errorf("collection is required")
	}

	col.Name = strings.TrimSpace(col.Name)
	col.Description = strings.TrimSpace(col.Description)
	col.SchemaVersion = strings.TrimSpace(col.SchemaVersion)
	if col.Name == "" {
		return fmt.Errorf("collection name is required")
	}
	if col.SchemaVersion == "" {
		col.SchemaVersion = "1"
	}
	return nil
}

// SaveCollection validates and atomically writes the root workspaceDir/collection.yaml,
// preserving existing defaults if collection.yaml already exists.
func SaveCollection(workspaceDir string, col Collection) error {
	return SaveCollectionByID(workspaceDir, "", col)
}

// CreateCollection creates a new collection in workspaceDir and returns its collection ID
// ("" if created at the root collection.yaml, or "<slug>" under collections/<slug>/).
func CreateCollection(workspaceDir string, col Collection) (string, error) {
	if strings.TrimSpace(workspaceDir) == "" {
		return "", fmt.Errorf("workspace directory is required")
	}
	if err := ValidateCollection(&col); err != nil {
		return "", err
	}

	absWorkspace, err := filepath.Abs(workspaceDir)
	if err != nil {
		return "", fmt.Errorf("resolve workspace directory: %w", err)
	}

	rootCollectionPath := filepath.Join(absWorkspace, "collection.yaml")
	_, rootErr := os.Stat(rootCollectionPath)
	collectionsEntries, _ := os.ReadDir(filepath.Join(absWorkspace, "collections"))
	if os.IsNotExist(rootErr) && len(collectionsEntries) == 0 {
		if err := SaveCollectionByID(absWorkspace, "", col); err != nil {
			return "", err
		}
		return "", nil
	}

	baseSlug := slugify(col.Name)
	if baseSlug == "" {
		baseSlug = "collection"
	}
	collectionsDir := filepath.Join(absWorkspace, "collections")
	candidate := baseSlug
	for suffix := 2; ; suffix++ {
		if _, statErr := os.Stat(filepath.Join(collectionsDir, candidate)); os.IsNotExist(statErr) {
			break
		}
		candidate = fmt.Sprintf("%s-%d", baseSlug, suffix)
	}

	if err := SaveCollectionByID(absWorkspace, candidate, col); err != nil {
		return "", err
	}
	if err := os.MkdirAll(filepath.Join(collectionsDir, candidate, "requests"), 0o755); err != nil {
		return "", fmt.Errorf("create collection requests directory: %w", err)
	}
	return candidate, nil
}

// SaveCollectionByID validates and atomically writes collection.yaml for root ("")
// or collections/<id>/collection.yaml, preserving existing defaults.
func SaveCollectionByID(workspaceDir, collectionID string, col Collection) error {
	if strings.TrimSpace(workspaceDir) == "" {
		return fmt.Errorf("workspace directory is required")
	}
	cleanID, err := validateCollectionID(collectionID)
	if err != nil {
		return err
	}
	requestedSchema := strings.TrimSpace(col.SchemaVersion)
	if err := ValidateCollection(&col); err != nil {
		return err
	}

	absWorkspace, err := filepath.Abs(workspaceDir)
	if err != nil {
		return fmt.Errorf("resolve workspace directory: %w", err)
	}
	colDir := collectionRootDir(absWorkspace, cleanID)
	collectionPath := filepath.Join(colDir, "collection.yaml")

	var toWrite Collection
	if existing, loadErr := NewLoader(colDir).Load(); loadErr == nil {
		toWrite = *existing
		toWrite.Name = col.Name
		toWrite.Description = col.Description
		if requestedSchema != "" {
			toWrite.SchemaVersion = col.SchemaVersion
		} else if strings.TrimSpace(toWrite.SchemaVersion) == "" {
			toWrite.SchemaVersion = col.SchemaVersion
		}
	} else if errors.Is(loadErr, os.ErrNotExist) {
		toWrite = col
	} else {
		return loadErr
	}

	encoded, err := encodeYAML(toWrite)
	if err != nil {
		return fmt.Errorf("encode collection YAML: %w", err)
	}
	if err := writeFileAtomic(collectionPath, encoded, 0o644); err != nil {
		return fmt.Errorf("write collection.yaml: %w", err)
	}
	return nil
}

// DeleteCollection removes root collection.yaml and root requests/ while preserving environments and sub-collections.
func DeleteCollection(workspaceDir string) error {
	return DeleteCollectionByID(workspaceDir, "")
}

// DeleteCollectionByID deletes the root collection ("") or collections/<id>/ cleanly.
func DeleteCollectionByID(workspaceDir, collectionID string) error {
	if strings.TrimSpace(workspaceDir) == "" {
		return fmt.Errorf("workspace directory is required")
	}
	cleanID, err := validateCollectionID(collectionID)
	if err != nil {
		return err
	}
	absWorkspace, err := filepath.Abs(workspaceDir)
	if err != nil {
		return fmt.Errorf("resolve workspace directory: %w", err)
	}

	if cleanID == "" {
		collectionPath := filepath.Join(absWorkspace, "collection.yaml")
		if err := os.Remove(collectionPath); err != nil && !errors.Is(err, os.ErrNotExist) {
			return fmt.Errorf("remove collection.yaml: %w", err)
		}
		requestsDir := filepath.Join(absWorkspace, "requests")
		if err := os.RemoveAll(requestsDir); err != nil {
			return fmt.Errorf("remove requests directory: %w", err)
		}
		return nil
	}

	subDir := collectionRootDir(absWorkspace, cleanID)
	if _, statErr := os.Stat(subDir); statErr != nil {
		return fmt.Errorf("collection %q: %w", cleanID, statErr)
	}
	if err := os.RemoveAll(subDir); err != nil {
		return fmt.Errorf("remove collection directory %q: %w", cleanID, err)
	}
	return nil
}

// CreateFolder creates a new folder inside a collection's requests directory or an existing parent folder.
func CreateFolder(workspaceDir, collectionID, parentPath, name string) (string, error) {
	if strings.TrimSpace(workspaceDir) == "" {
		return "", fmt.Errorf("workspace directory is required")
	}
	cleanID, err := validateCollectionID(collectionID)
	if err != nil {
		return "", err
	}
	folderName, err := validateFolderName(name)
	if err != nil {
		return "", err
	}

	var parentRel string
	trimmedParent := strings.TrimSpace(parentPath)
	if trimmedParent == "" {
		parentRel = collectionRequestsPrefix(cleanID)
	} else {
		cleanParent, _, _, resolveErr := resolveFolderPath(workspaceDir, trimmedParent)
		if resolveErr != nil {
			return "", resolveErr
		}
		parentRel = cleanParent
	}

	newRel := path.Join(parentRel, folderName)
	cleanNewRel, targetPath, _, err := resolveFolderPath(workspaceDir, newRel)
	if err != nil {
		return "", err
	}
	if _, statErr := os.Stat(targetPath); statErr == nil {
		return "", fmt.Errorf("folder %q already exists", cleanNewRel)
	} else if !errors.Is(statErr, os.ErrNotExist) {
		return "", fmt.Errorf("inspect folder %q: %w", cleanNewRel, statErr)
	}

	if err := os.MkdirAll(targetPath, 0o755); err != nil {
		return "", fmt.Errorf("create folder %q: %w", cleanNewRel, err)
	}
	return cleanNewRel, nil
}

// RenameFolder renames a folder inside a collection's requests tree, preserving all nested requests.
func RenameFolder(workspaceDir, folderPath, newName string) (string, error) {
	cleanRel, targetPath, _, err := resolveFolderPath(workspaceDir, folderPath)
	if err != nil {
		return "", err
	}
	validName, err := validateFolderName(newName)
	if err != nil {
		return "", err
	}

	info, err := os.Stat(targetPath)
	if err != nil {
		return "", fmt.Errorf("inspect folder %q: %w", cleanRel, err)
	}
	if !info.IsDir() {
		return "", fmt.Errorf("path %q is not a folder", cleanRel)
	}

	newRel := path.Join(path.Dir(cleanRel), validName)
	if newRel == cleanRel {
		return cleanRel, nil
	}
	cleanNewRel, newTargetPath, _, err := resolveFolderPath(workspaceDir, newRel)
	if err != nil {
		return "", err
	}
	if _, statErr := os.Stat(newTargetPath); statErr == nil {
		return "", fmt.Errorf("folder %q already exists", cleanNewRel)
	} else if !errors.Is(statErr, os.ErrNotExist) {
		return "", fmt.Errorf("inspect destination folder %q: %w", cleanNewRel, statErr)
	}

	if err := os.Rename(targetPath, newTargetPath); err != nil {
		return "", fmt.Errorf("rename folder %q to %q: %w", cleanRel, cleanNewRel, err)
	}
	return cleanNewRel, nil
}

// DeleteFolder permanently deletes a folder and all nested folders/requests inside it.
func DeleteFolder(workspaceDir, folderPath string) error {
	cleanRel, targetPath, _, err := resolveFolderPath(workspaceDir, folderPath)
	if err != nil {
		return err
	}
	info, err := os.Stat(targetPath)
	if err != nil {
		return fmt.Errorf("inspect folder %q: %w", cleanRel, err)
	}
	if !info.IsDir() {
		return fmt.Errorf("path %q is not a folder", cleanRel)
	}
	if err := os.RemoveAll(targetPath); err != nil {
		return fmt.Errorf("remove folder %q: %w", cleanRel, err)
	}
	return nil
}

// DeleteRequest removes one request YAML file inside a collection's requests/ tree.
func DeleteRequest(workspaceDir, relativePath string) error {
	cleanRel, targetPath, _, err := resolveRequestYAMLPath(workspaceDir, relativePath)
	if err != nil {
		return err
	}

	if err := os.Remove(targetPath); err != nil {
		return fmt.Errorf("remove request file %q: %w", cleanRel, err)
	}
	return nil
}

// SaveRequest validates and atomically writes a request YAML file under workspaceDir/requests/.
func SaveRequest(workspaceDir, relativePath string, spec RequestSpec) (string, error) {
	return SaveRequestAt(workspaceDir, "", "", relativePath, spec)
}

// SaveRequestAt validates and atomically writes a request YAML file inside a specific collection or folder.
func SaveRequestAt(workspaceDir, collectionID, folderPath, relativePath string, spec RequestSpec) (string, error) {
	if err := ValidateRequestSpec(&spec); err != nil {
		return "", err
	}
	cleanID, err := validateCollectionID(collectionID)
	if err != nil {
		return "", err
	}

	absWorkspace, err := filepath.Abs(workspaceDir)
	if err != nil {
		return "", fmt.Errorf("resolve workspace directory: %w", err)
	}

	var rel string
	trimmedRel := strings.TrimSpace(relativePath)
	if trimmedRel != "" {
		rel = trimmedRel
	} else {
		var dirRel string
		trimmedFolder := strings.TrimSpace(folderPath)
		if trimmedFolder != "" {
			cleanFolder, _, _, resolveErr := resolveFolderPath(absWorkspace, trimmedFolder)
			if resolveErr != nil {
				return "", resolveErr
			}
			dirRel = cleanFolder
		} else {
			dirRel = collectionRequestsPrefix(cleanID)
		}

		baseName := slugify(spec.ID)
		if baseName == "" {
			baseName = slugify(spec.Name)
		}
		if baseName == "" {
			baseName = "request"
		}

		candidate := baseName
		for suffix := 2; ; suffix++ {
			candidateRel := path.Join(dirRel, candidate+".yaml")
			candidateAbs := filepath.Join(absWorkspace, filepath.FromSlash(candidateRel))
			if _, statErr := os.Stat(candidateAbs); errors.Is(statErr, os.ErrNotExist) {
				rel = candidateRel
				break
			}
			candidate = fmt.Sprintf("%s-%d", baseName, suffix)
		}
	}

	cleanRel, targetPath, colDir, err := resolveRequestYAMLPath(absWorkspace, rel)
	if err != nil {
		return "", err
	}

	collectionPath := filepath.Join(colDir, "collection.yaml")
	if _, statErr := os.Stat(collectionPath); errors.Is(statErr, os.ErrNotExist) {
		defaultName := "My Collection"
		if cleanID != "" {
			defaultName = cleanID
		}
		if err := SaveCollectionByID(absWorkspace, collectionIDFromPath(cleanRel), Collection{SchemaVersion: "1", Name: defaultName}); err != nil {
			return "", err
		}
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

func validateCollectionID(id string) (string, error) {
	trimmed := strings.TrimSpace(id)
	if trimmed == "" {
		return "", nil
	}
	if trimmed == "." || trimmed == ".." || strings.ContainsAny(trimmed, `/\`) {
		return "", fmt.Errorf("invalid collection id %q", id)
	}
	return trimmed, nil
}

func collectionRootDir(absWorkspace, collectionID string) string {
	if collectionID == "" {
		return absWorkspace
	}
	return filepath.Join(absWorkspace, "collections", collectionID)
}

func collectionRequestsPrefix(collectionID string) string {
	if collectionID == "" {
		return "requests"
	}
	return path.Join("collections", collectionID, "requests")
}

func collectionIDFromPath(cleanRel string) string {
	if strings.HasPrefix(cleanRel, "collections/") {
		parts := strings.Split(cleanRel, "/")
		if len(parts) >= 2 {
			return parts[1]
		}
	}
	return ""
}

func validateFolderName(name string) (string, error) {
	trimmed := strings.TrimSpace(name)
	if trimmed == "" || trimmed == "." || trimmed == ".." || strings.ContainsAny(trimmed, `/\`) {
		return "", fmt.Errorf("invalid folder name %q", name)
	}
	return trimmed, nil
}

func resolveRequestYAMLPath(workspaceDir, relativePath string) (cleanRel, targetPath, collectionDir string, err error) {
	cleanRel, targetPath, collectionDir, err = resolveCollectionSubpath(workspaceDir, relativePath)
	if err != nil {
		return "", "", "", err
	}
	switch strings.ToLower(path.Ext(cleanRel)) {
	case ".yaml", ".yml":
		return cleanRel, targetPath, collectionDir, nil
	default:
		return "", "", "", fmt.Errorf("path %q must have a .yaml or .yml extension", relativePath)
	}
}

func resolveFolderPath(workspaceDir, relativePath string) (cleanRel, targetPath, collectionDir string, err error) {
	return resolveCollectionSubpath(workspaceDir, relativePath)
}

func resolveCollectionSubpath(workspaceDir, relativePath string) (cleanRel, targetPath, collectionDir string, err error) {
	if strings.TrimSpace(workspaceDir) == "" {
		return "", "", "", fmt.Errorf("workspace directory is required")
	}
	normalized := strings.ReplaceAll(strings.TrimSpace(relativePath), `\`, "/")
	if normalized == "" || strings.HasPrefix(normalized, "/") {
		return "", "", "", fmt.Errorf("invalid workspace-relative path %q", relativePath)
	}
	cleanRel = path.Clean(normalized)
	if cleanRel == "." || cleanRel == ".." || strings.HasPrefix(cleanRel, "../") {
		return "", "", "", fmt.Errorf("path %q escapes workspace directory", relativePath)
	}

	absWorkspace, err := filepath.Abs(workspaceDir)
	if err != nil {
		return "", "", "", fmt.Errorf("resolve workspace directory: %w", err)
	}

	parts := strings.Split(cleanRel, "/")
	var colID string
	switch {
	case parts[0] == "requests" && len(parts) >= 2:
		colID = ""
	case len(parts) >= 4 && parts[0] == "collections" && parts[2] == "requests":
		colID = parts[1]
		if colID == "" || colID == "." || colID == ".." {
			return "", "", "", fmt.Errorf("invalid collection segment in path %q", relativePath)
		}
	default:
		return "", "", "", fmt.Errorf("path %q must reside inside a collection requests/ directory", relativePath)
	}

	collectionDir = collectionRootDir(absWorkspace, colID)
	absRequestsDir := filepath.Join(collectionDir, "requests")
	targetPath = filepath.Join(absWorkspace, filepath.FromSlash(cleanRel))
	relCheck, err := filepath.Rel(absRequestsDir, targetPath)
	if err != nil || relCheck == "." || relCheck == ".." || strings.HasPrefix(relCheck, ".."+string(filepath.Separator)) {
		return "", "", "", fmt.Errorf("path %q escapes requests/", relativePath)
	}
	return cleanRel, targetPath, collectionDir, nil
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
