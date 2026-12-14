import 'package:flutter/material.dart';
import '../repositories/cloud_repository.dart';

class ReportScreen extends StatefulWidget {
  final String postId;
  const ReportScreen({super.key, required this.postId});
  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  final _controller = TextEditingController();
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy) return;
    if (_controller.text.trim().isEmpty) {
      setState(() => _error = '理由を入力してください');
      return;
    }
    setState(() => _busy = true);
    try {
      await CloudRepository().call('reportPost', {
        'id': widget.postId,
        'reason': _controller.text.trim(),
      });
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) setState(() => _error = '送信できませんでした。再試行してください');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('募集を通報')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('不適切な内容や迷惑行為について、運営者にお知らせください。'),
        const SizedBox(height: 16),
        TextField(
          controller: _controller,
          maxLength: 1000,
          maxLines: 6,
          decoration: InputDecoration(labelText: '通報の理由', errorText: _error),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _busy ? null : _send,
          child: Text(_busy ? '送信中…' : '通報を送信'),
        ),
      ],
    ),
  );
}
