import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../widgets/lined_list_view.dart';

import '../repositories/cloud_repository.dart';
import 'group_members_screen.dart';

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  final _cloud = CloudRepository();
  final _uid = FirebaseAuth.instance.currentUser!.uid;
  late Stream<QuerySnapshot<Map<String, dynamic>>> _groups = _watchGroups();
  bool _busy = false;

  Stream<QuerySnapshot<Map<String, dynamic>>> _watchGroups() => _cloud.db
      .collection('groups')
      .where('members', arrayContains: _uid)
      .snapshots();

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('処理に失敗しました。接続と権限を確認して再度お試しください。')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editGroup(String action, {String? id}) async {
    if (!mounted) return;
    final title = switch (action) {
      'createGroup' => 'グループを作成',
      'joinGroup' => '招待コードで参加',
      _ => 'グループ名を変更',
    };
    var input = '';
    var saving = false;
    String? error;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, update) => PopScope(
            canPop: !saving,
            child: AlertDialog(
              title: Text(title),
              content: TextField(
                onChanged: (value) => input = value,
                autofocus: true,
                enabled: !saving,
                maxLength: action == 'joinGroup' ? 64 : 60,
                decoration: InputDecoration(
                  labelText: action == 'joinGroup' ? '招待コード' : 'グループ名',
                  errorText: error,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.pop(dialogContext),
                  child: const Text('キャンセル'),
                ),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final text = input.trim();
                          if (text.isEmpty) {
                            update(() => error = '入力してください');
                            return;
                          }
                          update(() {
                            saving = true;
                            error = null;
                          });
                          try {
                            await _cloud.call(action, {
                              if (action == 'joinGroup')
                                'code': text
                              else
                                'name': text,
                              if (id != null) ...{'id': id, 'action': 'rename'},
                            });
                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext);
                            }
                          } catch (_) {
                            if (dialogContext.mounted) {
                              update(() {
                                saving = false;
                                error = action == 'joinGroup'
                                    ? '参加できません。招待コードと接続を確認してください'
                                    : '保存できませんでした。再度お試しください';
                              });
                            }
                          }
                        },
                  child: Text(
                    saving
                        ? '処理中…'
                        : action == 'joinGroup'
                        ? '参加'
                        : '保存',
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<bool> _confirm(String title, String message) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('キャンセル'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('実行'),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _manage(String id, String action) => _run(() async {
    final data = <String, dynamic>{'id': id, 'action': action};
    if (action == 'transfer' || action == 'remove') {
      final response = await _cloud.functions
          .httpsCallable('getGroupMembers')
          .call({'id': id});
      final members = (response.data['members'] as List)
          .cast<Map>()
          .where((m) => m['uid'] != _uid)
          .toList();
      if (!mounted) return;
      if (members.isEmpty) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('他のメンバーがいません')));
        return;
      }
      final member = await showDialog<Map>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('メンバーを選択'),
          children: [
            for (final member in members)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, member),
                child: Text(member['name'] as String),
              ),
          ],
        ),
      );
      if (member == null || !mounted) return;
      if (!await _confirm(
        action == 'remove' ? 'メンバーを削除しますか？' : '主催者を交代しますか？',
        '対象: ${member['name']}',
      )) {
        return;
      }
      data['userId'] = member['uid'];
    } else {
      if (!await _confirm('招待コードを更新しますか？', '現在の招待コードは使えなくなります。')) return;
    }
    await _cloud.call('manageGroup', data);
  });

  Future<void> _openGroup(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) async {
    final group = doc.data();
    final action = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => GroupMembersScreen(
          groupName: group['name'] as String,
          ownerId: group['ownerId'] as String,
          currentUserId: _uid,
          inviteCode: group['inviteCode'] as String,
          loadMembers: () async {
            final result = await _cloud.functions
                .httpsCallable('getGroupMembers')
                .call({'id': doc.id});
            return (result.data['members'] as List)
                .map((member) => Map<String, dynamic>.from(member as Map))
                .toList();
          },
        ),
      ),
    );
    if (action == null || !mounted) return;
    if (action == 'rename') {
      await _editGroup('manageGroup', id: doc.id);
    } else if (action == 'leave') {
      await _run(() async {
        if (await _confirm(
          'グループを退会しますか？',
          '${group['name']} の募集を閲覧できなくなります。',
        )) {
          await _cloud.call('leaveGroup', {'id': doc.id});
        }
      });
    } else {
      await _manage(doc.id, action);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      automaticallyImplyLeading: false,
      centerTitle: true,
      title: const Text('グループ'),
      actions: [
        PopupMenuButton<String>(
          tooltip: 'グループを追加',
          icon: const Icon(Icons.add_rounded),
          enabled: !_busy,
          onSelected: (action) => _editGroup(action),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'createGroup', child: Text('グループを作成')),
            PopupMenuItem(value: 'joinGroup', child: Text('招待コードで参加')),
          ],
        ),
      ],
    ),
    body: Column(
      children: [
        if (_busy) const LinearProgressIndicator(),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _groups,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('グループを取得できませんでした'),
                      TextButton(
                        onPressed: () =>
                            setState(() => _groups = _watchGroups()),
                        child: const Text('再試行'),
                      ),
                    ],
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final groups = snapshot.data!.docs.toList()
                ..sort(
                  (a, b) => (a.data()['name'] as String).compareTo(
                    b.data()['name'] as String,
                  ),
                );
              if (groups.isEmpty) {
                return const Center(
                  child: Text(
                    '参加中のグループはありません\n右上の＋から作成・参加できます',
                    textAlign: TextAlign.center,
                  ),
                );
              }
              return LinedListView(
                itemCount: groups.length,
                itemBuilder: (context, index) {
                  final doc = groups[index], group = doc.data();
                  return Material(
                    color: Colors.white,
                    child: InkWell(
                      onTap: _busy ? null : () => _openGroup(doc),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          group['name'] as String,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    ),
  );
}
