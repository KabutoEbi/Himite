import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/notification_service.dart';
import '../models/post.dart';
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
            if (mounted) {
              setState(() => _loadError = '募集を取得できません。接続と権限を確認してください。');
            }
          },
        );
  }

  @override
  void dispose() {
    unawaited(_notifications.dispose());
    _subscription?.cancel();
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
    return Column(
      children: [
        if (_loadError != null)
          Material(child: SafeArea(child: Text(_loadError!))),
        Expanded(
          child: MainScreen(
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
          ),
        ),
      ],
    );
  }
}
