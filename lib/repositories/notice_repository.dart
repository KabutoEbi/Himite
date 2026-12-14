import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/app_notice.dart';

class NoticeRepository {
  final FirebaseFirestore db;
  NoticeRepository({FirebaseFirestore? db})
    : db = db ?? FirebaseFirestore.instance;

  Stream<List<AppNotice>> watch(String uid) => db
      .collection('users/$uid/notifications')
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map(
        (snapshot) => snapshot.docs.map((doc) {
          final data = doc.data();
          return AppNotice(
            id: doc.id,
            title: data['title'] as String? ?? 'お知らせ',
            body: data['body'] as String? ?? '',
            read: data['read'] == true,
            createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
            postId: data['postId'] as String?,
          );
        }).toList(),
      );

  Future<void> markRead(String uid, String id) =>
      db.doc('users/$uid/notifications/$id').update({'read': true});

  Future<void> markAllRead(String uid, Iterable<AppNotice> notices) async {
    final batch = db.batch();
    for (final notice in notices.where((n) => !n.read).take(100)) {
      batch.update(db.doc('users/$uid/notifications/${notice.id}'), {
        'read': true,
      });
    }
    await batch.commit();
  }
}
