import 'dart:async';
import 'package:flutter/material.dart';

import '../models/post.dart';
import '../models/post_notification.dart';
export '../models/post_notification.dart' show notificationCountFor;
import '../utils/date_time_format.dart';
import 'post_detail_screen.dart';

class NotificationScreen extends StatelessWidget {
  final List<Post> posts;
  final String currentUserId;
  final FutureOr<void> Function(Post) onUpdatePost;
  final FutureOr<void> Function(String) onDeletePost;
  final FutureOr<void> Function(String) onClosePost;
  final FutureOr<void> Function(String) onToggleParticipate;

  const NotificationScreen({
    super.key,
    required this.posts,
    required this.currentUserId,
    required this.onUpdatePost,
    required this.onDeletePost,
    required this.onClosePost,
    required this.onToggleParticipate,
  });

  @override
  Widget build(BuildContext context) {
    final notifications = notificationsFor(
      posts,
      currentUserId,
      DateTime.now(),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('通知')),
      body: notifications.isEmpty
          ? const _EmptyNotifications()
          : ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: notifications.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final notification = notifications[index];
                return Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    leading: CircleAvatar(
                      backgroundColor: Theme.of(
                        context,
                      ).colorScheme.primaryContainer,
                      foregroundColor: Theme.of(context).colorScheme.primary,
                      child: Icon(_iconFor(notification.type), size: 21),
                    ),
                    title: Text(_titleFor(notification.type)),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(_messageFor(notification)),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => PostDetailScreen(
                          post: notification.post,
                          currentUserId: currentUserId,
                          onToggleParticipate: onToggleParticipate,
                          onUpdatePost: onUpdatePost,
                          onDeletePost: onDeletePost,
                          onClosePost: onClosePost,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }

  IconData _iconFor(PostNotificationType type) => switch (type) {
    PostNotificationType.deadlineSoon => Icons.timer_outlined,
    PostNotificationType.eventSoon => Icons.event_available_outlined,
    PostNotificationType.closed => Icons.event_busy_outlined,
    PostNotificationType.full => Icons.groups_outlined,
  };

  String _titleFor(PostNotificationType type) => switch (type) {
    PostNotificationType.deadlineSoon => '締切が近づいています',
    PostNotificationType.eventSoon => '開催が近づいています',
    PostNotificationType.closed => '参加予定の募集が終了しました',
    PostNotificationType.full => '募集が満員になりました',
  };

  String _messageFor(PostNotification notification) {
    final post = notification.post;
    return switch (notification.type) {
      PostNotificationType.deadlineSoon =>
        '${post.title} • 締切 ${formatDateTime(post.deadline)}',
      PostNotificationType.eventSoon =>
        '${post.title} • 開催 ${formatDateTime(post.time)}',
      PostNotificationType.closed => post.title,
      PostNotificationType.full =>
        '${post.title} • ${post.participantCount}人参加',
    };
  }
}

class _EmptyNotifications extends StatelessWidget {
  const _EmptyNotifications();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.notifications_none_rounded,
            size: 48,
            color: Color(0xFF8B9691),
          ),
          SizedBox(height: 12),
          Text('新しい通知はありません'),
        ],
      ),
    );
  }
}
