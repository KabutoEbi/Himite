import 'package:flutter/material.dart';
import '../widgets/lined_list_view.dart';
import 'package:flutter/services.dart';

class GroupMembersScreen extends StatefulWidget {
  final String groupName;
  final String ownerId;
  final String currentUserId;
  final String inviteCode;
  final Future<List<Map<String, dynamic>>> Function() loadMembers;

  const GroupMembersScreen({
    super.key,
    required this.groupName,
    required this.ownerId,
    required this.currentUserId,
    required this.inviteCode,
    required this.loadMembers,
  });

  @override
  State<GroupMembersScreen> createState() => _GroupMembersScreenState();
}

class _GroupMembersScreenState extends State<GroupMembersScreen> {
  late Future<List<Map<String, dynamic>>> _members = widget.loadMembers();

  Future<void> _showInvite() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('招待コード'),
      content: SelectableText(widget.inviteCode),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('閉じる'),
        ),
        TextButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: widget.inviteCode));
            if (context.mounted) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('招待コードをコピーしました')));
            }
          },
          child: const Text('コピー'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.groupName),
      actions: [
        PopupMenuButton<String>(
          tooltip: 'グループの操作',
          onSelected: (action) {
            if (action == 'invite') {
              _showInvite();
            } else {
              Navigator.pop(context, action);
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'invite', child: Text('招待コードを確認')),
            if (widget.ownerId == widget.currentUserId) ...[
              const PopupMenuItem(value: 'rename', child: Text('名前を変更')),
              const PopupMenuItem(value: 'transfer', child: Text('主催者を交代')),
              const PopupMenuItem(value: 'remove', child: Text('メンバーを削除')),
              const PopupMenuItem(
                value: 'rotateInvite',
                child: Text('招待コードを更新'),
              ),
            ] else
              const PopupMenuItem(value: 'leave', child: Text('グループを退会')),
          ],
        ),
      ],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _members,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('メンバーを取得できませんでした'),
                TextButton(
                  onPressed: () => setState(() {
                    _members = widget.loadMembers();
                  }),
                  child: const Text('再試行'),
                ),
              ],
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final members = snapshot.data!;
        if (members.isEmpty) {
          return const Center(child: Text('メンバーがいません'));
        }
        return LinedListView(
          itemCount: members.length,
          itemBuilder: (context, index) {
            final member = members[index];
            return ListTile(
              title: Text(member['name'] as String),
              trailing: member['uid'] == widget.ownerId
                  ? const Text('主催者')
                  : null,
            );
          },
        );
      },
    ),
  );
}
