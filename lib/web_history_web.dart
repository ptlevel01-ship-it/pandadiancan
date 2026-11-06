import 'dart:html' as html;

import 'package:flutter/widgets.dart';

String _urlFor(String? routeName) {
  final current = Uri.base;
  if (routeName == null || routeName.isEmpty || routeName == '/') {
    return current
        .replace(
          queryParameters: {
            for (final entry in current.queryParameters.entries)
              if (entry.key != 'route') entry.key: entry.value,
          },
        )
        .toString();
  }
  return current
      .replace(
        queryParameters: {...current.queryParameters, 'route': routeName},
      )
      .toString();
}

final List<String?> _routeStack = [];
void Function(String route)? _routeHandler;
int _historySerial = 0;

Map<String, int> _historyState() => {'count': ++_historySerial};

void setRouteHandler(void Function(String route)? handler) {
  _routeHandler = handler;
}

class _WebHistoryObserver extends NavigatorObserver {
  _WebHistoryObserver() {
    html.window.onPopState.listen((_) {
      final nav = navigator;
      if (nav == null) return;
      final target = Uri.base.queryParameters['route'];
      final current = _routeStack.isEmpty ? null : _routeStack.last;
      final previous = _routeStack.length > 1
          ? _routeStack[_routeStack.length - 2]
          : null;
      if (target == previous && nav.canPop()) {
        nav.pop();
      } else if (target != current && target?.isNotEmpty == true) {
        _routeHandler?.call(target!);
      }
    });
  }

  void _write(Route<dynamic>? route, {bool replace = false}) {
    if (route is! PageRoute<dynamic>) return;
    final url = _urlFor(route.settings.name);
    if (replace) {
      html.window.history.replaceState(_historyState(), '', url);
    } else if (_routeStack.length <= 1) {
      // Flutter owns the initial browser entry and requires its state to
      // contain a serial count. Replace the URL without clobbering that state.
      html.window.history.replaceState(
        html.window.history.state ?? _historyState(),
        '',
        url,
      );
    } else {
      html.window.history.pushState(_historyState(), '', url);
    }
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routeStack.add(route.settings.name);
    _write(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (_routeStack.isNotEmpty) _routeStack.removeLast();
    if (newRoute != null) _routeStack.add(newRoute.settings.name);
    _write(newRoute, replace: true);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_routeStack.isNotEmpty) _routeStack.removeLast();
    if (previousRoute is PageRoute<dynamic>) {
      final expected = _urlFor(previousRoute.settings.name);
      if (html.window.location.href != expected) {
        html.window.history.replaceState(_historyState(), '', expected);
      }
    }
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    final index = _routeStack.lastIndexOf(route.settings.name);
    if (index >= 0) _routeStack.removeAt(index);
    if (previousRoute is PageRoute<dynamic>) {
      html.window.history.replaceState(
        _historyState(),
        '',
        _urlFor(previousRoute.settings.name),
      );
    }
  }
}

final NavigatorObserver observer = _WebHistoryObserver();

void showRoot() {
  html.window.history.replaceState(_historyState(), '', _urlFor('/'));
}
