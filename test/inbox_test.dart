import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:himite/models/app_notice.dart';
import 'package:himite/screens/inbox_screen.dart';
import 'package:himite/services/notification_service.dart';

void main() {
  test('iOS push is deferred while Android remains available', () {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(NotificationService.pushSupported, false);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(NotificationService.pushSupported, true);
  });

  testWidgets('in-app notices work without APNs and reflect read updates', (
    tester,
  ) async {
    final state = ValueNotifier<AsyncSnapshot<List<AppNotice>>>(
      AsyncSnapshot.withData(ConnectionState.active, const [
        AppNotice(id: 'notice', title: '募集が変更されました', body: 'ランチ', read: false),
      ]),
    );
    addTearDown(state.dispose);
    String? readId;
    await tester.pumpWidget(
      MaterialApp(
        home: InboxScreen(
          notices: state,
          onRead: (notice) async {
            readId = notice.id;
          },
          onReadAll: (_) async {},
        ),
      ),
    );
    expect(find.text('未読'), findsOneWidget);
    await tester.tap(find.text('募集が変更されました'));
    await tester.pumpAndSettle();
    expect(readId, 'notice');
    state.value = AsyncSnapshot.withData(ConnectionState.active, const [
      AppNotice(id: 'notice', title: '募集が変更されました', body: 'ランチ', read: true),
    ]);
    await tester.pump();
    expect(find.text('未読'), findsNothing);
  });

  testWidgets('read-all failure displays an error and allows retry', (
    tester,
  ) async {
    final state = ValueNotifier<AsyncSnapshot<List<AppNotice>>>(
      AsyncSnapshot.withData(ConnectionState.active, const [
        AppNotice(id: 'notice', title: '開催が近づいています', body: 'ランチ', read: false),
      ]),
    );
    addTearDown(state.dispose);
    var attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: InboxScreen(
          notices: state,
          onRead: (_) async {},
          onReadAll: (_) async {
            attempts++;
            throw StateError('offline');
          },
        ),
      ),
    );
    await tester.tap(find.text('すべて既読'));
    await tester.pumpAndSettle();
    expect(find.text('既読の更新に失敗しました'), findsOneWidget);
    await tester.tap(find.text('すべて既読'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
  });
}
