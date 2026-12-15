import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:himite/screens/group_members_screen.dart';

void main() {
  Widget screen(
    Future<List<Map<String, dynamic>>> Function() load, {
    bool asOwner = false,
  }) => MaterialApp(
    home: GroupMembersScreen(
      groupName: 'テストグループ',
      ownerId: 'owner',
      currentUserId: asOwner ? 'owner' : 'member',
      inviteCode: 'test-invite',
      loadMembers: load,
    ),
  );

  testWidgets('shows member names and keeps invite and actions in the menu', (
    tester,
  ) async {
    await tester.pumpWidget(
      screen(
        () async => [
          {'uid': 'owner', 'name': '主催する人'},
          {'uid': 'member', 'name': '参加する人'},
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('主催する人'), findsOneWidget);
    expect(find.text('参加する人'), findsOneWidget);
    expect(find.text('主催者'), findsOneWidget);
    expect(find.text('test-invite'), findsNothing);

    await tester.tap(find.byTooltip('グループの操作'));
    await tester.pumpAndSettle();
    expect(find.text('グループを退会'), findsOneWidget);
    expect(find.text('メンバーを削除'), findsNothing);
    await tester.tap(find.text('招待コードを確認'));
    await tester.pumpAndSettle();
    expect(find.text('test-invite'), findsOneWidget);
  });

  testWidgets('retries a failed member request', (tester) async {
    var attempts = 0;
    await tester.pumpWidget(
      screen(() async {
        if (++attempts == 1) throw StateError('offline');
        return [
          {'uid': 'member', 'name': '参加する人'},
        ];
      }),
    );
    await tester.pumpAndSettle();
    expect(find.text('メンバーを取得できませんでした'), findsOneWidget);

    await tester.tap(find.text('再試行'));
    await tester.pumpAndSettle();
    expect(find.text('参加する人'), findsOneWidget);
    expect(attempts, 2);
  });

  testWidgets('owners can view invitations but cannot rotate them', (
    tester,
  ) async {
    await tester.pumpWidget(
      screen(
        () async => [
          {'uid': 'owner', 'name': '主催する人'},
        ],
        asOwner: true,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('グループの操作'));
    await tester.pumpAndSettle();
    expect(find.text('招待コードを確認'), findsOneWidget);
    expect(find.text('名前を変更'), findsOneWidget);
    expect(find.text('招待コードを更新'), findsNothing);
  });
}
