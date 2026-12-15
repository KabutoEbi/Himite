import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:himite/models/post.dart';
import 'package:himite/screens/post_detail_screen.dart';
import 'package:himite/screens/create_post_screen.dart';

void main() {
  testWidgets('failed save retains editable input and can be retried', (
    tester,
  ) async {
    final now = DateTime.now();
    final original = Post(
      id: 'draft',
      authorId: 'owner',
      title: '元のタイトル',
      place: '食堂',
      time: now.add(const Duration(hours: 3)),
      number: 2,
      group: '全体',
      deadline: now.add(const Duration(hours: 2)),
      createdAt: now,
    );
    var attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: CreatePostScreen(
          currentUserId: 'owner',
          initialPost: original,
          onSave: (post) async {
            attempts++;
            expect(post.title, '変更後のタイトル');
            throw StateError('offline');
          },
        ),
      ),
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'タイトル'),
      '変更後のタイトル',
    );
    final save = find.byKey(const ValueKey('save-post-button'));
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, '変更後のタイトル'), findsOneWidget);
    expect(find.textContaining('入力内容を保持しています'), findsOneWidget);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(attempts, 2);
  });
  Post post() => Post(
    id: 'post',
    authorId: 'owner',
    title: '募集',
    place: '食堂',
    time: DateTime.now().add(const Duration(hours: 3)),
    number: 2,
    group: '友達',
    deadline: DateTime.now().add(const Duration(hours: 2)),
    createdAt: DateTime.now(),
  );

  testWidgets(
    'embedded form completes only after saving without popping its page',
    (tester) async {
      final pending = Completer<void>();
      var completed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: CreatePostScreen(
            currentUserId: 'owner',
            initialPost: post().copyWith(group: '全体'),
            onSave: (_) => pending.future,
            onSaved: () => completed++,
          ),
        ),
      );
      final save = find.byKey(const ValueKey('save-post-button'));
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pump();
      expect(completed, 0);
      pending.complete();
      await tester.pumpAndSettle();
      expect(completed, 1);
      expect(find.byType(CreatePostScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('failed close leaves recruitment open and restores controls', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: PostDetailScreen(
          post: post(),
          currentUserId: 'owner',
          onToggleParticipate: (_) {},
          onUpdatePost: (_) {},
          onDeletePost: (_) {},
          onClosePost: (_) async {
            throw StateError('offline');
          },
        ),
      ),
    );
    await tester.tap(find.byTooltip('募集を管理'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('募集を終了'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('終了する'));
    await tester.pumpAndSettle();
    expect(find.text('募集中'), findsOneWidget);
    expect(find.text('募集終了'), findsNothing);
    expect(find.textContaining('操作に失敗しました'), findsOneWidget);
    expect(find.byTooltip('募集を管理'), findsOneWidget);
  });

  testWidgets(
    'pending participation disables duplicate taps until the server answers',
    (tester) async {
      final pending = Completer<void>();
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: PostDetailScreen(
            post: post(),
            currentUserId: 'member',
            onToggleParticipate: (_) {
              calls++;
              return pending.future;
            },
            onUpdatePost: (_) {},
            onDeletePost: (_) {},
            onClosePost: (_) {},
          ),
        ),
      );
      final button = find.byKey(const ValueKey('detail-participate-button'));
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
      expect(calls, 1);
      pending.completeError(StateError('full'));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
      expect(find.text('0/2人'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
