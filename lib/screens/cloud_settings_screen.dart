import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/notification_service.dart';
import '../repositories/account_repository.dart';
import 'package:flutter/material.dart';
import '../repositories/cloud_repository.dart';
import '../repositories/post_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'blocked_users_screen.dart';
import 'moderation_screen.dart';

class CloudSettingsScreen extends StatefulWidget {
  final Future<void> Function()? onEnableNotifications;
  const CloudSettingsScreen({super.key, this.onEnableNotifications});
  @override
  State<CloudSettingsScreen> createState() => _CloudSettingsScreenState();
}

class _CloudSettingsScreenState extends State<CloudSettingsScreen> {
  final _account = AccountRepository();

  final cloud = CloudRepository();
  bool busy = false;
  Future<String?> input(String title, {bool password = false}) async {
    String value = '';
    return showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: TextField(obscureText: password, onChanged: (v) => value = v),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('キャンセル'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, value),
            child: const Text('実行'),
          ),
        ],
      ),
    );
  }

  Future<void> run(Future<void> Function() action) async {
    setState(() => busy = true);
    try {
      await action();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('完了しました')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('処理に失敗しました: $e')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<QueryDocumentSnapshot<Map<String, dynamic>>?> _chooseGroup({
    bool ownedOnly = false,
  }) async {
    final snapshot = await cloud.db
        .collection('groups')
        .where('members', arrayContains: _account.user.uid)
        .get();
    final groups = snapshot.docs
        .where((g) => !ownedOnly || g.data()['ownerId'] == _account.user.uid)
        .toList();
    if (groups.isEmpty) {
      throw StateError(ownedOnly ? '管理できるグループがありません' : '参加中のグループがありません');
    }
    if (!mounted) return null;
    return showDialog<QueryDocumentSnapshot<Map<String, dynamic>>>(
      context: context,
      builder: (c) => SimpleDialog(
        title: Text(ownedOnly ? '管理するグループ' : 'グループを選択'),
        children: [
          for (final group in groups)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, group),
              child: Text(group.data()['name'] as String),
            ),
        ],
      ),
    );
  }

  Future<String?> _chooseMember(String groupId, String action) async {
    final response = await cloud.functions
        .httpsCallable('getGroupMembers')
        .call({'id': groupId});
    final members = (response.data['members'] as List).cast<Map>();
    if (!mounted) return null;
    final uid = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('メンバーを選択'),
        children: [
          for (final member in members.where(
            (m) => m['uid'] != _account.user.uid,
          ))
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, member['uid'] as String),
              child: Text(member['name'] as String),
            ),
        ],
      ),
    );
    if (uid == null || !mounted) return null;
    final name = members.firstWhere((m) => m['uid'] == uid)['name'];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(action == 'remove' ? 'メンバーを削除しますか？' : '主催者を交代しますか？'),
        content: Text('対象: $name'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('キャンセル'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('実行'),
          ),
        ],
      ),
    );
    return confirmed == true ? uid : null;
  }

  Future<void> _migratePosts() => run(() async {
    final user = _account.user;

    final repository = await PostRepository.open();
    final posts = repository
        .loadPosts()
        .where((p) => p.authorId == user.uid)
        .toList();
    if (posts.isEmpty) {
      throw StateError('移行対象の募集がありません。旧local-userの募集は所有者を特定できないため対象外です。');
    }
    final group = await _chooseGroup();
    if (group == null) return;
    for (final post in posts) {
      await cloud.save(post.copyWith(groupId: group.id));
    }
  });

  Future<void> _manageGroup() => run(() async {
    final group = await _chooseGroup(ownedOnly: true);
    if (group == null || !mounted) return;
    final id = group.id;
    final action = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('グループ操作'),
        children: [
          for (final entry in {
            'rename': '名前を変更',
            'transfer': '主催者を交代',
            'remove': 'メンバーを削除',
            'rotateInvite': '招待コードを更新',
          }.entries)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, entry.key),
              child: Text(entry.value),
            ),
        ],
      ),
    );
    if (action == null) return;
    final data = <String, dynamic>{'id': id.trim(), 'action': action};
    if (action == 'rename') {
      final name = await input('新しい名前');
      if (name == null) return;
      data['name'] = name;
    }
    if (action == 'transfer' || action == 'remove') {
      final uid = await _chooseMember(id, action);
      if (uid == null) return;
      data['userId'] = uid.trim();
    }
    await cloud.call('manageGroup', data);
  });

  Future<void> _createGroup() => run(() async {
    final name = await input('グループ名');
    if (name == null) return;
    await cloud.call('createGroup', {'name': name});
  });

  Future<void> _joinGroup() => run(() async {
    final code = await input('招待コード');
    if (code == null) return;
    await cloud.call('joinGroup', {'code': code.trim()});
  });

  Future<void> _leaveGroup(QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
      run(() async {
        final answer = await input('退会する場合は「退会」と入力');
        if (answer == '退会') {
          await cloud.call('leaveGroup', {'id': doc.id});
        }
      });

  Future<void> _renameAccount() => run(() async {
    final name = await input('新しい表示名');
    if (name == null || name.trim().isEmpty) return;
    await _account.rename(name);
  });

  Future<void> _verifyEmail() => run(() async {
    await _account.sendVerification();
  });

  Future<void> _resetPassword() => run(() async {
    await _account.resetPassword();
  });

  Future<void> _enableNotifications() => run(() async {
    await widget.onEnableNotifications?.call();
  });

  Future<void> _deleteAccount() => run(() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('アカウントを削除しますか？'),
        content: const Text(
          '作成した募集・参加情報・通知などのデータを削除します。主催者のグループは次のメンバーへ引き継ぎ、1人だけのグループは削除します。この操作は元に戻せません。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('キャンセル'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('削除へ進む'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final password = await input('本人確認：パスワード', password: true);
    if (password == null) return;
    await _account.delete(password);
    if (mounted) {
      Navigator.of(context).popUntil((r) => r.isFirst);
    }
  });

  @override
  Widget build(BuildContext context) {
    final user = _account.user;
    return Scaffold(
      appBar: AppBar(title: const Text('グループ・アカウント管理')),
      body: ListView(
        children: [
          if (busy) const LinearProgressIndicator(),
          ListTile(
            title: const Text('端末内の募集を移行'),
            subtitle: const Text('現在のアカウントが作成した募集を指定グループへコピー'),
            onTap: busy ? null : () => _migratePosts(),
          ),
          ListTile(
            title: const Text('グループを管理'),
            subtitle: const Text('名前変更・主催者交代・メンバー削除・招待コード更新'),
            onTap: busy ? null : () => _manageGroup(),
          ),
          ListTile(
            title: const Text('グループを作成'),
            onTap: busy ? null : () => _createGroup(),
          ),
          ListTile(
            title: const Text('招待コードで参加'),
            onTap: busy ? null : () => _joinGroup(),
          ),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: cloud.db
                .collection('groups')
                .where('members', arrayContains: user.uid)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const ListTile(title: Text('グループを取得できません'));
              }
              return Column(
                children: [
                  for (final doc in snapshot.data?.docs ?? [])
                    ListTile(
                      title: Text(doc.data()['name']),
                      subtitle: SelectableText(
                        '${(doc.data()['members'] as List).length}人のメンバー\n招待コード: ${doc.data()['inviteCode']}',
                      ),
                      trailing: doc.data()['ownerId'] == user.uid
                          ? const Text('主催者')
                          : IconButton(
                              tooltip: '退会',
                              icon: const Icon(Icons.exit_to_app),
                              onPressed: busy ? null : () => _leaveGroup(doc),
                            ),
                    ),
                ],
              );
            },
          ),
          const Divider(),
          ListTile(
            title: const Text('ブロックしたユーザー'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const BlockedUsersScreen(),
              ),
            ),
          ),
          FutureBuilder<IdTokenResult>(
            future: user.getIdTokenResult(),
            builder: (context, snapshot) =>
                snapshot.data?.claims?['moderator'] == true
                ? ListTile(
                    title: const Text('通報の確認'),
                    subtitle: const Text('管理者専用'),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ModerationScreen(),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          ListTile(
            title: const Text('表示名を変更'),
            onTap: busy ? null : () => _renameAccount(),
          ),
          ListTile(
            title: const Text('メールアドレスの確認'),
            subtitle: Text(user.emailVerified ? '確認済み' : '未確認'),
            onTap: busy ? null : () => _verifyEmail(),
          ),
          ListTile(
            title: const Text('パスワード再設定メール'),
            onTap: busy ? null : () => _resetPassword(),
          ),
          ListTile(
            title: const Text('プッシュ通知を有効にする'),
            subtitle: NotificationService.pushSupported
                ? null
                : const Text('iOSは準備中です。アプリ内の通知をご利用ください'),
            onTap:
                busy ||
                    !NotificationService.pushSupported ||
                    widget.onEnableNotifications == null
                ? null
                : () => _enableNotifications(),
          ),
          ListTile(
            title: const Text('アカウントを削除'),
            onTap: busy ? null : () => _deleteAccount(),
          ),
        ],
      ),
    );
  }
}
