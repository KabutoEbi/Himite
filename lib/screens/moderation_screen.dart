import 'package:flutter/material.dart';
import '../repositories/cloud_repository.dart';

class ModerationScreen extends StatefulWidget {
  const ModerationScreen({super.key});
  @override
  State<ModerationScreen> createState() => _ModerationScreenState();
}

class _ModerationScreenState extends State<ModerationScreen> {
  final _cloud = CloudRepository();
  List<Map> _reports = [];
  bool _loading = true;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await _cloud.functions
          .httpsCallable('listReports')
          .call();
      if (mounted) {
        setState(
          () => _reports = (response.data['reports'] as List).cast<Map>(),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _error = '通報を取得できません。管理者権限を確認してください');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resolve(Map report, bool remove) async {
    if (remove) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('通報された募集を削除しますか？'),
          content: const Text('削除は元に戻せません。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('キャンセル'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('削除'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      await _cloud.call('resolveReport', {
        'id': report['id'],
        'removePost': remove,
      });
      await _load();
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = '対応結果を保存できませんでした';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('通報の確認'),
      actions: [
        IconButton(
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh),
          tooltip: '更新',
        ),
      ],
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
        ? Center(child: Text(_error!))
        : _reports.isEmpty
        ? const Center(child: Text('通報はありません'))
        : ListView(
            children: [
              for (final report in _reports)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          report['title'] as String? ?? '募集',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(report['reason'] as String? ?? ''),
                        Text(report['status'] == 'resolved' ? '対応済み' : '未対応'),
                        if (report['status'] != 'resolved')
                          Wrap(
                            spacing: 12,
                            children: [
                              TextButton(
                                onPressed: () => _resolve(report, false),
                                child: const Text('対応済みにする'),
                              ),
                              TextButton(
                                onPressed: () => _resolve(report, true),
                                child: const Text('募集を削除'),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
  );
}
