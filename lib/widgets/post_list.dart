import 'package:flutter/material.dart';
import '../models/post.dart';
import '../utils/date_time_format.dart';
import 'post_status_chip.dart';

class PostList extends StatelessWidget {
  final List<Post> posts;
  final IconData emptyIcon;
  final String emptyMessage;
  final ValueChanged<Post> onTap;

  const PostList({
    super.key,
    required this.posts,
    required this.emptyIcon,
    required this.emptyMessage,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (posts.isEmpty) {
      return _EmptyState(icon: emptyIcon, message: emptyMessage);
    }

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: posts.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final post = posts[index];
        final isClosed = post.isClosedAt(DateTime.now());
        return Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 10,
            ),
            onTap: () => onTap(post),
            title: Text(
              post.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '${post.place} • ${formatDateTime(post.time)}\n'
                '${post.participantCount}${post.number > 0 ? '/${post.number}' : ''}人参加',
              ),
            ),
            isThreeLine: true,
            trailing: PostStatusChip(
              isClosed: isClosed,
              isFull: !post.hasCapacity,
            ),
          ),
        );
      },
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;

  const _EmptyState({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: const Color(0xFF8B9691)),
          const SizedBox(height: 12),
          Text(message),
        ],
      ),
    );
  }
}
