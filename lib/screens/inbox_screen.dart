import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../models/app_notice.dart';
import '../utils/date_time_format.dart';

class InboxScreen extends StatefulWidget {
  final ValueListenable<AsyncSnapshot<List<AppNotice>>> notices;
  final Future<void> Function(AppNotice) onRead;
  final Future<void> Function(List<AppNotice>) onReadAll;
  final Future<void> Function(AppNotice)? onOpen;
  const InboxScreen({
    super.key,
    required this.notices,
    required this.onRead,
    required this.onReadAll,
    this.onOpen,
  });
  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  bool _busy = false;
  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('既読の更新に失敗しました')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => ValueListenableBuilder<AsyncSnapshot<List<AppNotice>>>(
    valueListenable: widget.notices,
    builder: (context, snapshot, _) {
      final notices = snapshot.data ?? [];
      return Scaffold(
        appBar: AppBar(
          title: const Text('通知'),
          actions: [
            TextButton(
              onPressed: _busy || !notices.any((n) => !n.read)
                  ? null
                  : () => _run(() => widget.onReadAll(notices)),
              child: const Text('すべて既読'),
            ),
          ],
        ),
        body: snapshot.hasError
            ? const Center(child: Text('通知を取得できません'))
            : snapshot.connectionState == ConnectionState.waiting
            ? const Center(child: CircularProgressIndicator())
            : notices.isEmpty
            ? const Center(child: Text('新しい通知はありません'))
            : ListView.separated(
                itemCount: notices.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final notice = notices[index];
                  return ListTile(
                    leading: Icon(
                      notice.read
                          ? Icons.notifications_none
                          : Icons.mark_email_unread_outlined,
                    ),
                    title: Text(
                      notice.title,
                      style: TextStyle(
                        fontWeight: notice.read
                            ? FontWeight.normal
                            : FontWeight.bold,
                      ),
                    ),
                    subtitle: Text(
                      '${notice.body}${notice.createdAt == null ? '' : '\n${formatDateTime(notice.createdAt!)}'}',
                    ),
                    isThreeLine: notice.createdAt != null,
                    trailing: notice.read ? null : const Text('未読'),
                    onTap: _busy
                        ? null
                        : () => _run(() async {
                            if (!notice.read) await widget.onRead(notice);
                            await widget.onOpen?.call(notice);
                          }),
                  );
                },
              ),
      );
    },
  );
}
