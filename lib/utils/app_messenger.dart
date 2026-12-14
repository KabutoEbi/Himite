import 'package:flutter/material.dart';

final appScaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

void showSuccessMessage(BuildContext context, String message) {
  _showMessage(message, context: context, icon: Icons.check_circle_outline);
}

void showErrorMessage(String message) {
  _showMessage(
    message,
    icon: Icons.error_outline,
    backgroundColor: const Color(0xFFBA1A1A),
  );
}

void _showMessage(
  String message, {
  BuildContext? context,
  required IconData icon,
  Color? backgroundColor,
}) {
  final messenger =
      appScaffoldMessengerKey.currentState ??
      (context == null ? null : ScaffoldMessenger.maybeOf(context));
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: Colors.white),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: backgroundColor,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
}
