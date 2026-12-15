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
      appBar: AppBar(title: const Text('アカウント管理')),
      body: ListView(
        children: [
          if (busy) const LinearProgressIndicator(),
          ListTile(
            title: const Text('端末内の募集を移行'),
            subtitle: const Text('現在のアカウントが作成した募集を指定グループへコピー'),
            onTap: busy ? null : () => _migratePosts(),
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
