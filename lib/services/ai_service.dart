import 'dart:async';
import 'dart:convert';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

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

final _retryIn = RegExp(
  r'retry in (?:(\d+)h)?(?:(\d+)m)?(\d+(?:\.\d+)?)s',
  caseSensitive: false,
);

/// The wait the server asks for on a 429, e.g. "Please retry in 23.98s"
/// (per-minute limit) or "Please retry in 15h57m29.8s" (daily limit).
Duration? suggestedDelay(Object error) {
  final m = _retryIn.firstMatch('$error');
  if (m == null) return null;
  final seconds =
      int.parse(m[1] ?? '0') * 3600 +
      int.parse(m[2] ?? '0') * 60 +
      double.parse(m[3]!);
  return Duration(milliseconds: (seconds * 1000).ceil());
}

/// "42 s", "3 min" or "16 h", rounded up.
String _friendly(Duration d) {
  final s = (d.inMilliseconds / 1000).ceil();
  if (s < 60) return '$s s';
  if (s < 3600) return '${(s / 60).ceil()} min';
  return '${(s / 3600).ceil()} h';
}

/// Runs [request] up to [attempts] times while it fails with a transient
/// error (timeout, rate limit, model overloaded). Between tries it waits the
/// delay the server suggests, else 1 s, 2 s, ... If the server asks for more
/// than [maxWait], it stops at once. Any other error fails at once.
Future<T> withRetry<T>(
  Future<T> Function() request, {
  int attempts = 3,
  Duration baseDelay = const Duration(seconds: 1),
  Duration maxWait = const Duration(seconds: 30),
}) async {
  for (var attempt = 1; ; attempt++) {
    try {
      return await request();
    } catch (e) {
      if (e is AiException) rethrow; // already user-facing
      final message = transientMessage(e, attempts);
      if (message == null) throw AiException('AI service error: $e');
      final hint = suggestedDelay(e);
      if (attempt == attempts || (hint != null && hint > maxWait)) {
        if (hint == null) throw AiException(message);
        final wait = _friendly(hint);
        throw AiException(
          '$e'.contains('per day')
              ? 'Daily free AI limit reached. Please try again in about $wait.'
              : 'Too many requests. Please try again in $wait.',
        );
      }
      await Future<void>.delayed(hint ?? baseDelay * (1 << (attempt - 1)));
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

// Set AI_PROXY_URL in env.json to use your own Gemini key via proxy/.
const aiProxyUrl = String.fromEnvironment('AI_PROXY_URL');

/// Calls our proxy (Lesson 09 option 2). The Gemini key stays on the
/// proxy; the app only sends the user's Firebase ID token.
class ProxyAiService implements AiService {
  ProxyAiService({
    required this.url,
    required this.auth,
    http.Client? client,
    this.timeout = const Duration(seconds: 20),
    this.baseDelay = const Duration(seconds: 1),
  }) : _client = client ?? http.Client();

  final Uri url;
  final FirebaseAuth auth;
  final http.Client _client;
  final Duration timeout;
  final Duration baseDelay;

  @override
  Future<String> ask(String prompt) async {
    final token = await auth.currentUser?.getIdToken();
    if (token == null) throw const AiException('Please log in again.');
    return withRetry(() async {
      final http.Response res;
      try {
        res = await _client
            .post(
              url,
              headers: {
                'Authorization': 'Bearer $token',
                'Content-Type': 'application/json',
              },
              body: jsonEncode({'prompt': prompt}),
            )
            .timeout(timeout);
      } on http.ClientException {
        throw AiException(
          'Cannot reach the AI proxy at $url. Is it running (npm start in proxy/)?',
        );
      }
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      // Status in the text so withRetry can spot 429 / 503.
      if (res.statusCode != 200) {
        throw Exception('${res.statusCode} ${body['error']}');
      }
      final text = (body['text'] as String? ?? '').trim();
      if (text.isEmpty) throw const AiException('No answer returned.');
      return text;
    }, baseDelay: baseDelay);
  }
}
