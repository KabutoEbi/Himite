import 'dart:async';
import 'package:flutter/material.dart';
import '../widgets/lined_list_view.dart';
import '../widgets/app_navigation_shell.dart';
import '../widgets/primary_page_view.dart';
import 'package:flutter/foundation.dart';
import '../models/app_notice.dart';
import 'inbox_screen.dart';

import '../models/post.dart';
import '../utils/date_time_format.dart';
import '../utils/app_messenger.dart';
import '../widgets/participant_list.dart';
import '../widgets/post_card.dart';
import 'archive_screen.dart';
import 'create_post_screen.dart';
import 'groups_screen.dart';
import 'my_posts_screen.dart';
import 'notification_screen.dart';
import 'post_detail_screen.dart';
import 'settings_screen.dart';

enum PostFilter { joining }

enum PostSort { newest, eventDate, deadline }

class MainScreen extends StatefulWidget {
  final List<Post> posts;
  final String currentUserId;
  final ValueListenable<AsyncSnapshot<List<AppNotice>>>? notices;
  final Future<void> Function(AppNotice)? onReadNotice;
  final Future<void> Function(List<AppNotice>)? onReadAllNotices;
  final Future<void> Function()? onEnableNotifications;
  final String? loadError;
  final VoidCallback? onRetry;
  final String? currentUserName;
  final String? currentUserEmail;
  final Future<void> Function()? onSignOut;
  final FutureOr<void> Function(Post) onAddPost;
  final FutureOr<void> Function(Post) onUpdatePost;
  final FutureOr<void> Function(String) onDeletePost;
  final FutureOr<void> Function(String) onClosePost;
  final FutureOr<void> Function(String) onToggleParticipate;

  const MainScreen({
    super.key,
    required this.posts,
    required this.currentUserId,
    this.notices,
    this.onReadNotice,
    this.onReadAllNotices,
    this.onEnableNotifications,
    this.loadError,
    this.onRetry,
    this.currentUserName,
    this.currentUserEmail,
    this.onSignOut,
    required this.onAddPost,
    required this.onUpdatePost,
    required this.onDeletePost,
    required this.onClosePost,
    required this.onToggleParticipate,
  });

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  final _navigation = AppNavigationController();
  final _pages = PageController();
  int _primaryPage = 0;
  Key _createFormKey = UniqueKey();

  PostFilter? _filter;
  PostSort _sort = PostSort.newest;
  String? _group;
  DateTime? _eventDate;

