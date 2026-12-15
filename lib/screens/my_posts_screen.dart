import 'dart:async';
import 'package:flutter/material.dart';

import '../models/post.dart';
import '../widgets/post_list.dart';
import 'post_detail_screen.dart';

class MyPostsScreen extends StatefulWidget {
  final List<Post> posts;
  final String currentUserId;
  final FutureOr<void> Function(Post) onUpdatePost;
  final FutureOr<void> Function(String) onDeletePost;
  final FutureOr<void> Function(String) onClosePost;
  final FutureOr<void> Function(String) onToggleParticipate;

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
          automaticallyImplyLeading: false,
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
            PostList(
              posts: hosting,
              emptyIcon: Icons.campaign_outlined,
              emptyMessage: '主催中の募集はありません',
              onTap: _openPost,
            ),
            PostList(
              posts: joining,
              emptyIcon: Icons.event_available_outlined,
              emptyMessage: '参加予定の募集はありません',
              onTap: _openPost,
            ),
            PostList(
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
