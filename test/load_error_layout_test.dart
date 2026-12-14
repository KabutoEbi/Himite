import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:himite/screens/main_screen.dart';

void main() {
  testWidgets('load failure stays below app bar and offers retry on a phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var retries = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: MainScreen(
          posts: const [],
          currentUserId: 'user',
          loadError: '募集を表示する権限がありません。Firestoreの公開設定を確認してください。',
          onRetry: () => retries++,
          onAddPost: (_) {},
          onUpdatePost: (_) {},
          onDeletePost: (_) {},
          onClosePost: (_) {},
          onToggleParticipate: (_) {},
        ),
      ),
    );
    final banner = find.byKey(const ValueKey('posts-load-error'));
    expect(tester.getTopLeft(find.byType(AppBar)).dy, 0);
    expect(tester.getTopLeft(banner).dy, greaterThanOrEqualTo(56));
    expect(tester.getSize(banner).height, lessThan(180));
    await tester.tap(find.text('再試行'));
    expect(retries, 1);
    expect(tester.takeException(), isNull);
  });
}
