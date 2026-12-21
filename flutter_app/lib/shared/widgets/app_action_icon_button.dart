import 'package:flutter/material.dart';
import 'package:sipe_sipe_gestion/core/theme/ui_colors.dart';

/// Botón de acción con contraste fijo para listados CMS (evita iconos “vacíos” en web).
class AppActionIconButton extends StatelessWidget {
  const AppActionIconButton({
    required this.icon,
    required this.tooltip,
    this.onPressed,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Tooltip(
      message: tooltip,
      child: IconButton(
        onPressed: onPressed,
        visualDensity: VisualDensity.compact,
        style: IconButton.styleFrom(
          foregroundColor: enabled ? UiColors.primary : UiColors.textMuted,
          disabledForegroundColor: UiColors.textMuted.withOpacity(0.45),
        ),
        icon: Icon(icon, size: 22),
      ),
    );
  }
}

/// Icono y tooltip según estado de publicación.
class PublishToggleIconButton extends StatelessWidget {
  const PublishToggleIconButton({
    required this.published,
    required this.onPressed,
    super.key,
  });

  final bool published;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => AppActionIconButton(
        icon: published ? Icons.public_off : Icons.public,
        tooltip: published ? 'Despublicar' : 'Publicar',
        onPressed: onPressed,
      );
}