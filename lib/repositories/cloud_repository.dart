import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import '../models/post.dart';

class CloudRepository {
  final FirebaseFirestore db;
  final FirebaseFunctions functions;

  CloudRepository({FirebaseFirestore? db, FirebaseFunctions? functions})
    : db = db ?? FirebaseFirestore.instance,
      functions =
          functions ?? FirebaseFunctions.instanceFor(region: 'asia-northeast1');

  Future<void> call(String action, Map<String, dynamic> data) async {
    await functions.httpsCallable(action).call(data);
  }

  Stream<List<Post>> posts(String uid) {
    late StreamController<List<Post>> controller;
    final subscriptions =
        <String, StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>{};
    final values = <String, List<Post>>{};
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? groupsSubscription;
    var cancelled = false;
    var blockedIds = <String>{};
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? blocksSubscription;
    void emit() {
      if (!cancelled) {
        controller.add(
          values.values
              .expand((p) => p)
              .where((post) => !blockedIds.contains(post.authorId))
              .toList(),
        );
      }
    }

    controller = StreamController<List<Post>>(
      onListen: () {
        blocksSubscription = db
            .collection('users/$uid/blocks')
            .snapshots()
            .listen((snapshot) {
              blockedIds = snapshot.docs.map((doc) => doc.id).toSet();
              emit();
            }, onError: controller.addError);
        groupsSubscription = db
            .collection('groups')
            .where('members', arrayContains: uid)
            .snapshots()
            .listen((groups) {
              if (cancelled) return;
              final ids = groups.docs.map((g) => g.id).toSet();
              for (final id in subscriptions.keys.toList()) {
                if (!ids.contains(id)) {
                  subscriptions.remove(id)?.cancel();
                  values.remove(id);
                }
              }
              emit();
              for (final id in ids) {
                subscriptions.putIfAbsent(
                  id,
                  () => db
                      .collection('posts')
                      .where('groupId', isEqualTo: id)
                      .snapshots()
                      .listen((snapshot) {
                        if (!subscriptions.containsKey(id)) return;
                        values[id] = snapshot.docs
                            .map((d) => Post.fromJson(d.data()))
                            .toList();
                        emit();
                      }, onError: controller.addError),
                );
              }
            }, onError: controller.addError);
      },
      onCancel: () async {
        cancelled = true;
        await blocksSubscription?.cancel();
        await groupsSubscription?.cancel();
        await Future.wait(subscriptions.values.map((s) => s.cancel()));
      },
    );
    return controller.stream;
  }

  Future<void> save(Post post) => call('savePost', post.toJson());
  Future<void> remove(String id) => call('deletePost', {'id': id});
  Future<void> participate(String id, bool joining) =>
      call('participate', {'id': id, 'joining': joining});
}
