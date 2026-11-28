package collection

import (
	"regexp"
	"strings"
)

var variablePlaceholder = regexp.MustCompile(`\{\{\s*([^{}]+?)\s*\}\}`)

// InterpolateVariables replaces {{NAME}} placeholders using variables.
// Placeholders without a matching variable are left unchanged.
func InterpolateVariables(text string, variables map[string]string) string {
	return variablePlaceholder.ReplaceAllStringFunc(text, func(match string) string {
		name := strings.TrimSpace(variablePlaceholder.FindStringSubmatch(match)[1])
		if value, ok := variables[name]; ok {
			return value
		}
		return match
	})
}