  @override
  void dispose() {
    _navigation.dispose();
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppNavigationShell(
    controller: _navigation,
    home: PopScope(
      canPop: _primaryPage == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _primaryPage != 0) unawaited(_openPrimaryPage(0));
      },
      child: PrimaryPageView(
        controller: _pages,
        onPageChanged: (index) {
          FocusManager.instance.primaryFocus?.unfocus();
          setState(() => _primaryPage = index);
        },
        children: [
          Builder(builder: _buildHome),
          CreatePostScreen(
            key: _createFormKey,
            currentUserId: widget.currentUserId,
            onSave: widget.onAddPost,
            onSaved: () {
              setState(() => _createFormKey = UniqueKey());
              unawaited(_openPrimaryPage(0));
              _showSnackBar('募集を作成しました');
            },
          ),
          if (widget.onSignOut != null)
            const GroupsScreen()
          else
            Scaffold(
              appBar: AppBar(
                automaticallyImplyLeading: false,
                title: const Text('グループ管理'),
              ),
              body: const Center(child: Text('グループ管理にはログインが必要です')),
            ),
        ],
      ),
    ),
    bottomBar: BottomAppBar(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          IconButton(
            tooltip: 'メイン画面',
            onPressed: () => _openPrimaryPage(0),
            icon: const Icon(Icons.home_outlined),
          ),
          IconButton.filled(
            tooltip: '募集を作成',
            onPressed: _openCreatePost,
            icon: const Icon(Icons.add_rounded),
          ),
          IconButton(
            tooltip: 'グループ管理',
            onPressed: widget.onSignOut == null ? null : _openGroupManagement,
            icon: const Icon(Icons.groups_outlined),
          ),
        ],
      ),
    ),
  );

  Widget _buildHome(BuildContext context) {
    final now = DateTime.now();
    final filtered =
        widget.posts.where((p) {
          final matchesGroup = _group == null || p.group == _group;
          final matchesDate =
              _eventDate == null || _isSameDay(p.time, _eventDate!);
          final matchesStatus = switch (_filter) {
            null => !p.isClosedAt(now),
            PostFilter.joining =>
              !p.isClosedAt(now) && p.isParticipating(widget.currentUserId),
          };
          return matchesGroup && matchesDate && matchesStatus;
        }).toList()..sort(
          (a, b) => switch (_sort) {
            PostSort.newest => b.createdAt.compareTo(a.createdAt),
            PostSort.eventDate => a.time.compareTo(b.time),
            PostSort.deadline => a.deadline.compareTo(b.deadline),
          },
        );

    final groups = widget.posts.map((post) => post.group).toSet().toList()
      ..sort();
    final hasDetailedFilter =
        _filter == PostFilter.joining || _group != null || _eventDate != null;
    final notificationCount = notificationCountFor(
      widget.posts,
      widget.currentUserId,
    );

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: '設定',
          onPressed: _openSettings,
          icon: const Icon(Icons.settings_outlined),
        ),
        title: const Text('Himite'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: '自分の予定',
            onPressed: _openMyPosts,
            icon: const Icon(Icons.event_available_outlined),
          ),
          IconButton(
            tooltip: '通知',
            onPressed: _openNotifications,
            icon: widget.notices == null
                ? Badge.count(
                    count: notificationCount,
                    isLabelVisible: notificationCount > 0,
                    child: const Icon(Icons.notifications_none_rounded),
                  )
                : ValueListenableBuilder<AsyncSnapshot<List<AppNotice>>>(
                    valueListenable: widget.notices!,
                    builder: (context, snapshot, _) {
                      final count = (snapshot.data ?? [])
                          .where((n) => !n.read)
                          .length;
                      return Badge.count(
                        count: count,
                        isLabelVisible: count > 0,
                        child: const Icon(Icons.notifications_none_rounded),
                      );
                    },
                  ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (widget.loadError != null)
            MaterialBanner(
              key: const ValueKey('posts-load-error'),
              content: Text(widget.loadError!),
              leading: const Icon(Icons.cloud_off_outlined),
              actions: [
                TextButton(onPressed: widget.onRetry, child: const Text('再試行')),
              ],
            ),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 4),
            child: Row(
              children: [
                Text(
                  '${filtered.length}件',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const Spacer(),
                IconButton(
                  tooltip: '絞り込み',
                  style: IconButton.styleFrom(backgroundColor: Colors.white),
                  onPressed: () => _showFilterSheet(groups),
                  icon: Icon(
                    Icons.tune_rounded,
                    color: hasDetailedFilter
                        ? Theme.of(context).colorScheme.primary
                        : const Color(0xFF66736D),
                  ),
                ),
                const SizedBox(width: 4),
                PopupMenuButton<PostSort>(
                  initialValue: _sort,
                  tooltip: '並び替え',
                  onSelected: (value) => setState(() => _sort = value),
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: PostSort.newest, child: Text('新着順')),
                    PopupMenuItem(
                      value: PostSort.eventDate,
                      child: Text('開催日が近い順'),
                    ),
                    PopupMenuItem(
                      value: PostSort.deadline,
                      child: Text('締切が近い順'),
                    ),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Row(
                      children: [
                        const Icon(Icons.swap_vert_rounded, size: 18),
                        const SizedBox(width: 4),
                        Text(_sortLabel(_sort)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? _EmptyResults(
                    hasFilters: _filter != null || hasDetailedFilter,
                    onClear: _clearFilters,
                  )
                : LinedListView(
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final post = filtered[index];
                      return PostCard(
                        post: post,
                        currentUserId: widget.currentUserId,
                        now: now,
                        onShowParticipants: _showParticipants,
                        onToggleParticipate: (id) async {
                          try {
                            await _toggleParticipation(id);
                          } catch (_) {
                            _showOperationError('参加状況を変更できませんでした');
                          }
                        },
                        onOpen: () => _navigation.key.currentState!.push<void>(
                          MaterialPageRoute(
                            builder: (_) => PostDetailScreen(
                              post: post,
                              currentUserId: widget.currentUserId,
                              onToggleParticipate: _toggleParticipation,
                              onUpdatePost: _updatePost,
                              onDeletePost: _deletePost,
                              onClosePost: _closePost,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _openPrimaryPage(int index) async {
    FocusManager.instance.primaryFocus?.unfocus();
    _navigation.key.currentState!.popUntil((route) => route.isFirst);
    await _pages.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOutCubic,
    );
  }

  Future<void> _openCreatePost() => _openPrimaryPage(1);

  Future<void> _openSettings() {
    return _navigation.open<void>(
      '/settings',
      (_) => SettingsScreen(
        currentUserName: widget.currentUserName,
        currentUserEmail: widget.currentUserEmail,
        onSignOut: widget.onSignOut,
        onEnableNotifications: widget.onEnableNotifications,
        onOpenArchive: _openArchive,
      ),
    );
  }

  Future<void> _openGroupManagement() => _openPrimaryPage(2);

  Future<void> _openArchive() {
    return _navigation.key.currentState!.push<void>(
      MaterialPageRoute(
        settings: const RouteSettings(name: '/archive'),
        builder: (_) => ArchiveScreen(
          posts: widget.posts,
          currentUserId: widget.currentUserId,
          onUpdatePost: _updatePost,
          onDeletePost: _deletePost,
          onClosePost: _closePost,
          onToggleParticipate: _toggleParticipation,
        ),
      ),
    );
  }

  Future<void> _openMyPosts() {
    return _navigation.open<void>(
      '/my-posts',
      (_) => MyPostsScreen(
        posts: widget.posts,
        currentUserId: widget.currentUserId,
        onUpdatePost: _updatePost,
        onDeletePost: _deletePost,
        onClosePost: _closePost,
        onToggleParticipate: _toggleParticipation,
      ),
    );
  }

  Future<void> _openNotifications() {
    if (widget.notices != null) {
      return _navigation.key.currentState!.push<void>(
        MaterialPageRoute(
          builder: (_) => InboxScreen(
            notices: widget.notices!,
            onRead: widget.onReadNotice!,
            onReadAll: widget.onReadAllNotices!,
            onOpen: _openNotice,
          ),
        ),
      );
    }
    return _navigation.key.currentState!.push<void>(
      MaterialPageRoute(
        builder: (_) => NotificationScreen(
          posts: widget.posts,
          currentUserId: widget.currentUserId,
          onUpdatePost: _updatePost,
          onDeletePost: _deletePost,
          onClosePost: _closePost,
          onToggleParticipate: _toggleParticipation,
        ),
      ),
    );
  }

  Future<void> _openNotice(AppNotice notice) async {
    final post = _postById(notice.postId ?? '');
    if (post == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('募集は削除されたか、現在閲覧できません')));
      return;
    }
    await _navigation.key.currentState!.push<void>(
      MaterialPageRoute(
        builder: (_) => PostDetailScreen(
          post: post,
          currentUserId: widget.currentUserId,
          onToggleParticipate: _toggleParticipation,
          onUpdatePost: _updatePost,
          onDeletePost: _deletePost,
          onClosePost: _closePost,
        ),
      ),
    );
  }

  void _showOperationError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _toggleParticipation(String id) async {
    final post = _postById(id);
    if (post == null) return;
    final wasParticipating = post.isParticipating(widget.currentUserId);
    await widget.onToggleParticipate(id);
    _showSnackBar(wasParticipating ? '参加を取り消しました' : '募集に参加しました');
  }

  Future<void> _updatePost(Post post) async {
    await widget.onUpdatePost(post);
    _showSnackBar('変更を保存しました');
  }

  Future<void> _deletePost(String id) async {
    await widget.onDeletePost(id);
    _showSnackBar('募集を削除しました');
  }

  Future<void> _closePost(String id) async {
    await widget.onClosePost(id);
    _showSnackBar('募集を終了しました');
  }

  Post? _postById(String id) {
    for (final post in widget.posts) {
      if (post.id == id) return post;
    }
    return null;
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    showSuccessMessage(context, message);
  }

  Future<void> _showFilterSheet(List<String> groups) async {
    var selectedGroup = _group;
    var selectedDate = _eventDate;
    var joiningOnly = _filter == PostFilter.joining;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD5DBD8),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  '絞り込み',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 20),
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  title: const Text('参加予定のみ'),
                  secondary: const Icon(Icons.check_circle_outline_rounded),
                  value: joiningOnly,
                  onChanged: (value) =>
                      setSheetState(() => joiningOnly = value),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String?>(
                  initialValue: selectedGroup,
                  decoration: const InputDecoration(
                    labelText: 'グループ',
                    prefixIcon: Icon(Icons.group_outlined),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('すべてのグループ'),
                    ),
                    ...groups.map(
                      (group) => DropdownMenuItem<String?>(
                        value: group,
                        child: Text(group),
                      ),
                    ),
                  ],
                  onChanged: (value) =>
                      setSheetState(() => selectedGroup = value),
                ),
                const SizedBox(height: 14),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: Color(0xFFE1E7E4)),
                  ),
                  leading: const Icon(Icons.calendar_today_outlined),
                  title: const Text('開催日'),
                  subtitle: Text(
                    selectedDate == null
                        ? 'すべての日付'
                        : formatDateTime(selectedDate!).split(' ').first,
                  ),
                  trailing: selectedDate == null
                      ? const Icon(Icons.chevron_right_rounded)
                      : IconButton(
                          tooltip: '開催日をクリア',
                          onPressed: () =>
                              setSheetState(() => selectedDate = null),
                          icon: const Icon(Icons.close_rounded),
                        ),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: selectedDate ?? DateTime.now(),
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now().add(const Duration(days: 3650)),
                    );
                    if (picked != null) {
                      setSheetState(() => selectedDate = picked);
                    }
                  },
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => setSheetState(() {
                          joiningOnly = false;
                          selectedGroup = null;
                          selectedDate = null;
                        }),
                        child: const Text('リセット'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        onPressed: () {
                          setState(() {
                            _filter = joiningOnly ? PostFilter.joining : null;
                            _group = selectedGroup;
                            _eventDate = selectedDate;
                          });
                          Navigator.of(sheetContext).pop();
                        },
                        child: const Text('適用する'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _clearFilters() {
    setState(() {
      _filter = null;
      _group = null;
      _eventDate = null;
    });
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _sortLabel(PostSort sort) => switch (sort) {
    PostSort.newest => '新着順',
    PostSort.eventDate => '開催日が近い順',
    PostSort.deadline => '締切が近い順',
  };

  Future<void> _showParticipants(Post post) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text('参加者（${post.participantCount}人）'),
        content: ParticipantList(participants: post.participants),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('閉じる'),
          ),
        ],
      ),
    );
  }
}

class _EmptyResults extends StatelessWidget {
  final bool hasFilters;
  final VoidCallback onClear;

  const _EmptyResults({required this.hasFilters, required this.onClear});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              hasFilters ? Icons.search_off_rounded : Icons.event_note_rounded,
              size: 48,
              color: const Color(0xFF8B9691),
            ),
            const SizedBox(height: 12),
            Text(hasFilters ? '条件に合う募集がありません' : '募集はまだありません'),
            if (hasFilters) ...[
              const SizedBox(height: 8),
              TextButton(onPressed: onClear, child: const Text('条件をクリア')),
            ],
          ],
        ),
      ),
    );
  }
}
