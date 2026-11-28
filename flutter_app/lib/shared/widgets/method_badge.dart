import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

const List<String> kSupportedHttpMethods = [
  'GET',
  'POST',
  'PUT',
  'PATCH',
  'DELETE',
];

Color httpMethodColor(
  String method,
  ColorScheme scheme, {
  AppClayColors? clay,
}) {
  return switch (method.toUpperCase()) {
    'GET' => clay?.successInk ?? AppPalette.success,
    'POST' => clay?.warningInk ?? AppPalette.warning,
    'PUT' => clay?.infoInk ?? AppPalette.info,
    'PATCH' => clay?.pinkInk ?? AppPalette.pinkInk,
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
    final color = httpMethodColor(
      normalized,
      Theme.of(context).colorScheme,
      clay: context.clay,
    );

    return Container(
      constraints: BoxConstraints(minWidth: compact ? 44 : 54),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 8,
        vertical: compact ? 2 : 3,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.35), width: 1.5),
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
