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
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                post.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              _PostMetaRow(icon: Icons.location_on_outlined, text: post.place),
              const SizedBox(height: 5),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _PostMetaRow(
                      icon: Icons.calendar_today_outlined,
                      text: formatDateTime(post.time),
                      maxLines: 2,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _PostMetaRow(
                      icon: Icons.schedule_outlined,
                      text: formatDateTime(post.deadline),
                      maxLines: 2,
                      alignEnd: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            post.group,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.primary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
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
                      ],
                    ),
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

class _PostMetaRow extends StatelessWidget {
  final IconData icon;
  final String text;
  final int maxLines;
  final bool alignEnd;

  const _PostMetaRow({
    required this.icon,
    required this.text,
    this.maxLines = 1,
    this.alignEnd = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: alignEnd
          ? MainAxisAlignment.end
          : MainAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: const Color(0xFF66736D)),
        const SizedBox(width: 6),
        Flexible(
          fit: alignEnd ? FlexFit.loose : FlexFit.tight,
          child: Text(
            text,
            textAlign: alignEnd ? TextAlign.right : TextAlign.left,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, color: Color(0xFF66736D)),
          ),
        ),
      ],
    );
  }
}
