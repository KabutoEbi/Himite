import 'package:flutter/material.dart';

class LinedListView extends StatelessWidget {
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  const LinedListView({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
  });

  @override
  Widget build(BuildContext context) => ListView.separated(
    padding: EdgeInsets.zero,
    itemCount: itemCount,
    separatorBuilder: (_, _) => const Divider(height: 1),
    itemBuilder: (context, index) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (index == 0) const Divider(height: 1),
        itemBuilder(context, index),
        if (index == itemCount - 1) const Divider(height: 1),
      ],
    ),
  );
}
