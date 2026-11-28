import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mars_flutter_app/core/engine_client.dart';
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

  testWidgets(
    'renders target server 404/500 as normal HTTP responses rather than app errors',
    (tester) async {
      const response = ResponseDto(
        status: 404,
        statusText: 'Not Found',
        headers: {
          'Content-Type': ['application/json'],
        },
        body: '{"error":"user not found"}',
        bodySizeBytes: 26,
        timingMetrics: TimingMetricsDto(
          totalMs: 6.2,
          dnsLookupMs: 0,
          tcpConnectionMs: 0,
          tlsHandshakeMs: 0,
          ttfbMs: 5.0,
          serverProcessingMs: 5.0,
          contentTransferMs: 1.2,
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

      expect(find.byKey(const Key('response-error-card')), findsNothing);
      expect(find.text('404 Not Found'), findsOneWidget);
      expect(find.byKey(const Key('response-body-text')), findsOneWidget);
    },
  );

  testWidgets(
    'shows concise actionable feedback and retry/restart actions for network and engine errors',
    (tester) async {
      var retried = false;
      var restarted = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ResponseViewerPanel(
              response: null,
              isLoading: false,
              error: const EngineClientException(
                type: EngineErrorType.network,
                message: 'Cannot connect to local Go engine at 127.0.0.1:8080.',
              ),
              onRetry: () => retried = true,
              onRestartEngine: () => restarted = true,
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('response-error-card')), findsOneWidget);
      expect(find.text('ENGINE RECOVERING'), findsOneWidget);
      expect(find.text('Local Go Engine Unreachable'), findsOneWidget);
      expect(find.byKey(const Key('error-action-hint')), findsOneWidget);

      await tester.tap(find.byKey(const Key('error-retry-button')));
      await tester.tap(find.byKey(const Key('error-restart-engine-button')));
      expect(retried, isTrue);
      expect(restarted, isTrue);
    },
  );
}
