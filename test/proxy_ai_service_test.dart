import 'dart:convert';

import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:service_hub/services/ai_service.dart';

final url = Uri.parse('http://localhost:8787/ask');

ProxyAiService service(MockClient client, {bool signedIn = true}) =>
    ProxyAiService(
      url: url,
      auth: MockFirebaseAuth(
        signedIn: signedIn,
        mockUser: MockUser(uid: 'u1'),
      ),
      client: client,
      baseDelay: Duration.zero,
    );

http.Response json(int status, Map<String, Object> body) =>
    http.Response(jsonEncode(body), status);

void main() {
  test('sends the prompt with the ID token and returns the answer', () async {
    late http.Request sent;
    final ai = service(
      MockClient((req) async {
        sent = req;
        return json(200, {'text': ' Hello from proxy '});
      }),
    );
    expect(await ai.ask('Hi'), 'Hello from proxy');
    expect(sent.url, url);
    expect(sent.headers['Authorization'], startsWith('Bearer '));
    expect(jsonDecode(sent.body), {'prompt': 'Hi'});
  });

  test('signed-out user is told to log in, no request sent', () async {
    var calls = 0;
    final ai = service(
      MockClient((_) async => (calls++, json(200, {'text': 'x'})).$2),
      signedIn: false,
    );
    await expectLater(
      ai.ask('Hi'),
      throwsA(
        isA<AiException>().having(
          (e) => e.message,
          'message',
          contains('log in'),
        ),
      ),
    );
    expect(calls, 0);
  });

  test('503 high demand is retried, then succeeds', () async {
    var calls = 0;
    final ai = service(
      MockClient((_) async {
        calls++;
        return calls < 3
            ? json(503, {'error': '503 UNAVAILABLE high demand'})
            : json(200, {'text': 'ok'});
      }),
    );
    expect(await ai.ask('Hi'), 'ok');
    expect(calls, 3);
  });

  test('401 from the proxy fails at once', () async {
    var calls = 0;
    final ai = service(
      MockClient(
        (_) async => (calls++, json(401, {'error': 'Please log in again.'})).$2,
      ),
    );
    await expectLater(
      ai.ask('Hi'),
      throwsA(
        isA<AiException>().having(
          (e) => e.message,
          'message',
          contains('Please log in again.'),
        ),
      ),
    );
    expect(calls, 1);
  });

  test('proxy not running gives a clear message', () async {
    final ai = service(
      MockClient((_) async => throw http.ClientException('Failed to fetch')),
    );
    await expectLater(
      ai.ask('Hi'),
      throwsA(
        isA<AiException>().having(
          (e) => e.message,
          'message',
          contains('Cannot reach the AI proxy'),
        ),
      ),
    );
  });

  test('empty answer is reported as is', () async {
    final ai = service(MockClient((_) async => json(200, {'text': ''})));
    await expectLater(
      ai.ask('Hi'),
      throwsA(
        isA<AiException>().having(
          (e) => e.message,
          'message',
          'No answer returned.',
        ),
      ),
    );
  });
}
