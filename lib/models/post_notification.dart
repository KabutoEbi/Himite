import 'post.dart';

enum PostNotificationType { deadlineSoon, eventSoon, closed, full }

class PostNotification {
  final Post post;
  final PostNotificationType type;

  const PostNotification({required this.post, required this.type});
}

List<PostNotification> notificationsFor(
  List<Post> posts,
  String currentUserId,
  DateTime now,
) {
  final limit = now.add(const Duration(hours: 24));
  final notifications = <PostNotification>[];

  for (final post in posts) {
    final isParticipating = post.isParticipating(currentUserId);
    final isOwner = post.authorId == currentUserId;
    final isClosed = post.isClosedAt(now);

    if (isParticipating && isClosed) {
      notifications.add(
        PostNotification(post: post, type: PostNotificationType.closed),
      );
      continue;
    }
    if (!isClosed &&
        post.deadline.isAfter(now) &&
        !post.deadline.isAfter(limit)) {
      notifications.add(
        PostNotification(post: post, type: PostNotificationType.deadlineSoon),
      );
    }
    if (isParticipating &&
        post.time.isAfter(now) &&
        !post.time.isAfter(limit)) {
      notifications.add(
        PostNotification(post: post, type: PostNotificationType.eventSoon),
      );
    }
    if (isOwner && !isClosed && !post.hasCapacity) {
      notifications.add(
        PostNotification(post: post, type: PostNotificationType.full),
      );
    }
  }
  return notifications;
}

int notificationCountFor(List<Post> posts, String currentUserId) =>
    notificationsFor(posts, currentUserId, DateTime.now()).length;
