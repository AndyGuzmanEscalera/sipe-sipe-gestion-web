import 'package:flutter/material.dart';

/// Marca oficial del GAM Sipe Sipe (assets provistos por la Alcaldía vía RRHH).
class OfficialLogo extends StatelessWidget {
  const OfficialLogo({
    this.compact = false,
    this.white = false,
    this.width,
    super.key,
  });

  final bool compact;
  final bool white;
  final double? width;

  static const institution =
      'Gobierno Autónomo Municipal de Sipe Sipe';

  static const _horizontalRatio = 441 / 2033;
  static const _crestRatio = 415 / 512;

  @override
  Widget build(BuildContext context) {
    final variant = compact ? 'crest' : 'horizontal';
    final ratio = compact ? _crestRatio : _horizontalRatio;
    final box = width ?? (compact ? 52 : 280);
    return Image.asset(
      'assets/branding/sipe_sipe_$variant${white ? '_white' : ''}.png',
      width: box,
      height: box * ratio,
      fit: BoxFit.contain,
      alignment: Alignment.centerLeft,
      semanticLabel: 'Escudo oficial del $institution',
    );
  }
}