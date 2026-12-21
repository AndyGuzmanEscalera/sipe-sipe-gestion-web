import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:sipe_sipe_gestion/core/session/session_cubit.dart';
import 'package:sipe_sipe_gestion/core/shell/shell_routes.dart';
import 'package:sipe_sipe_gestion/core/theme/app_decorations.dart';
import 'package:sipe_sipe_gestion/core/theme/ui_colors.dart';
import 'package:sipe_sipe_gestion/shared/widgets/official_logo.dart';

bool hasPermission(Map<String, dynamic> session, String permission) {
  final permissions = (session['permissions'] as List<dynamic>? ?? [])
      .map((value) => value.toString());
  return permissions.contains(permission);
}

class AppShell extends StatefulWidget {
  const AppShell({required this.location, required this.child, super.key});

  final String location;
  final Widget child;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionCubit>().state!;
    final spec = ShellRouteSpec.forPath(widget.location) ??
        ShellRouteSpec.destinations.first;
    final groups = <String, List<ShellRouteSpec>>{};
    for (final item in ShellRouteSpec.destinations) {
      groups.putIfAbsent(item.group, () => []).add(item);
    }

    return Scaffold(
      key: _scaffoldKey,
      drawer: Drawer(
        backgroundColor: UiColors.sidebar,
        child: SafeArea(
          child: ListView(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: OfficialLogo(white: true, width: 200),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  'Sipe Sipe Gestión',
                  style: TextStyle(
                    color: UiColors.textOnDark,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              for (final group in groups.entries) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
                  child: Text(
                    group.key.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                      color: UiColors.textOnDarkMuted,
                    ),
                  ),
                ),
                for (final item in group.value)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                    child: Material(
                      color: Colors.transparent,
                      child: ListTile(
                        title: Text(
                          item.title,
                          style: TextStyle(
                            color: item.path == spec.path
                                ? Colors.white
                                : UiColors.textOnDark,
                            fontWeight: item.path == spec.path
                                ? FontWeight.w600
                                : FontWeight.w500,
                          ),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: AppDecorations.borderRadiusSm,
                        ),
                        tileColor: item.path == spec.path
                            ? UiColors.sidebarActive
                            : null,
                        onTap: () {
                          context.go(item.path);
                          Navigator.pop(context);
                        },
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          AppHeader(
            title: spec.title,
            session: session,
            onMenu: () => _scaffoldKey.currentState?.openDrawer(),
          ),
          Expanded(child: widget.child),
        ],
      ),
    );
  }
}

class AppHeader extends StatelessWidget {
  const AppHeader({
    required this.title,
    required this.session,
    this.onMenu,
    super.key,
  });

  final String title;
  final Map<String, dynamic> session;
  final VoidCallback? onMenu;

  @override
  Widget build(BuildContext context) => Container(
        height: 76,
        padding: const EdgeInsets.symmetric(horizontal: 28),
        decoration: const BoxDecoration(
          color: UiColors.surface,
          border: Border(bottom: BorderSide(color: UiColors.border)),
        ),
        child: Row(
          children: [
            if (onMenu != null)
              IconButton(
                tooltip: 'Menú',
                onPressed: onMenu,
                icon: const Icon(Icons.menu),
              ),
            Expanded(
              child: Text(
                title,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              session['username'] as String? ?? '',
              style: const TextStyle(color: UiColors.textSecondary),
            ),
            const SizedBox(width: 14),
            IconButton(
              tooltip: 'Cerrar sesión',
              onPressed: () => context.read<SessionCubit>().logout(),
              icon: const Icon(Icons.logout),
            ),
          ],
        ),
      );
}
