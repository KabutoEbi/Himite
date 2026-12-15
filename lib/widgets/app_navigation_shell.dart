import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart' show CupertinoPage;

class AppNavigationController extends NavigatorObserver {
  final key = GlobalKey<NavigatorState>();
  final showNavigation = ValueNotifier(true);
  final _routes = <Route<dynamic>>[];
  bool _disposed = false;

  Future<T?> open<T>(String name, WidgetBuilder builder) async {
    final existing = _routes
        .where((route) => route.settings.name == name)
        .firstOrNull;
    if (existing != null) {
      key.currentState!.popUntil((route) => route == existing);
      return null;
    }
    final settings = RouteSettings(name: name);
    final route = MaterialPageRoute<T>(settings: settings, builder: builder);
    return key.currentState!.push<T>(route);
  }

  void _sync() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_disposed) return;
      final section = _routes
          .whereType<PageRoute<dynamic>>()
          .map((route) => route.settings.name)
          .whereType<String>()
          .lastOrNull;
      showNavigation.value = section != '/settings';
    });
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.add(route);
    _sync();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    _sync();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    _sync();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final index = oldRoute == null ? -1 : _routes.indexOf(oldRoute);
    if (index >= 0) {
      if (newRoute == null) {
        _routes.removeAt(index);
      } else {
        _routes[index] = newRoute;
      }
    }
    _sync();
  }

  void dispose() {
    _disposed = true;
    showNavigation.dispose();
  }
}

class AppNavigationShell extends StatelessWidget {
  final AppNavigationController controller;
  final Widget home;
  final Widget bottomBar;

  const AppNavigationShell({
    super.key,
    required this.controller,
    required this.home,
    required this.bottomBar,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    body: NavigatorPopHandler<Object?>(
      onPopWithResult: (result) =>
          controller.key.currentState!.maybePop(result),
      child: Navigator(
        key: controller.key,
        observers: [controller],
        pages: [CupertinoPage<void>(child: home)],
        onDidRemovePage: (_) {},
      ),
    ),
    bottomNavigationBar: ValueListenableBuilder<bool>(
      valueListenable: controller.showNavigation,
      builder: (context, visible, _) =>
          visible ? bottomBar : const SizedBox.shrink(),
    ),
  );
}
