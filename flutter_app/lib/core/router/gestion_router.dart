import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:gestion_api/gestion_api.dart';

import 'package:sipe_sipe_gestion/core/session/session_cubit.dart';
import 'package:sipe_sipe_gestion/core/shell/app_shell.dart';
import 'package:sipe_sipe_gestion/core/shell/login_page.dart';
import 'package:sipe_sipe_gestion/core/shell/shell_routes.dart';

typedef GestionPageFactory = Widget Function(GestionApi api);

class _SessionRefresh extends ChangeNotifier {
  _SessionRefresh(SessionCubit cubit) {
    _sub = cubit.stream.listen((_) => notifyListeners());
  }
  late final StreamSubscription<Map<String, dynamic>?> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

GoRouter createGestionRouter({
  required GestionApi api,
  required SessionCubit sessionCubit,
  required Map<String, GestionPageFactory> pages,
}) {
  final refresh = _SessionRefresh(sessionCubit);

  return GoRouter(
    initialLocation: ShellRouteSpec.destinations.first.path,
    refreshListenable: refresh,
    redirect: (context, state) {
      final loggedIn = context.read<SessionCubit>().state != null;
      final path = ShellRouteSpec.normalizePath(state.uri.path);
      final onLogin = path == ShellRouteSpec.login;

      if (!loggedIn && !onLogin) {
        final next = Uri.encodeComponent(state.uri.toString());
        return '${ShellRouteSpec.login}?next=$next';
      }
      if (loggedIn && onLogin) {
        final next = state.uri.queryParameters['next'];
        if (next != null && next.isNotEmpty) {
          final decoded = Uri.decodeComponent(next);
          final nextPath = ShellRouteSpec.normalizePath(Uri.parse(decoded).path);
          if (pages.containsKey(nextPath)) return nextPath;
        }
        return ShellRouteSpec.destinations.first.path;
      }
      if (loggedIn && !pages.containsKey(path) && path != ShellRouteSpec.login) {
        return ShellRouteSpec.destinations.first.path;
      }
      return null;
    },
    routes: [
      GoRoute(
        path: ShellRouteSpec.login,
        pageBuilder: (_, __) => const NoTransitionPage(child: LoginPage()),
      ),
      for (final spec in ShellRouteSpec.destinations)
        GoRoute(
          path: '${spec.path}/',
          redirect: (_, __) => spec.path,
        ),
      for (final spec in ShellRouteSpec.destinations)
        GoRoute(
          path: spec.path,
          pageBuilder: (_, __) => NoTransitionPage(
            key: ValueKey(spec.path),
            child: AppShell(
              location: spec.path,
              child: pages[spec.path]!(api),
            ),
          ),
        ),
    ],
  );
}