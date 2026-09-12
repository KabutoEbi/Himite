import 'package:flutter/material.dart';

import '../models/post.dart';
import '../utils/date_time_format.dart';
import '../widgets/post_status_chip.dart';
import 'post_detail_screen.dart';

class MyPostsScreen extends StatefulWidget {
  final List<Post> posts;
  final String currentUserId;
  final void Function(Post) onUpdatePost;
  final void Function(String) onDeletePost;
  final void Function(String) onClosePost;
  final void Function(String) onToggleParticipate;

  const MyPostsScreen({
    super.key,
    required this.posts,
    required this.currentUserId,
    required this.onUpdatePost,
    required this.onDeletePost,
    required this.onClosePost,
    required this.onToggleParticipate,
  });

  @override
  State<MyPostsScreen> createState() => _MyPostsScreenState();
}

class _MyPostsScreenState extends State<MyPostsScreen> {
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final hosting =
        widget.posts
            .where(
              (post) =>
                  post.authorId == widget.currentUserId &&
                  !post.isClosedAt(now),
            )
            .toList()
          ..sort((a, b) => a.time.compareTo(b.time));
    final joining =
        widget.posts
            .where(
              (post) =>
                  post.isParticipating(widget.currentUserId) &&
                  !post.isClosedAt(now),
            )
            .toList()
          ..sort((a, b) => a.time.compareTo(b.time));
    final closed =
        widget.posts
            .where(
              (post) =>
                  post.isClosedAt(now) &&
                  (post.authorId == widget.currentUserId ||
                      post.isParticipating(widget.currentUserId)),
            )
            .toList()
          ..sort((a, b) => b.time.compareTo(a.time));

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('自分の予定'),
          bottom: const TabBar(
            tabs: [
              Tab(text: '主催中'),
              Tab(text: '参加予定'),
              Tab(text: '終了済み'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _PostList(
              posts: hosting,
              emptyIcon: Icons.campaign_outlined,
              emptyMessage: '主催中の募集はありません',
              onTap: _openPost,
            ),
            _PostList(
              posts: joining,
              emptyIcon: Icons.event_available_outlined,
              emptyMessage: '参加予定の募集はありません',
              onTap: _openPost,
            ),
            _PostList(
              posts: closed,
              emptyIcon: Icons.history_rounded,
              emptyMessage: '終了した予定はありません',
              onTap: _openPost,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openPost(Post post) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => PostDetailScreen(
          post: post,
          currentUserId: widget.currentUserId,
          onUpdatePost: widget.onUpdatePost,
          onDeletePost: widget.onDeletePost,
          onClosePost: widget.onClosePost,
          onToggleParticipate: widget.onToggleParticipate,
        ),
      ),
    );
    if (mounted) setState(() {});
  }
}

class _PostList extends StatelessWidget {
  final List<Post> posts;
  final IconData emptyIcon;
  final String emptyMessage;
  final ValueChanged<Post> onTap;

  const _PostList({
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
