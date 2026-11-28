import 'package:flutter/material.dart';

const List<String> kSupportedHttpMethods = [
  'GET',
  'POST',
  'PUT',
  'PATCH',
  'DELETE',
];

Color httpMethodColor(String method, ColorScheme scheme) {
  return switch (method.toUpperCase()) {
    'GET' => const Color(0xFF15803D),
    'POST' => const Color(0xFFB45309),
    'PUT' => const Color(0xFF1D4ED8),
    'PATCH' => const Color(0xFF7E22CE),
    'DELETE' => scheme.error,
    _ => scheme.onSurfaceVariant,
  };
}

class HttpMethodBadge extends StatelessWidget {
  const HttpMethodBadge({
    super.key,
    required this.method,
    this.compact = false,
  });

  final String method;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final normalized = method.trim().isEmpty ? 'GET' : method.toUpperCase();
    final color = httpMethodColor(normalized, Theme.of(context).colorScheme);

    return Container(
      constraints: BoxConstraints(minWidth: compact ? 44 : 54),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 8,
        vertical: compact ? 2 : 3,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Text(
        normalized,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: color,
          fontSize: compact ? 10.5 : 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
          fontFamily: 'monospace',
        ),
      ),
    );
  }
}
