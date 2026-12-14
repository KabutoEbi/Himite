import 'dart:async';
import 'package:flutter/material.dart';
import '../models/post.dart';
import '../utils/date_time_format.dart';

class PostCard extends StatelessWidget {
  final Post post;
  final String currentUserId;
  final DateTime now;
  final VoidCallback onOpen;
  final FutureOr<void> Function(Post) onShowParticipants;
  final FutureOr<void> Function(String) onToggleParticipate;
  const PostCard({
    super.key,
    required this.post,
    required this.currentUserId,
    required this.now,
    required this.onOpen,
    required this.onShowParticipants,
    required this.onToggleParticipate,
  });
  @override
  Widget build(BuildContext context) {
    final isParticipating = post.isParticipating(currentUserId);
    final isClosed = post.isClosedAt(now);
    final canJoin = post.canToggleParticipation(currentUserId, now);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      post.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    post.group,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _PostMetaRow(icon: Icons.location_on_outlined, text: post.place),
              const SizedBox(height: 5),
              _PostMetaRow(
                icon: Icons.calendar_today_outlined,
                text: formatDateTime(post.time),
              ),
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 8),
              Row(
                children: [
                  TextButton.icon(
                    key: ValueKey('participants-${post.id}'),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => onShowParticipants(post),
                    icon: const Icon(Icons.group_outlined, size: 17),
                    label: Text(
                      post.number > 0
                          ? '${post.participantCount}/${post.number}人'
                          : '${post.participantCount}人',
                    ),
                  ),
                  const SizedBox(width: 10),
                  _CapacityIndicator(post: post),
                  const Spacer(),
                  Text(
                    '締切 ${formatDateTime(post.deadline)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    iconSize: 21,
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      isParticipating
                          ? Icons.check_circle
                          : Icons.check_circle_outline,
                      color: isParticipating
                          ? Theme.of(context).colorScheme.primary
                          : null,
                    ),
                    onPressed: canJoin
                        ? () => onToggleParticipate(post.id)
                        : null,
                    tooltip: isParticipating
                        ? '参加を取り消す'
                        : isClosed
                        ? '募集は終了しました'
                        : !post.hasCapacity
                        ? '定員に達しました'
                        : '参加予定にする',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CapacityIndicator extends StatelessWidget {
  final Post post;

  const _CapacityIndicator({required this.post});

  @override
  Widget build(BuildContext context) {
    if (post.number <= 0) {
      return const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.all_inclusive_rounded, size: 15, color: Color(0xFF66736D)),
          SizedBox(width: 5),
          Text(
            '定員なし',
            style: TextStyle(fontSize: 12, color: Color(0xFF66736D)),
          ),
        ],
      );
    }

    final remaining = (post.number - post.participantCount).clamp(
      0,
      post.number,
    );
    final isFull = remaining == 0;
    return Text(
      isFull ? '満員' : '残り$remaining人',
      key: ValueKey('remaining-capacity-${post.id}'),
      style: TextStyle(
        color: isFull
            ? const Color(0xFF8B9691)
            : Theme.of(context).colorScheme.primary,
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _PostMetaRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _PostMetaRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: const Color(0xFF66736D)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, color: Color(0xFF66736D)),
          ),
        ),
      ],
    );
  }
}
