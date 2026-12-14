import 'package:flutter_test/flutter_test.dart';
import 'package:himite/models/post.dart';
import 'package:himite/models/post_notification.dart';

void main() {
  final now = DateTime(2026, 12, 14, 12);
  Post post({required DateTime deadline, bool closed = false}) => Post(
    id: 'post',
    authorId: 'owner',
    title: 'Lunch',
    place: 'Cafe',
    time: now.add(const Duration(hours: 3)),
    deadline: deadline,
    number: 1,
    group: 'Friends',
    createdAt: now,
    isManuallyClosed: closed,
    participantIds: {'member'},
  );

  test(
    'participating member receives one closed notice instead of reminders',
    () {
      final notices = notificationsFor(
        [post(deadline: now.add(const Duration(hours: 1)), closed: true)],
        'member',
        now,
      );
      expect(notices.map((n) => n.type), [PostNotificationType.closed]);
    },
  );

  test(
    'deadline horizon includes exactly 24 hours but excludes later dates',
    () {
      expect(
        notificationsFor(
          [post(deadline: now.add(const Duration(hours: 24)))],
          'outsider',
          now,
        ).map((n) => n.type),
        [PostNotificationType.deadlineSoon],
      );
      expect(
        notificationsFor(
          [post(deadline: now.add(const Duration(hours: 24, seconds: 1)))],
          'outsider',
          now,
        ),
        isEmpty,
      );
    },
  );

  test('only the owner receives the full-capacity notice', () {
    final p = post(deadline: now.add(const Duration(hours: 2)));
    expect(
      notificationsFor([p], 'owner', now).map((n) => n.type),
      contains(PostNotificationType.full),
    );
    expect(
      notificationsFor([p], 'member', now).map((n) => n.type),
      isNot(contains(PostNotificationType.full)),
    );
  });
}
