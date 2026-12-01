// Vibe Coding Task 7: success, error and timeout cases with a fake AI service.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:service_hub/pages/ai_page.dart';
import 'package:service_hub/services/ai_service.dart';

import 'fake_ai_service.dart';

Future<void> ask(WidgetTester tester, AiService ai, String prompt) async {
  await tester.pumpWidget(MaterialApp(home: AiPage(ai: ai)));
  await tester.enterText(find.byType(TextField), prompt);
  await tester.tap(find.text('Send'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows answer on success', (tester) async {
    await ask(tester, FakeAiService(reply: 'Hello from fake AI'), 'Hi');
    expect(find.text('Hello from fake AI'), findsOneWidget);
  });

  testWidgets('shows friendly error and Retry on failure', (tester) async {
    await ask(
      tester,
      FakeAiService(error: const AiException('AI service error: boom')),
      'Hi',
    );
    expect(find.text('AI service error: boom'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('shows timeout message', (tester) async {
    final ai = FakeAiService(
      error: const AiException('Request timed out. Please try again.'),
    );
    await ask(tester, ai, 'Hi');
    expect(find.textContaining('timed out'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(ai.calls, 2);
  });

  testWidgets('empty prompt shows a hint and makes no request', (tester) async {
    final ai = FakeAiService(reply: 'unused');
    await ask(tester, ai, '   ');
    expect(find.text('Type a question first.'), findsOneWidget);
    expect(ai.calls, 0);
  });

  testWidgets('Send is disabled while loading', (tester) async {
    final ai = _SlowAi();
    await tester.pumpWidget(MaterialApp(home: AiPage(ai: ai)));
    await tester.enterText(find.byType(TextField), 'Hi');
    await tester.tap(find.text('Send'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.text('Send'));
    await tester.pump(const Duration(seconds: 1));
    expect(ai.calls, 1);
    expect(find.text('slow answer'), findsOneWidget);
  });

  test('AiException prints its message', () {
    expect(
      '${const AiException('No answer returned.')}',
      'No answer returned.',
    );
  });
}

class _SlowAi implements AiService {
  int calls = 0;

  @override
  Future<String> ask(String prompt) async {
    calls++;
    await Future<void>.delayed(const Duration(milliseconds: 500));
    return 'slow answer';
  }
}
