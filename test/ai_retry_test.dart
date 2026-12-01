import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:service_hub/services/ai_service.dart';

/// Fails with [errors] in order, then answers 'ok'.
Future<String> Function() flaky(List<Object> errors, List<int> calls) {
  return () async {
    calls.add(1);
    if (calls.length <= errors.length) throw errors[calls.length - 1];
    return 'ok';
  };
}

Future<String> run(Future<String> Function() request) =>
    withRetry(request, baseDelay: Duration.zero);

void main() {
  test('succeeds on the third try after timeout and high demand', () async {
    final calls = <int>[];
    final result = await run(
      flaky([
        TimeoutException('slow'),
        Exception('503 This model is experiencing high demand'),
      ], calls),
    );
    expect(result, 'ok');
    expect(calls.length, 3);
  });

  test('three timeouts give a timed-out error', () async {
    final calls = <int>[];
    await expectLater(
      run(flaky(List.filled(3, TimeoutException('slow')), calls)),
      throwsA(
        isA<AiException>().having(
          (e) => e.message,
          'message',
          'Request timed out after 3 tries. Please try again.',
        ),
      ),
    );
    expect(calls.length, 3);
  });

  test('three overload errors give a busy message', () async {
    final calls = <int>[];
    await expectLater(
      run(flaky(List.filled(3, Exception('The model is overloaded')), calls)),
      throwsA(
        isA<AiException>().having(
          (e) => e.message,
          'message',
          contains('high demand'),
        ),
      ),
    );
    expect(calls.length, 3);
  });

  test('rate limit is retried, then reported', () async {
    final calls = <int>[];
    await expectLater(
      run(flaky(List.filled(3, Exception('429 RESOURCE_EXHAUSTED')), calls)),
      throwsA(
        isA<AiException>().having(
          (e) => e.message,
          'message',
          contains('Too many requests'),
        ),
      ),
    );
    expect(calls.length, 3);
  });

  test('other errors fail at once without retrying', () async {
    final calls = <int>[];
    await expectLater(
      run(flaky([Exception('API key not valid')], calls)),
      throwsA(
        isA<AiException>().having(
          (e) => e.message,
          'message',
          'AI service error: Exception: API key not valid',
        ),
      ),
    );
    expect(calls.length, 1);
  });

  test('waits the delay the server suggests on a 429', () async {
    final calls = <int>[];
    final watch = Stopwatch()..start();
    final result = await run(
      flaky([
        Exception('429 RESOURCE_EXHAUSTED ... Please retry in 0.2s.'),
      ], calls),
    );
    expect(result, 'ok');
    expect(calls.length, 2);
    expect(watch.elapsedMilliseconds, greaterThanOrEqualTo(200));
  });

  test('stops at once when the server asks for more than maxWait', () async {
    final calls = <int>[];
    await expectLater(
      run(flaky([Exception('429 quota. Please retry in 41.3s.')], calls)),
      throwsA(
        isA<AiException>().having(
          (e) => e.message,
          'message',
          'Too many requests. Please try again in 42 s.',
        ),
      ),
    );
    expect(calls.length, 1);
  });

  test('daily limit (h/m/s hint) stops at once with hours to wait', () async {
    final calls = <int>[];
    await expectLater(
      run(
        flaky([
          Exception(
            '429 Generate content requests per day limit exceeded on Free '
            'Tier. Please retry in 15h57m29.799606916s.',
          ),
        ], calls),
      ),
      throwsA(
        isA<AiException>().having(
          (e) => e.message,
          'message',
          'Daily free AI limit reached. Please try again in about 16 h.',
        ),
      ),
    );
    expect(calls.length, 1);
  });

  test('parses minute and second hints', () {
    expect(
      suggestedDelay(Exception('Please retry in 2m5s.')),
      const Duration(seconds: 125),
    );
    expect(suggestedDelay(Exception('no hint here')), isNull);
  });

  test('back-off doubles between tries (1x then 2x base delay)', () async {
    final calls = <int>[];
    final watch = Stopwatch()..start();
    await withRetry(
      flaky([TimeoutException('a'), TimeoutException('b')], calls),
      baseDelay: const Duration(milliseconds: 50),
    );
    expect(calls.length, 3);
    expect(watch.elapsedMilliseconds, greaterThanOrEqualTo(150));
  });
}
