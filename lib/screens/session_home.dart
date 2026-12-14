import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/notification_service.dart';
import '../models/post.dart';
import '../models/app_notice.dart';
import '../repositories/notice_repository.dart';
import '../repositories/cloud_repository.dart';
import '../utils/app_messenger.dart';
import 'main_screen.dart';

class SessionHome extends StatefulWidget {
  final User user;

  const SessionHome({super.key, required this.user});

  @override
  State<SessionHome> createState() => _SessionHomeState();
}

class _SessionHomeState extends State<SessionHome> {
  final _notifications = NotificationService();
  final List<Post> _posts = [];
  final _cloud = CloudRepository();
  StreamSubscription<List<Post>>? _subscription;
  String? _loadError;
  final _noticeRepository = NoticeRepository();
  final _noticeState = ValueNotifier<AsyncSnapshot<List<AppNotice>>>(
    const AsyncSnapshot.waiting(),
  );
  StreamSubscription<List<AppNotice>>? _noticeSubscription;

  String get _currentUserId => widget.user.uid;

  String get _currentUserName {
    final displayName = widget.user.displayName?.trim();
    if (displayName != null && displayName.isNotEmpty) return displayName;
    final email = widget.user.email;
    if (email != null && email.contains('@')) return email.split('@').first;
    return 'ユーザー';
  }

  @override
  void initState() {
    super.initState();
    _notifications.listen(
      _currentUserId,
      onMessage: (message) => showSuccessMessage(context, message),
      onError: (error) => showErrorMessage('通知登録を更新できません'),
    );
    _subscribePosts();
    _noticeSubscription = _noticeRepository
        .watch(_currentUserId)
        .listen(
          (notices) {
            _noticeState.value = AsyncSnapshot.withData(
              ConnectionState.active,
              notices,
            );
          },
          onError: (Object error, StackTrace stack) {
            _noticeState.value = AsyncSnapshot.withError(
              ConnectionState.active,
              error,
              stack,
            );
          },
        );
  }

  void _subscribePosts() {
    _subscription = _cloud
        .posts(_currentUserId)
        .listen(
          (posts) {
            if (mounted) {
              setState(() {
                _posts
                  ..clear()
                  ..addAll(posts);
                _loadError = null;
              });
            }
          },
          onError: (Object error) {
            debugPrint('募集の取得に失敗: $error');
            if (mounted) {
              setState(() => _loadError = _loadErrorMessage(error));
            }
          },
        );
  }

  String _loadErrorMessage(Object error) {
    if (error is FirebaseException) {
      return switch (error.code) {
        'permission-denied' => '募集を表示する権限がありません。Firestoreの公開設定を確認してください。',
        'unauthenticated' => 'ログインの有効期限が切れました。再度ログインしてください。',
        'unavailable' => 'サーバーに接続できません。通信環境を確認して再試行してください。',
        _ => '募集を取得できませんでした（${error.code}）。再試行してください。',
      };
    }
    return '募集を取得できませんでした。再試行してください。';
  }

  Future<void> _retryPosts() async {
    await _subscription?.cancel();
    if (!mounted) return;
    setState(() => _loadError = null);
    _subscribePosts();
  }

  @override
  void dispose() {
    unawaited(_notifications.dispose());
    _subscription?.cancel();
    _noticeSubscription?.cancel();
    _noticeState.dispose();
    super.dispose();
  }

  void _addPost(Post post) {
    _persistPost(post);
  }

  void _toggleParticipating(String id) {
    final post = _postById(id);
    if (post == null) return;

    unawaited(
      _runPersistence(
        _cloud.participate(id, !post.isParticipating(_currentUserId)),
        errorMessage: '参加処理に失敗しました。締切・定員・接続を確認してください',
      ),
    );
  }

  void _updatePost(Post updatedPost) {
    _persistPost(updatedPost);
  }

  void _deletePost(String id) {
    if (_postById(id) == null) return;
    unawaited(_runPersistence(_cloud.remove(id), errorMessage: '募集の削除に失敗しました'));
  }

  void _closePost(String id) {
    final post = _postById(id);
    if (post == null || post.isManuallyClosed) return;
    final closedPost = post.copyWith(isManuallyClosed: true);
    _persistPost(closedPost);
  }

  Post? _postById(String id) {
    return _posts.where((post) => post.id == id).firstOrNull;
  }

  void _persistPost(Post post) {
    unawaited(_runPersistence(_cloud.save(post), errorMessage: '募集の保存に失敗しました'));
  }

  Future<void> _runPersistence(
    Future<void> operation, {
    required String errorMessage,
  }) async {
    try {
      await operation;
    } on Object catch (error) {
      debugPrint('$errorMessage: $error');
      showErrorMessage(errorMessage);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MainScreen(
      notices: _noticeState,
      onReadNotice: (notice) =>
          _noticeRepository.markRead(_currentUserId, notice.id),
      onReadAllNotices: (notices) =>
          _noticeRepository.markAllRead(_currentUserId, notices),
      onEnableNotifications: _notifications.enable,
      loadError: _loadError,
      onRetry: _retryPosts,
      posts: _posts,
      currentUserId: _currentUserId,
      currentUserName: _currentUserName,
      currentUserEmail: widget.user.email,
      onSignOut: () async {
        try {
          await _notifications.unregister();
        } catch (_) {
          /* Device token cleanup is retried by the delivery worker. */
        }
        await FirebaseAuth.instance.signOut();
      },
      onAddPost: _addPost,
      onUpdatePost: _updatePost,
      onDeletePost: _deletePost,
      onClosePost: _closePost,
      onToggleParticipate: _toggleParticipating,
    );
  }
}
