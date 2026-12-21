import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:sipe_sipe_gestion/core/session/session_cubit.dart';
import 'package:sipe_sipe_gestion/core/shell/shell_routes.dart';
import 'package:sipe_sipe_gestion/core/theme/app_decorations.dart';
import 'package:sipe_sipe_gestion/core/theme/ui_colors.dart';
import 'package:sipe_sipe_gestion/shared/widgets/official_logo.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final username = TextEditingController();
  final password = TextEditingController();
  bool loading = false;
  String? error;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final split = width >= 960;

    final form = Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: AppDecorations.borderRadiusLg,
        side: const BorderSide(color: UiColors.borderLight),
      ),
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Acceso institucional',
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text(
              'Panel de gestión del sitio web municipal',
              textAlign: TextAlign.center,
              style: TextStyle(color: UiColors.textSecondary),
            ),
            const SizedBox(height: 28),
            TextField(
              controller: username,
              decoration: const InputDecoration(labelText: 'Usuario'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: password,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Contraseña'),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            const SizedBox(height: 22),
            FilledButton(
              onPressed: loading ? null : _submit,
              child: loading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Ingresar'),
            ),
          ],
        ),
      ),
    );

    if (!split) {
      return Scaffold(
        backgroundColor: UiColors.background,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  children: [
                    const OfficialLogo(compact: true, width: 72),
                    const SizedBox(height: 20),
                    form,
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          Expanded(
            child: Container(
              decoration: AppDecorations.heroBackground,
              padding: const EdgeInsets.all(48),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const OfficialLogo(white: true, width: 300),
                    const SizedBox(height: 32),
                    const Text(
                      'Sipe Sipe Gestión',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      OfficialLogo.institution,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.9),
                        fontSize: 15,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: form,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    setState(() {
      loading = true;
      error = null;
    });
    final message =
        await context.read<SessionCubit>().login(username.text, password.text);
    if (!mounted) return;
    setState(() => loading = false);
    if (message != null) {
      setState(() => error = message);
      return;
    }
    final next = GoRouterState.of(context).uri.queryParameters['next'];
    if (next != null && next.isNotEmpty) {
      final decoded = Uri.decodeComponent(next);
      final path = ShellRouteSpec.normalizePath(Uri.parse(decoded).path);
      if (ShellRouteSpec.forPath(path) != null) {
        context.go(path);
        return;
      }
    }
    context.go(ShellRouteSpec.destinations.first.path);
  }
}