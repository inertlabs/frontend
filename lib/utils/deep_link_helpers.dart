import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:heliumapp/config/app_route.dart';
import 'package:heliumapp/config/app_router.dart';
import 'package:heliumapp/config/build_config.dart';

extension ActiveLocation on GoRouter {
  Uri get activeLocation {
    final configuration = routerDelegate.currentConfiguration;
    if (configuration.isEmpty) return configuration.uri;
    final tail = _leafMatch(configuration.matches.last);
    return tail is ImperativeRouteMatch ? tail.matches.uri : configuration.uri;
  }

  RouteMatchBase _leafMatch(RouteMatchBase match) {
    if (match is ShellRouteMatch && match.matches.isNotEmpty) {
      return _leafMatch(match.matches.last);
    }
    return match;
  }
}

/// The [DeepLinkParam.scroll] of [uri]; only screenshot builds read it.
String? linkedScroll(Uri uri) => BuildConfig.isScreenshotBuild ? uri.queryParameters[DeepLinkParam.scroll] : null;

/// Jumps [controller] to [scroll] (see [linkedScroll]) after the next frame lays out its content.
void jumpToLinkedScroll(ScrollController controller, String scroll) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final position = controller.position;
    final offset = scroll == 'end' ? position.maxScrollExtent : double.parse(scroll);
    controller.jumpTo(offset.clamp(0, position.maxScrollExtent));
  });
}

/// Navigates to [uri] and clears all Navigator-pushed routes from the stack.
///
/// [extra] is forwarded to GoRouter so transient context (e.g. dialog payload
/// like [NoteDialogExtra]) can ride along without polluting the URL.
void navigateAndClearStack(BuildContext context, String uri, {Object? extra}) {
  final navigator = Navigator.of(context);
  // addPostFrameCallback doesn't schedule a frame; on a static screen with
  // nothing to pop, deferring would strand the callback until the next event.
  if (!navigator.canPop()) {
    router.go(uri, extra: extra);
    return;
  }
  // Let popped routes' cleanup callbacks settle before GoRouter redirects.
  navigator.popUntil((route) => route.isFirst);
  WidgetsBinding.instance.addPostFrameCallback((_) {
    router.go(uri, extra: extra);
  });
}

/// Closes the dialogs, sheets and menus opened over the current page (routes with no page), top first, as back would:
/// one with unsaved changes asks first, and one that can't close yet stays, with those beneath it; a link that replaces
/// the page beneath still removes them.
Future<void> closeDialogsOverPage() async {
  final navigator = rootNavigatorKey.currentState;
  if (navigator == null) return;
  while (true) {
    final top = _topRoute(navigator);
    if (top == null || top.settings is Page) return;
    await navigator.maybePop();
    if (top.isActive) return;
  }
}

Route<dynamic>? _topRoute(NavigatorState navigator) {
  Route<dynamic>? top;
  navigator.popUntil((route) {
    top = route;
    return true;
  });
  return top;
}
