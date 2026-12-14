import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../repositories/cloud_repository.dart';

class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});
  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  final _pending = <String>{};
  Future<void> _unblock(String uid) async {
    if (_pending.contains(uid)) return;
    setState(() => _pending.add(uid));
    try {
      await CloudRepository().call('blockUser', {
        'userId': uid,
        'blocked': false,
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('解除できませんでした')));
      }
    } finally {
      if (mounted) setState(() => _pending.remove(uid));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('ブロックしたユーザー')),
    body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users/${FirebaseAuth.instance.currentUser!.uid}/blocks')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Center(child: Text('一覧を取得できません'));
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.data!.docs.isEmpty) {
          return const Center(child: Text('ブロックしたユーザーはいません'));
        }
        return ListView(
          children: [
            for (final doc in snapshot.data!.docs)
              ListTile(
                title: Text(doc.data()['name'] as String? ?? 'ユーザー'),
                trailing: TextButton(
                  onPressed: _pending.contains(doc.id)
                      ? null
                      : () => _unblock(doc.id),
                  child: const Text('解除'),
                ),
              ),
          ],
        );
      },
    ),
  );
}
