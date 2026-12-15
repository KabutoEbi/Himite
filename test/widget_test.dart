import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:himite/models/post.dart';
import 'package:himite/screens/auth_screen.dart';
import 'package:himite/screens/create_post_screen.dart';
import 'package:himite/screens/main_screen.dart';

void main() {
  group('Authentication form', () {
    testWidgets('validates login credentials before contacting Firebase', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: AuthScreen()));

      await tester.tap(find.byKey(const ValueKey('auth-submit-button')));
      await tester.pump();

      expect(find.text('メールアドレスを入力してください'), findsOneWidget);
      expect(find.text('パスワードを入力してください'), findsOneWidget);
    });

    testWidgets('switches to registration and validates its extra fields', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: AuthScreen()));

      await tester.tap(find.byKey(const ValueKey('auth-toggle-mode-button')));
      await tester.pumpAndSettle();

      expect(find.text('表示名'), findsOneWidget);
      expect(find.text('パスワード（確認）'), findsOneWidget);
      expect(find.text('アカウントを作成'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('auth-name-field')),
        'テストユーザー',
      );
      await tester.enterText(
        find.byKey(const ValueKey('auth-email-field')),
        'not-an-email',
      );
      await tester.enterText(
        find.byKey(const ValueKey('auth-password-field')),
        '1234567',
      );
      await tester.enterText(
        find.byKey(const ValueKey('auth-confirm-password-field')),
        'different',
      );
      await tester.tap(find.byKey(const ValueKey('auth-submit-button')));
      await tester.pump();

      expect(find.text('正しいメールアドレスを入力してください'), findsOneWidget);
      expect(find.text('8文字以上で入力してください'), findsOneWidget);
      expect(find.text('パスワードが一致しません'), findsOneWidget);
    });
  });

  group('Post participant management', () {
    test('adds and removes a participant', () {
      final post = _post(capacity: 2);

      expect(post.addParticipant(userId: 'user-1', displayName: 'あなた'), isTrue);
      expect(post.participantCount, 1);
      expect(post.isParticipating('user-1'), isTrue);
      expect(post.participants, ['あなた']);

      expect(post.removeParticipant('user-1'), isTrue);
      expect(post.participantCount, 0);
    });

    test('does not exceed capacity', () {
      final post = _post(capacity: 1);

      expect(post.addParticipant(userId: 'user-1', displayName: 'あなた'), isTrue);
      expect(post.addParticipant(userId: 'user-2', displayName: '友達'), isFalse);
      expect(post.participantCount, 1);
      expect(post.hasCapacity, isFalse);
    });

    test('does not accept a new participant after the deadline', () {
      final now = DateTime.now();
      final post = Post(
        id: 'closed-post',
        authorId: 'user-1',
        title: '締切済みの募集',
        place: '食堂',
        time: now.add(const Duration(hours: 1)),
        number: 3,
        group: '全体',
        deadline: now.subtract(const Duration(minutes: 1)),
        createdAt: now.subtract(const Duration(hours: 1)),
      );

      expect(
        post.addParticipant(userId: 'user-2', displayName: '友達', at: now),
        isFalse,
      );
      expect(post.participantCount, 0);
    });

    test('generates a different id for every new post', () {
      Post create() => Post.create(
        authorId: 'user-1',
        title: '昼ごはん',
        place: '食堂',
        time: DateTime.now().add(const Duration(hours: 2)),
        number: 3,
        group: '全体',
        deadline: DateTime.now().add(const Duration(hours: 1)),
      );

      final ids = List.generate(100, (_) => create().id);

      expect(ids.toSet(), hasLength(ids.length));
    });
  });

  testWidgets('shows participant count and participant list', (tester) async {
    final post = _post(capacity: 3)
      ..addParticipant(userId: 'user-1', displayName: 'あなた');

    await tester.pumpWidget(
      MaterialApp(
        home: MainScreen(
          posts: [post],
          currentUserId: 'user-1',
          onAddPost: (_) {},
          onUpdatePost: (_) {},
          onDeletePost: (_) {},
          onClosePost: (_) {},
          onToggleParticipate: (_) {},
        ),
      ),
    );

    expect(find.text('1/3人'), findsOneWidget);
    expect(find.text('残り2人'), findsNothing);
    expect(
      tester.getTopLeft(find.text('全体')).dx,
      lessThan(tester.getTopLeft(find.text('1/3人')).dx),
    );
    await tester.tap(find.byKey(ValueKey('participants-${post.id}')));
    await tester.pumpAndSettle();

    expect(find.text('参加者（1人）'), findsOneWidget);
    expect(find.text('あなた'), findsOneWidget);
  });

  testWidgets('rejects a post scheduled before the current time', (
    tester,
  ) async {
    final now = DateTime.now();
    final pastPost = Post(
      id: 'past-post',
      authorId: 'user-1',
      title: '過去の募集',
      place: '食堂',
      time: now.subtract(const Duration(hours: 1)),
      number: 3,
      group: '全体',
      deadline: now.subtract(const Duration(hours: 2)),
      createdAt: now.subtract(const Duration(days: 1)),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: CreatePostScreen(currentUserId: 'user-1', initialPost: pastPost),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('save-post-button')));
    await tester.pump();

    expect(find.text('開催日時は現在より後にしてください'), findsOneWidget);
    expect(find.text('締切日時は現在より後にしてください'), findsOneWidget);
  });

  testWidgets('filters participating posts from the filter sheet', (
    tester,
  ) async {
    final participatingPost = _post(capacity: 3)
      ..addParticipant(userId: 'user-1', displayName: 'あなた');
    final otherPost = Post(
      id: 'post-2',
      authorId: 'user-2',
      title: '晩ごはん',
      place: '食堂',
      time: DateTime.now().add(const Duration(hours: 3)),
      number: 3,
      group: '全体',
      deadline: DateTime.now().add(const Duration(hours: 2)),
      createdAt: DateTime.now(),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: MainScreen(
          posts: [participatingPost, otherPost],
          currentUserId: 'user-1',
          onAddPost: (_) {},
          onUpdatePost: (_) {},
          onDeletePost: (_) {},
          onClosePost: (_) {},
          onToggleParticipate: (_) {},
        ),
      ),
    );

    expect(find.text('昼ごはん'), findsOneWidget);
    expect(find.text('晩ごはん'), findsOneWidget);

    await tester.tap(find.byTooltip('絞り込み'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('参加予定のみ'));
    await tester.tap(find.text('適用する'));
    await tester.pumpAndSettle();
    expect(find.text('昼ごはん'), findsOneWidget);
    expect(find.text('晩ごはん'), findsNothing);

    await tester.tap(find.byTooltip('絞り込み'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('リセット'));
    await tester.tap(find.text('適用する'));
    await tester.pumpAndSettle();
    expect(find.text('晩ごはん'), findsOneWidget);
  });

  testWidgets('sorts posts by event date', (tester) async {
    final now = DateTime.now();
    final later = _post(capacity: 3);
    final sooner = Post(
      id: 'post-2',
      authorId: 'user-2',
      title: '朝ごはん',
      place: 'カフェ',
      time: now.add(const Duration(hours: 1)),
      number: 2,
      group: '全体',
      deadline: now.add(const Duration(minutes: 30)),
      createdAt: now.subtract(const Duration(days: 1)),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: MainScreen(
          posts: [later, sooner],
          currentUserId: 'user-1',
          onAddPost: (_) {},
          onUpdatePost: (_) {},
          onDeletePost: (_) {},
          onClosePost: (_) {},
          onToggleParticipate: (_) {},
        ),
      ),
    );

    await tester.tap(find.text('新着順'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('開催日が近い順').last);
    await tester.pumpAndSettle();

    expect(
      tester.getTopLeft(find.text('朝ごはん')).dy,
      lessThan(tester.getTopLeft(find.text('昼ごはん')).dy),
    );
  });

  testWidgets('moves closed posts to the archive', (tester) async {
    final closedPost = _post(capacity: 3).copyWith(isManuallyClosed: true);

    await tester.pumpWidget(
      MaterialApp(
        home: MainScreen(
          posts: [closedPost],
          currentUserId: 'user-1',
          onAddPost: (_) {},
          onUpdatePost: (_) {},
          onDeletePost: (_) {},
          onClosePost: (_) {},
          onToggleParticipate: (_) {},
        ),
      ),
    );

    expect(find.text('昼ごはん'), findsNothing);
    expect(find.byTooltip('アーカイブ'), findsNothing);
    await tester.tap(find.byTooltip('設定'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('アーカイブ'));
    await tester.pumpAndSettle();

    expect(find.text('アーカイブ'), findsOneWidget);
    expect(find.text('昼ごはん'), findsOneWidget);
    expect(find.byTooltip('メイン画面'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('設定'), findsOneWidget);
    expect(find.byTooltip('メイン画面'), findsNothing);
  });

  testWidgets('shows deadline notifications', (tester) async {
    final post = _post(capacity: 3);

    await tester.pumpWidget(
      MaterialApp(
        home: MainScreen(
          posts: [post],
          currentUserId: 'user-1',
          onAddPost: (_) {},
          onUpdatePost: (_) {},
          onDeletePost: (_) {},
          onClosePost: (_) {},
          onToggleParticipate: (_) {},
        ),
      ),
    );

    expect(find.text('1'), findsOneWidget);
    await tester.tap(find.byTooltip('通知'));
    await tester.pumpAndSettle();

    expect(find.text('通知'), findsOneWidget);
    expect(find.text('締切が近づいています'), findsOneWidget);
    expect(find.textContaining('昼ごはん'), findsOneWidget);
  });

  testWidgets('opens settings from the app bar', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MainScreen(
          posts: const [],
          currentUserId: 'user-1',
          onAddPost: (_) {},
          onUpdatePost: (_) {},
          onDeletePost: (_) {},
          onClosePost: (_) {},
          onToggleParticipate: (_) {},
        ),
      ),
    );

    await tester.tap(find.byTooltip('設定'));
    await tester.pumpAndSettle();

    expect(find.text('設定'), findsOneWidget);
    expect(find.text('募集のお知らせ'), findsOneWidget);
    expect(find.text('アプリについて'), findsOneWidget);
  });

  testWidgets('shows hosted, joining, and closed posts in my schedule', (
    tester,
  ) async {
    final now = DateTime.now();
    final hostedPost = _post(capacity: 3);
    final joiningPost = Post(
      id: 'joining-post',
      authorId: 'user-2',
      title: '参加する夕食会',
      place: 'レストラン',
      time: now.add(const Duration(hours: 4)),
      number: 4,
      group: '全体',
      deadline: now.add(const Duration(hours: 3)),
      createdAt: now,
    )..addParticipant(userId: 'user-1', displayName: 'あなた');
    final closedPost = Post(
      id: 'closed-post',
      authorId: 'user-1',
      title: '終了したランチ',
      place: '食堂',
      time: now.subtract(const Duration(days: 1)),
      number: 3,
      group: '全体',
      deadline: now.subtract(const Duration(days: 1, hours: 1)),
      createdAt: now.subtract(const Duration(days: 2)),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: MainScreen(
          posts: [hostedPost, joiningPost, closedPost],
          currentUserId: 'user-1',
          onAddPost: (_) {},
          onUpdatePost: (_) {},
          onDeletePost: (_) {},
          onClosePost: (_) {},
          onToggleParticipate: (_) {},
        ),
      ),
    );

    await tester.tap(find.byTooltip('自分の予定'));
    await tester.pumpAndSettle();

    expect(find.text('自分の予定'), findsOneWidget);
    expect(find.text('昼ごはん'), findsOneWidget);
    expect(find.text('参加する夕食会'), findsNothing);

    await tester.tap(find.text('参加予定'));
    await tester.pumpAndSettle();
    expect(find.text('参加する夕食会'), findsOneWidget);
    expect(find.text('昼ごはん'), findsNothing);

    await tester.tap(find.text('終了済み'));
    await tester.pumpAndSettle();
    expect(find.text('終了したランチ'), findsOneWidget);
  });

  testWidgets('opens details and allows participation', (tester) async {
    final post = _post(capacity: 3);

    await tester.pumpWidget(
      MaterialApp(
        home: MainScreen(
          posts: [post],
          currentUserId: 'user-1',
          onAddPost: (_) {},
          onUpdatePost: (_) {},
          onDeletePost: (_) {},
          onClosePost: (_) {},
          onToggleParticipate: (_) {
            if (post.isParticipating('user-1')) {
              post.removeParticipant('user-1');
            } else {
              post.addParticipant(userId: 'user-1', displayName: 'あなた');
            }
          },
        ),
      ),
    );

    await tester.tap(find.text('昼ごはん'));
    await tester.pumpAndSettle();

    expect(find.text('募集詳細'), findsOneWidget);
    expect(find.text('開催日時'), findsOneWidget);
    expect(find.text('0/3人'), findsOneWidget);

    final participateButton = find.byKey(
      const ValueKey('detail-participate-button'),
    );
    await tester.ensureVisible(participateButton);
    await tester.tap(participateButton);
    await tester.pump();

    expect(find.text('1/3人'), findsOneWidget);
    expect(find.text('あなた'), findsOneWidget);
    expect(find.text('参加を取り消す'), findsOneWidget);
    expect(find.text('募集に参加しました'), findsOneWidget);
  });

  testWidgets('only the author sees the management menu', (tester) async {
    final post = _post(capacity: 3);

    await tester.pumpWidget(
      MaterialApp(
        home: MainScreen(
          posts: [post],
          currentUserId: 'another-user',
          onAddPost: (_) {},
          onUpdatePost: (_) {},
          onDeletePost: (_) {},
          onClosePost: (_) {},
          onToggleParticipate: (_) {},
        ),
      ),
    );

    await tester.tap(find.text('昼ごはん'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('募集を管理'), findsNothing);
  });

  testWidgets('author can edit a post', (tester) async {
    final post = _post(capacity: 3);
    Post? savedPost;

    await tester.pumpWidget(
      MaterialApp(
        home: MainScreen(
          posts: [post],
          currentUserId: 'user-1',
          onAddPost: (_) {},
          onUpdatePost: (updatedPost) => savedPost = updatedPost,
          onDeletePost: (_) {},
          onClosePost: (_) {},
          onToggleParticipate: (_) {},
        ),
      ),
    );
    await tester.tap(find.text('昼ごはん'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('募集を管理'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('編集'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'タイトル'), '夜ごはん');
    final saveButton = find.byKey(const ValueKey('save-post-button'));
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(savedPost?.title, '夜ごはん');
    expect(find.text('夜ごはん'), findsOneWidget);
  });

  testWidgets('manual close requires confirmation and disables new joins', (
    tester,
  ) async {
    final post = _post(capacity: 3);
    var closed = false;

    await tester.pumpWidget(
      MaterialApp(
        home: MainScreen(
          posts: [post],
          currentUserId: 'user-1',
          onAddPost: (_) {},
          onUpdatePost: (_) {},
          onDeletePost: (_) {},
          onClosePost: (_) => closed = true,
          onToggleParticipate: (_) {},
        ),
      ),
    );
    await tester.tap(find.text('昼ごはん'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('募集を管理'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('募集を終了'));
    await tester.pumpAndSettle();

    expect(find.text('募集を終了しますか？'), findsOneWidget);
    expect(closed, isFalse);
    await tester.tap(find.text('終了する'));
    await tester.pumpAndSettle();

    expect(closed, isTrue);
    expect(find.text('募集終了'), findsOneWidget);
    final button = tester.widget<FilledButton>(
      find.byKey(const ValueKey('detail-participate-button')),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('delete requires confirmation', (tester) async {
    final post = _post(capacity: 3);
    var deleted = false;

    await tester.pumpWidget(
      MaterialApp(
        home: MainScreen(
          posts: [post],
          currentUserId: 'user-1',
          onAddPost: (_) {},
          onUpdatePost: (_) {},
          onDeletePost: (_) => deleted = true,
          onClosePost: (_) {},
          onToggleParticipate: (_) {},
        ),
      ),
    );
    await tester.tap(find.text('昼ごはん'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('募集を管理'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('削除'));
    await tester.pumpAndSettle();

    expect(find.text('募集を削除しますか？'), findsOneWidget);
    expect(deleted, isFalse);
    await tester.tap(find.text('削除する'));
    await tester.pumpAndSettle();

    expect(deleted, isTrue);
    expect(find.text('Himite'), findsOneWidget);
  });
}

Post _post({required int capacity}) {
  final now = DateTime.now();
  return Post(
    id: 'post-1',
    authorId: 'user-1',
    title: '昼ごはん',
    place: '食堂',
    time: now.add(const Duration(hours: 2)),
    number: capacity,
    group: '全体',
    deadline: now.add(const Duration(hours: 1)),
    createdAt: now,
  );
}
