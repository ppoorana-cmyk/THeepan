import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_health_records/demo.dart';
import 'package:personal_health_records/main.dart';
import 'package:personal_health_records/models/health_document.dart';
import 'package:personal_health_records/providers.dart';
import 'package:personal_health_records/router.dart';
import 'package:personal_health_records/services/document_repository.dart';
import 'package:personal_health_records/widgets/session_timeout.dart';

import 'fake_notifications.dart';

/// Starts the app on in-memory demo services with a phone-sized screen.
Future<ProviderContainer> pumpApp(
  WidgetTester tester, {
  bool signedIn = true,
  bool consented = true,
  Duration? timeout,
  FakeNotificationService? notifications,
  List overrides = const [],
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  final c = ProviderContainer(
    overrides: [
      ...demoOverrides(),
      // Tests that need the inactivity sign-out set it themselves.
      sessionTimeoutProvider.overrideWithValue(timeout),
      notificationServiceProvider.overrideWithValue(
        notifications ?? FakeNotificationService(),
      ),
      ...overrides,
    ],
  );
  addTearDown(c.dispose);
  if (signedIn) {
    await c.read(authServiceProvider).signIn('alex@example.com', 'pw123456');
    if (consented) {
      await c
          .read(profileRepositoryProvider)
          .acceptConsent(uid(c), currentConsentVersion);
    }
  }
  await tester.pumpWidget(
    UncontrolledProviderScope(container: c, child: const HealthRecordsApp()),
  );
  await tester.pumpAndSettle();
  return c;
}

String uid(ProviderContainer c) => c.read(authServiceProvider).currentUser!.uid;

Future<void> go(WidgetTester tester, ProviderContainer c, String path) async {
  c.read(routerProvider).go(path);
  await tester.pumpAndSettle();
}

Future<void> tapVisible(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

PickedFile fixture(String name) {
  final bytes = File('test/fixtures/$name').readAsBytesSync();
  return PickedFile(
    name: name,
    bytes: bytes,
    contentType: UploadPolicy.contentTypeFor(name)!,
  );
}

/// Text field by its label.
Finder field(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(TextField)).first;
