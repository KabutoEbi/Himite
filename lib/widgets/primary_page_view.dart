import 'package:flutter/material.dart';

class PrimaryPageView extends StatelessWidget {
  final PageController controller;
  final ValueChanged<int> onPageChanged;
  final List<Widget> children;

  const PrimaryPageView({
    super.key,
    required this.controller,
    required this.onPageChanged,
    required this.children,
  });

  @override
  Widget build(BuildContext context) => PageView(
    controller: controller,
    onPageChanged: onPageChanged,
    children: [for (final child in children) _KeepPageAlive(child: child)],
  );
}

class _KeepPageAlive extends StatefulWidget {
  final Widget child;
  const _KeepPageAlive({required this.child});

  @override
  State<_KeepPageAlive> createState() => _KeepPageAliveState();
}

class _KeepPageAliveState extends State<_KeepPageAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
