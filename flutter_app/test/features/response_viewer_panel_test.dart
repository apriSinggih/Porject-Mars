import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mars_flutter_app/features/response_viewer/response_viewer_panel.dart';
import 'package:mars_flutter_app/shared/models/api_models.dart';

void main() {
  testWidgets(
    'pretty-prints JSON, switches to raw, and copies summary & body to clipboard',
    (tester) async {
      String? copiedText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      const response = ResponseDto(
        status: 200,
        statusText: 'OK',
        headers: {
          'Content-Type': ['application/json'],
        },
        body: '{"ok":true,"count":2}',
        bodySizeBytes: 21,
        timingMetrics: TimingMetricsDto(
          totalMs: 12.5,
          dnsLookupMs: 1.0,
          tcpConnectionMs: 2.0,
          tlsHandshakeMs: 3.0,
          ttfbMs: 9.0,
          serverProcessingMs: 3.0,
          contentTransferMs: 3.5,
        ),
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ResponseViewerPanel(
              response: response,
              isLoading: false,
              error: null,
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('timing-visual-bar')), findsOneWidget);
      expect(find.text('JSON'), findsOneWidget);

      final prettyText = tester.widget<SelectableText>(
        find.byKey(const Key('response-body-text')),
      );
      expect(prettyText.data, '{\n  "ok": true,\n  "count": 2\n}');

      await tester.tap(find.byKey(const Key('copy-response-summary-button')));
      await tester.pump();
      expect(copiedText, contains('Status: 200 OK'));
      expect(copiedText, contains('Total 12.5 ms'));

      await tester.tap(find.text('Raw'));
      await tester.pumpAndSettle();
      final rawText = tester.widget<SelectableText>(
        find.byKey(const Key('response-body-text')),
      );
      expect(rawText.data, '{"ok":true,"count":2}');

      await tester.tap(find.byKey(const Key('copy-response-body-button')));
      await tester.pump();
      expect(copiedText, '{"ok":true,"count":2}');
    },
  );

  testWidgets(
    'warns and truncates large response body with opt-in Show Full and Format Anyway',
    (tester) async {
      final largeJson = '{"data":"${'a' * 400}"}';
      final response = ResponseDto(
        status: 200,
        statusText: 'OK',
        headers: const {},
        body: largeJson,
        bodySizeBytes: largeJson.length,
        timingMetrics: const TimingMetricsDto(
          totalMs: 8.0,
          dnsLookupMs: 0,
          tcpConnectionMs: 0,
          tlsHandshakeMs: 0,
          ttfbMs: 5.0,
          serverProcessingMs: 5.0,
          contentTransferMs: 3.0,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ResponseViewerPanel(
              response: response,
              isLoading: false,
              error: null,
              prettyPrintLimitBytes: 100,
              previewLimitBytes: 120,
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('large-response-warning')), findsOneWidget);
      expect(find.byKey(const Key('show-full-body-button')), findsOneWidget);
      expect(find.byKey(const Key('format-large-json-button')), findsOneWidget);

      final previewText = tester.widget<SelectableText>(
        find.byKey(const Key('response-body-text')),
      );
      expect(previewText.data?.length, 120);

      await tester.tap(find.byKey(const Key('show-full-body-button')));
      await tester.pumpAndSettle();

      final fullText = tester.widget<SelectableText>(
        find.byKey(const Key('response-body-text')),
      );
      expect(fullText.data, largeJson);

      await tester.tap(find.byKey(const Key('format-large-json-button')));
      await tester.pumpAndSettle();

      final formattedText = tester.widget<SelectableText>(
        find.byKey(const Key('response-body-text')),
      );
      expect(formattedText.data, contains('\n  "data":'));
      expect(find.byKey(const Key('large-response-warning')), findsNothing);
    },
  );
}
