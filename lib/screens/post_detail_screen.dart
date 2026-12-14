import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/post.dart';
import '../utils/date_time_format.dart';
import '../widgets/participant_list.dart';
import '../widgets/post_status_chip.dart';
import 'create_post_screen.dart';

enum _OwnerAction { edit, close, delete }

class PostDetailScreen extends StatefulWidget {
  final Post post;
  final String currentUserId;
  final void Function(String) onToggleParticipate;
  final void Function(Post) onUpdatePost;
  final void Function(String) onDeletePost;
  final void Function(String) onClosePost;

  const PostDetailScreen({
    super.key,
    required this.post,
    required this.currentUserId,
    required this.onToggleParticipate,
    required this.onUpdatePost,
    required this.onDeletePost,
    required this.onClosePost,
  });

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  late Post _post;

  @override
  void initState() {
    super.initState();
    _post = widget.post;
  }

  @override
  Widget build(BuildContext context) {
    if (Firebase.apps.isNotEmpty && _post.groupId != null) {
      return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.doc('posts/${_post.id}').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Scaffold(
              appBar: AppBar(),
              body: const Center(child: Text('募集を取得できません')),
            );
          }
          if (snapshot.hasData && !snapshot.data!.exists) {
            return Scaffold(
              appBar: AppBar(),
              body: const Center(child: Text('募集は削除されました')),
            );
          }
          if (snapshot.data?.data() != null) {
            _post = Post.fromJson(snapshot.data!.data()!);
          }
          return _buildDetail(context);
        },
      );
    }
    return _buildDetail(context);
  }

  Widget _buildDetail(BuildContext context) {
    final post = _post;
    final isOwner = post.authorId == widget.currentUserId;
    final isClosed = post.isClosedAt(DateTime.now());
    final isParticipating = post.isParticipating(widget.currentUserId);
    final isFull = !post.hasCapacity;
    final canToggle = post.canToggleParticipation(
      widget.currentUserId,
      DateTime.now(),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('募集詳細'),
        actions: [
          if (isOwner)
            PopupMenuButton<_OwnerAction>(
              tooltip: '募集を管理',
              onSelected: _handleOwnerAction,
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: _OwnerAction.edit,
                  child: ListTile(
                    leading: Icon(Icons.edit_outlined),
                    title: Text('編集'),
                  ),
                ),
                if (!isClosed)
                  const PopupMenuItem(
                    value: _OwnerAction.close,
                    child: ListTile(
                      leading: Icon(Icons.stop_circle_outlined),
                      title: Text('募集を終了'),
                    ),
                  ),
                const PopupMenuItem(
                  value: _OwnerAction.delete,
                  child: ListTile(
                    leading: Icon(Icons.delete_outline),
                    title: Text('削除'),
                  ),
                ),
              ],
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  post.title,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              PostStatusChip(isClosed: isClosed, isFull: isFull),
            ],
          ),
          const SizedBox(height: 20),
          _InfoRow(icon: Icons.place_outlined, label: '場所', value: post.place),
          _InfoRow(
            icon: Icons.schedule,
            label: '開催日時',
            value: formatDateTime(post.time),
          ),
          _InfoRow(
            icon: Icons.timer_outlined,
            label: '参加締切',
            value: formatDateTime(post.deadline),
          ),
          _InfoRow(
            icon: Icons.groups_outlined,
            label: 'グループ',
            value: post.group,
          ),
          _InfoRow(
            icon: Icons.people_outline,
            label: '参加人数',
            value: post.number > 0
                ? '${post.participantCount}/${post.number}人'
                : '${post.participantCount}人（定員なし）',
          ),
          const Divider(height: 32),
          Text('参加者', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          ParticipantList(participants: post.participants),
          const SizedBox(height: 24),
          FilledButton.icon(
            key: const ValueKey('detail-participate-button'),
            onPressed: canToggle
                ? () {
                    widget.onToggleParticipate(post.id);
                    setState(() {});
                  }
                : null,
            icon: Icon(isParticipating ? Icons.close : Icons.check),
            label: Text(
              isParticipating
                  ? '参加を取り消す'
                  : isClosed
                  ? '募集は終了しました'
                  : isFull
                  ? '定員に達しました'
                  : 'この募集に参加する',
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleOwnerAction(_OwnerAction action) async {
    switch (action) {
      case _OwnerAction.edit:
        await _editPost();
      case _OwnerAction.close:
        await _closePost();
      case _OwnerAction.delete:
        await _deletePost();
    }
  }

  Future<void> _editPost() async {
    final updatedPost = await Navigator.of(context).push<Post>(
      MaterialPageRoute(
        builder: (_) => CreatePostScreen(
          currentUserId: widget.currentUserId,
          initialPost: _post,
        ),
      ),
    );
    if (updatedPost == null || !mounted) return;
    widget.onUpdatePost(updatedPost);
    setState(() => _post = updatedPost);
  }

  Future<void> _closePost() async {
    final confirmed = await _showConfirmation(
      title: '募集を終了しますか？',
      message: '終了後は新しく参加できません。',
      actionLabel: '終了する',
    );
    if (!confirmed || !mounted) return;
    widget.onClosePost(_post.id);
    setState(() => _post = _post.copyWith(isManuallyClosed: true));
  }

  Future<void> _deletePost() async {
    final confirmed = await _showConfirmation(
      title: '募集を削除しますか？',
      message: '削除した募集は元に戻せません。',
      actionLabel: '削除する',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    final navigator = Navigator.of(context);
    widget.onDeletePost(_post.id);
    navigator.popUntil((route) => route.isFirst);
  }

  Future<bool> _showConfirmation({
    required String title,
    required String message,
    required String actionLabel,
    bool isDestructive = false,
  }) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('キャンセル'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                style: isDestructive
                    ? TextButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                      )
                    : null,
                child: Text(actionLabel),
              ),
            ],
          ),
        ) ??
        false;
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22),
          const SizedBox(width: 12),
          SizedBox(
            width: 80,
            child: Text(label, style: Theme.of(context).textTheme.labelLarge),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
