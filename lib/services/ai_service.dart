import 'dart:async';

import 'package:firebase_ai/firebase_ai.dart';

class AiException implements Exception {
  const AiException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// The UI only talks to this interface, so tests can pass a fake.
abstract class AiService {
  Future<String> ask(String prompt);
}

// Model name comes from --dart-define-from-file=env.json (git-ignored).
const _envModel = String.fromEnvironment('AI_MODEL');
const aiModel = _envModel == '' ? 'gemini-3.8-flash' : _envModel;

/// User-facing message when [error] is worth retrying, otherwise null.
String? transientMessage(Object error, int attempts) {
  if (error is TimeoutException) {
    return 'Request timed out after $attempts tries. Please try again.';
  }
  final s = '$error'.toLowerCase();
  if (s.contains('429') ||
      s.contains('quota') ||
      s.contains('resource_exhausted') ||
      s.contains('rate limit')) {
    return 'Too many requests, please wait a minute and try again.';
  }
  if (s.contains('503') ||
      s.contains('overloaded') ||
      s.contains('demand') ||
      s.contains('unavailable')) {
    return 'The AI model is busy right now (high demand). '
        'Please try again in a minute.';
  }
  return null;
}

/// Runs [request] up to [attempts] times while it fails with a transient
/// error (timeout, rate limit, model overloaded), waiting 1 s, 2 s, ...
/// between tries. Any other error fails at once.
Future<T> withRetry<T>(
  Future<T> Function() request, {
  int attempts = 3,
  Duration baseDelay = const Duration(seconds: 1),
}) async {
  for (var attempt = 1; ; attempt++) {
    try {
      return await request();
    } catch (e) {
      final message = transientMessage(e, attempts);
      if (message == null) throw AiException('AI service error: $e');
      if (attempt == attempts) throw AiException(message);
      await Future<void>.delayed(baseDelay * (1 << (attempt - 1)));
    }
  }
}

/// Calls Gemini through Firebase AI Logic: no API key lives in the app.
class GeminiAiService implements AiService {
  GeminiAiService({this.timeout = const Duration(seconds: 20)});

  /// Per attempt, so the worst case is 3 x timeout plus 3 s of back-off.
  final Duration timeout;
  late final _model = FirebaseAI.googleAI().generativeModel(model: aiModel);

  @override
  Future<String> ask(String prompt) async {
    final res = await withRetry(
      () => _model.generateContent([Content.text(prompt)]).timeout(timeout),
    );
    final text = res.text?.trim() ?? '';
    if (text.isEmpty) throw const AiException('No answer returned.');
    return text;
  }
}
