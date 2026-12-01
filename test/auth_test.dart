import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mock_exceptions/mock_exceptions.dart';
import 'package:service_hub/app.dart';

import 'fake_ai_service.dart';

Future<void> pumpApp(WidgetTester tester, MockFirebaseAuth auth) async {
  await tester.pumpWidget(
    ServiceHubApp(
      auth: auth,
      db: FakeFirebaseFirestore(),
      ai: FakeAiService(reply: 'ok'),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> fill(WidgetTester tester, Map<String, String> fields) async {
  for (final e in fields.entries) {
    await tester.enterText(find.byKey(Key(e.key)), e.value);
  }
}

void main() {
  testWidgets('signed out user sees the home page buttons', (tester) async {
    await pumpApp(tester, MockFirebaseAuth());
    expect(find.text('New User Account'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
  });

  testWidgets('signed in user goes straight to services', (tester) async {
    await pumpApp(
      tester,
      MockFirebaseAuth(signedIn: true, mockUser: MockUser(email: 'a@b.com')),
    );
    expect(find.text('Services'), findsOneWidget);
    expect(find.text('a@b.com'), findsOneWidget);
  });

  testWidgets('signup validates email format and password match', (
    tester,
  ) async {
    await pumpApp(tester, MockFirebaseAuth());
    await tester.tap(find.text('New User Account'));
    await tester.pumpAndSettle();
    await fill(tester, {
      'signupEmail': 'not-an-email',
      'signupPassword': 'secret1',
      'signupConfirm': 'secret2',
    });
    await tester.tap(find.text('Create Account'));
    await tester.pump();
    expect(find.text('Enter a valid email'), findsOneWidget);
    expect(find.text('Passwords do not match'), findsOneWidget);
  });

  testWidgets('signup creates the account then opens login', (tester) async {
    final auth = MockFirebaseAuth();
    await pumpApp(tester, auth);
    await tester.tap(find.text('New User Account'));
    await tester.pumpAndSettle();
    await fill(tester, {
      'signupEmail': 'new@user.com',
      'signupPassword': 'secret1',
      'signupConfirm': 'secret1',
    });
    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();
    expect(find.text('Account created. Please log in.'), findsOneWidget);
    expect(find.byKey(const Key('loginEmail')), findsOneWidget);
    expect(auth.currentUser, isNull);
  });

  testWidgets('signup shows Firebase error message', (tester) async {
    final auth = MockFirebaseAuth();
    whenCalling(Invocation.method(#createUserWithEmailAndPassword, null))
        .on(auth)
        .thenThrow(FirebaseAuthException(code: 'email-already-in-use'));
    await pumpApp(tester, auth);
    await tester.tap(find.text('New User Account'));
    await tester.pumpAndSettle();
    await fill(tester, {
      'signupEmail': 'taken@user.com',
      'signupPassword': 'secret1',
      'signupConfirm': 'secret1',
    });
    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();
    expect(
      find.text('An account already exists for this email.'),
      findsOneWidget,
    );
  });

  testWidgets('login failure shows a friendly error', (tester) async {
    final auth = MockFirebaseAuth();
    whenCalling(Invocation.method(#signInWithEmailAndPassword, null))
        .on(auth)
        .thenThrow(FirebaseAuthException(code: 'invalid-credential'));
    await pumpApp(tester, auth);
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();
    await fill(tester, {'loginEmail': 'a@b.com', 'loginPassword': 'wrong12'});
    await tester.tap(find.widgetWithText(FilledButton, 'Login'));
    await tester.pumpAndSettle();
    expect(find.text('Wrong email or password.'), findsOneWidget);
  });

  testWidgets('login -> services -> logout cannot go back', (tester) async {
    final auth = MockFirebaseAuth(mockUser: MockUser(email: 'a@b.com'));
    await pumpApp(tester, auth);
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Login'));
    await tester.pump();
    expect(find.text('Email is required'), findsOneWidget);

    await fill(tester, {'loginEmail': 'a@b.com', 'loginPassword': 'secret1'});
    await tester.tap(find.widgetWithText(FilledButton, 'Login'));
    await tester.pumpAndSettle();
    expect(find.text('Services'), findsOneWidget);

    await tester.tap(find.byTooltip('Logout'));
    await tester.pumpAndSettle();
    expect(auth.currentUser, isNull);
    expect(find.text('New User Account'), findsOneWidget);
    // The stack was cleared, so there is nothing to go back to.
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    expect(navigator.canPop(), isFalse);
  });
}
