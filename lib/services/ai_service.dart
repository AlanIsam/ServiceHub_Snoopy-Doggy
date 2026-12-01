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

/// Calls Gemini through Firebase AI Logic: no API key lives in the app.
class GeminiAiService implements AiService {
  GeminiAiService({this.timeout = const Duration(seconds: 20)});

  final Duration timeout;
  late final _model = FirebaseAI.googleAI().generativeModel(model: aiModel);

  @override
  Future<String> ask(String prompt) async {
    GenerateContentResponse? res;
    // Back off 1 s, 2 s, 4 s on rate limits, then give up.
    for (var attempt = 0; res == null; attempt++) {
      try {
        res = await _model
            .generateContent([Content.text(prompt)])
            .timeout(timeout);
      } on TimeoutException {
        throw const AiException('Request timed out. Please try again.');
      } catch (e) {
        final rateLimited = '$e'.contains('429') || '$e'.contains('quota');
        if (!rateLimited) throw AiException('AI service error: $e');
        if (attempt == 2) {
          throw const AiException('Too many requests, please wait.');
        }
        await Future<void>.delayed(Duration(seconds: 1 << attempt));
      }
    }
    final text = res.text?.trim() ?? '';
    if (text.isEmpty) throw const AiException('No answer returned.');
    return text;
  }
}
