import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:service_hub/pages/service_page.dart';

import 'fake_ai_service.dart';

late FakeFirebaseFirestore db;

Future<void> pumpServices(WidgetTester tester) async {
  db = FakeFirebaseFirestore();
  await tester.pumpWidget(
    MaterialApp(
      home: ServicePage(
        auth: MockFirebaseAuth(
          signedIn: true,
          mockUser: MockUser(uid: 'u1', email: 'a@b.com'),
        ),
        db: db,
        ai: FakeAiService(reply: 'ok'),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> addService(WidgetTester tester, String title, String desc) async {
  await tester.tap(find.text('Add Service'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('serviceTitle')), title);
  await tester.enterText(find.byKey(const Key('serviceDescription')), desc);
  await tester.tap(find.text('Add'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('empty list shows a hint', (tester) async {
    await pumpServices(tester);
    expect(find.text('No services yet. Tap "Add Service".'), findsOneWidget);
  });

  testWidgets('create: form validates then adds a service', (tester) async {
    await pumpServices(tester);
    await tester.tap(find.text('Add Service'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add'));
    await tester.pump();
    expect(find.text('Title is required'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await addService(tester, 'Math tutoring', 'Weekly SPM classes');
    expect(find.text('Math tutoring'), findsOneWidget);
    final saved = await db.collection('services').get();
    expect(saved.docs.single['createdBy'], 'u1');
  });

  testWidgets('read: existing documents are listed', (tester) async {
    await pumpServices(tester);
    await db.collection('services').add({
      'title': 'Car wash',
      'description': 'At your door',
      'icon': 'transport',
      'createdAt': DateTime(2026),
    });
    await tester.pumpAndSettle();
    expect(find.text('Car wash'), findsOneWidget);
    expect(find.byIcon(Icons.directions_car_outlined), findsOneWidget);
  });

  testWidgets('update: edit changes the title and icon', (tester) async {
    await pumpServices(tester);
    await addService(tester, 'Old title', 'desc');
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Edit Service'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('serviceTitle')), 'New title');
    await tester.tap(find.text('build'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('design').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Update'));
    await tester.pumpAndSettle();
    expect(find.text('New title'), findsOneWidget);
    expect(find.text('Old title'), findsNothing);
    final saved = await db.collection('services').get();
    expect(saved.docs.single['icon'], 'design');
  });

  testWidgets('delete: confirm removes the service', (tester) async {
    await pumpServices(tester);
    await addService(tester, 'To remove', 'desc');
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('To remove'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('To remove'), findsNothing);
    expect((await db.collection('services').get()).docs, isEmpty);
  });

  testWidgets('AI button opens the AI page', (tester) async {
    await pumpServices(tester);
    await tester.tap(find.byTooltip('Ask AI'));
    await tester.pumpAndSettle();
    expect(find.text('Ask AI'), findsWidgets);
  });
}
