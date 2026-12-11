import 'package:flutter/material.dart';

import '../../../core/localization/app_locale.dart';

/// GT-UAT-013: corner colours for amateur bouts (same palette as the server).
class CornerColor {
  const CornerColor(this.key, this.color, this.en, this.es, {this.light = false});

  final String key;
  final Color color;
  final String en;
  final String es;

  /// White corner: dark text on it.
  final bool light;

  String get name => tr(en, es);
  String get cornerLabel => tr('$en Corner', 'Esquina ${es.toLowerCase()}');
  String get winsLabel =>
      tr('$en Corner wins', 'Gana la esquina ${es.toLowerCase()}');
  Color get onColor => light ? const Color(0xFF111111) : Colors.white;

  static const palette = <CornerColor>[
    CornerColor('RED', Color(0xFFC62828), 'Red', 'Roja'),
    CornerColor('BLUE', Color(0xFF1565C0), 'Blue', 'Azul'),
    CornerColor('GREEN', Color(0xFF2E7D32), 'Green', 'Verde'),
    CornerColor('GOLD', Color(0xFFB8860B), 'Gold', 'Dorada'),
    CornerColor('BLACK', Color(0xFF212121), 'Black', 'Negra'),
    CornerColor('WHITE', Color(0xFFF5F5F5), 'White', 'Blanca', light: true),
  ];

  static CornerColor of(String key) => palette.firstWhere(
    (c) => c.key == key.toUpperCase(),
    orElse: () => palette.first,
  );
}

/// The bout's corners as sent by the server (`cornerView`), null for
/// professional bouts.
class CornerView {
  const CornerView({required this.a, required this.b, this.winnerSide});

  final CornerColor a;
  final CornerColor b;

  /// 'A', 'B' or null (no winner: pending, draw, no contest).
  final String? winnerSide;

  CornerColor sideOf(String side) => side == 'B' ? b : a;

  static CornerView? maybe(Object? json) {
    if (json is! Map) return null;
    String keyOf(Object? side) =>
        side is Map ? '${side['color'] ?? ''}'.toUpperCase() : '';
    final a = keyOf(json['A']);
    final b = keyOf(json['B']);
    if (a.isEmpty || b.isEmpty) return null;
    final w = '${json['winnerSide'] ?? ''}'.toUpperCase();
    return CornerView(
      a: CornerColor.of(a),
      b: CornerColor.of(b),
      winnerSide: w == 'A' || w == 'B' ? w : null,
    );
  }
}

/// Small colour dot + corner name (never colour alone).
class CornerChip extends StatelessWidget {
  const CornerChip({super.key, required this.corner, this.dense = false});

  final CornerColor corner;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 7 : 9,
        vertical: dense ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: corner.color.withValues(alpha: corner.light ? 1 : .10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: corner.light
              ? const Color(0xFFBDBDBD)
              : corner.color.withValues(alpha: .45),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: dense ? 8 : 10,
            height: dense ? 8 : 10,
            decoration: BoxDecoration(
              color: corner.color,
              shape: BoxShape.circle,
              border: corner.light
                  ? Border.all(color: const Color(0xFF9E9E9E))
                  : null,
            ),
          ),
          SizedBox(width: dense ? 4 : 6),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                corner.cornerLabel,
                maxLines: 1,
                style: TextStyle(
                  fontSize: dense ? 10.5 : 11.5,
                  fontWeight: FontWeight.w800,
                  color: corner.light ? const Color(0xFF111111) : corner.color,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
