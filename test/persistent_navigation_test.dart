import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:himite/models/post.dart';
import 'package:himite/screens/create_post_screen.dart';
import 'package:himite/screens/main_screen.dart';
import 'package:himite/widgets/primary_page_view.dart';

Widget app() => MaterialApp(
  home: MainScreen(
    posts: [
      Post.create(
        authorId: 'owner',
        title: 'テストの予定',
        place: '会議室',
        time: DateTime.now().add(const Duration(days: 2)),
        number: 4,
        group: 'テストグループ',
        deadline: DateTime.now().add(const Duration(days: 1)),
      ),
    ],
    currentUserId: 'owner',
    onAddPost: (_) {},
    onUpdatePost: (_) {},
    onDeletePost: (_) {},
    onClosePost: (_) {},
    onToggleParticipate: (_) {},
  ),
);

void main() {
  testWidgets(
    'bottom actions work from details without stacking duplicate destinations',
    (tester) async {
      await tester.pumpWidget(app());
      await tester.tap(find.text('テストの予定'));
      await tester.pumpAndSettle();
      expect(find.text('募集詳細'), findsOneWidget);
      expect(find.byTooltip('募集を作成'), findsOneWidget);
      expect(find.byTooltip('グループ管理'), findsOneWidget);

      await tester.tap(find.byTooltip('募集を作成'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('募集を作成'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Himite').hitTestable(), findsOneWidget);

      await tester.tap(find.byTooltip('募集を作成'));
      await tester.pumpAndSettle();
      expect(find.byType(CreatePostScreen).hitTestable(), findsOneWidget);
      expect(find.byTooltip('メイン画面'), findsOneWidget);

      await tester.tap(find.byTooltip('メイン画面'));
      await tester.pumpAndSettle();
      expect(find.text('Himite'), findsOneWidget);
      expect(find.text('募集詳細'), findsNothing);
      expect(find.byType(CreatePostScreen).hitTestable(), findsNothing);
    },
  );

  testWidgets('swiping switches all three pages and retains the draft', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    final bottomPosition = tester.getTopLeft(find.byTooltip('メイン画面'));
    await tester.drag(find.byType(PrimaryPageView), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.byType(CreatePostScreen).hitTestable(), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'タイトル'),
      '入力途中の予定',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    // Start away from the text field so its own editing gesture is preserved.
    await tester.dragFrom(const Offset(700, 500), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.text('グループ管理').hitTestable(), findsOneWidget);
    expect(tester.getTopLeft(find.byTooltip('メイン画面')), bottomPosition);

    await tester.dragFrom(const Offset(100, 400), const Offset(600, 0));
    await tester.pumpAndSettle();
    expect(find.text('入力途中の予定').hitTestable(), findsOneWidget);
    await tester.dragFrom(const Offset(100, 500), const Offset(600, 0));
    await tester.pumpAndSettle();
    expect(find.text('Himite').hitTestable(), findsOneWidget);
  });

  testWidgets('my schedule opens from the main app bar', (tester) async {
    await tester.pumpWidget(app());
    expect(find.byTooltip('アーカイブ'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byTooltip('自分の予定'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(BottomAppBar),
        matching: find.byTooltip('自分の予定'),
      ),
      findsNothing,
    );
    await tester.tap(find.byTooltip('自分の予定'));
    await tester.pumpAndSettle();
    expect(find.text('自分の予定'), findsOneWidget);
    expect(find.text('主催中'), findsOneWidget);
  });

  testWidgets('settings hides bottom actions and returning restores them', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.tap(find.byTooltip('設定'));
    await tester.pumpAndSettle();
    expect(find.text('設定'), findsOneWidget);
    expect(find.byTooltip('募集を作成'), findsNothing);
    expect(find.byTooltip('自分の予定'), findsNothing);
    expect(find.byTooltip('グループ管理'), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byTooltip('募集を作成'), findsOneWidget);
  });

  testWidgets('system back returns from details to the list', (tester) async {
    await tester.pumpWidget(app());
    await tester.tap(find.text('テストの予定'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Himite'), findsOneWidget);
    expect(find.text('募集詳細'), findsNothing);
    expect(find.byTooltip('自分の予定'), findsOneWidget);
  });
}
