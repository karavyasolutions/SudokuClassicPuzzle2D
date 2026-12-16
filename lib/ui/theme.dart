import 'package:flutter/material.dart';

import '../engine/generator.dart';

/// Brand palette from the design document (section 6).
class Brand {
  static const sudokuBlue = Color(0xFF4C6FFF);
  static const digitBlue = Color(0xFF3050D8);
  static const ink = Color(0xFF22304D);
  static const selected = Color(0xFFB7C9FF);
  static const sameDigit = Color(0xFFCFDBFF);
  static const line = Color(0xFFE8EEFF);
  static const success = Color(0xFF2ECC9A);
  static const hint = Color(0xFFFF9F43);
  static const mistake = Color(0xFFFF5A5F);
  static const gold = Color(0xFFFFC83D);

  // Colours of the "Smart - Fun" visual style (menu buttons, header, tool bar).
  static const skyTop = Color(0xFF4F8CFF);
  static const skyBottom = Color(0xFF1F55D6);
  static const header = Color(0xFF2560E6);
  static const green = Color(0xFF3DBE5A);
  static const blueBtn = Color(0xFF2F7BFF);
  static const purple = Color(0xFF8A5CF0);
  static const orange = Color(0xFFFF9A2E);
  static const coral = Color(0xFFFF6B6B);
  static const navy = Color(0xFF1E2C6B);
  static const sunny = Color(0xFFFFD54A);

  static Color darker(Color c, [double f = 0.22]) {
    final h = HSLColor.fromColor(c);
    return h.withLightness((h.lightness - f).clamp(0.0, 1.0)).toColor();
  }

  static Color lighter(Color c, [double f = 0.15]) {
    final h = HSLColor.fromColor(c);
    return h.withLightness((h.lightness + f).clamp(0.0, 1.0)).toColor();
  }

  static Color level(Difficulty d) => switch (d) {
    Difficulty.beginner => success,
    Difficulty.easy => const Color(0xFF3FB8E8),
    Difficulty.medium => sudokuBlue,
    Difficulty.hard => hint,
    Difficulty.expert => mistake,
  };
}

/// App chrome colours (light / dark).
class Chrome {
  const Chrome({
    required this.bgTop,
    required this.bgBottom,
    required this.card,
    required this.cardLip,
    required this.ink,
    required this.sub,
    required this.dark,
  });

  final Color bgTop, bgBottom, card, cardLip, ink, sub;
  final bool dark;

  static const light = Chrome(
    bgTop: Color(0xFFF1F4FF),
    bgBottom: Color(0xFFDCE5FF),
    card: Colors.white,
    cardLip: Color(0xFFC7D3F5),
    ink: Brand.ink,
    sub: Color(0xFF55617F),
    dark: false,
  );

  static const night = Chrome(
    bgTop: Color(0xFF141C33),
    bgBottom: Color(0xFF0D1324),
    card: Color(0xFF232E4E),
    cardLip: Color(0xFF111832),
    ink: Color(0xFFF1F4FF),
    sub: Color(0xFFB4BEDC),
    dark: true,
  );
}

/// Board themes: Classic, Warm paper, Night, Mint (all WCAG AA for digits).
class BoardColors {
  const BoardColors({
    required this.name,
    required this.plate,
    required this.gap,
    required this.cell,
    required this.lip,
    required this.given,
    required this.player,
    required this.notes,
    required this.region,
    required this.same,
    required this.selected,
    required this.mistakeBg,
    required this.mistakeInk,
    required this.hintArea,
    required this.hintCell,
    required this.swatch,
  });

  final String name;
  final Color plate, gap, cell, lip, given, player, notes, region, same, selected;
  final Color mistakeBg, mistakeInk, hintArea, hintCell, swatch;

  static const classic = BoardColors(
    name: 'Classic',
    plate: Color(0xFF2A55C9),
    gap: Color(0xFFC9D5FF),
    cell: Colors.white,
    lip: Color(0xFFBFCBEF),
    given: Brand.ink,
    player: Brand.digitBlue,
    notes: Color(0xFF56658F),
    region: Brand.line,
    same: Brand.sameDigit,
    selected: Brand.selected,
    mistakeBg: Color(0xFFFFDDDF),
    mistakeInk: Color(0xFFC6282E),
    hintArea: Color(0xFFFFEBD6),
    hintCell: Color(0xFFFFCB94),
    swatch: Brand.sudokuBlue,
  );

  static const warm = BoardColors(
    name: 'Warm paper',
    plate: Color(0xFF4A3B2A),
    gap: Color(0xFFE6D6B5),
    cell: Color(0xFFFFF8EA),
    lip: Color(0xFFDCC8A2),
    given: Color(0xFF33281B),
    player: Color(0xFF2C46B8),
    notes: Color(0xFF6E5C45),
    region: Color(0xFFF7EBD2),
    same: Color(0xFFF0DCB2),
    selected: Color(0xFFE8C788),
    mistakeBg: Color(0xFFFFDCD6),
    mistakeInk: Color(0xFFB8261F),
    hintArea: Color(0xFFFFE6C4),
    hintCell: Color(0xFFFFC77E),
    swatch: Color(0xFFC98A2E),
  );

  static const night = BoardColors(
    name: 'Night',
    plate: Color(0xFF060A16),
    gap: Color(0xFF2B365A),
    cell: Color(0xFF1C2642),
    lip: Color(0xFF0F162B),
    given: Color(0xFFF0F3FF),
    player: Color(0xFF9DB6FF),
    notes: Color(0xFFA9B4D6),
    region: Color(0xFF263257),
    same: Color(0xFF34457C),
    selected: Color(0xFF41569E),
    mistakeBg: Color(0xFF52202E),
    mistakeInk: Color(0xFFFF9EA2),
    hintArea: Color(0xFF4A3622),
    hintCell: Color(0xFF7A5222),
    swatch: Color(0xFF7D95FF),
  );

  static const mint = BoardColors(
    name: 'Mint',
    plate: Color(0xFF1C4A40),
    gap: Color(0xFFBDE9DA),
    cell: Colors.white,
    lip: Color(0xFFADDCCB),
    given: Color(0xFF143A32),
    player: Color(0xFF1B5FA8),
    notes: Color(0xFF3F6B60),
    region: Color(0xFFE2F7EF),
    same: Color(0xFFC6EEDF),
    selected: Color(0xFF9EE0C9),
    mistakeBg: Color(0xFFFFDDDF),
    mistakeInk: Color(0xFFC6282E),
    hintArea: Color(0xFFFFEBD6),
    hintCell: Color(0xFFFFCB94),
    swatch: Brand.success,
  );

  static const all = [classic, warm, night, mint];
}

/// Nunito (SIL Open Font License) with tabular digits.
TextStyle nunito(double size, {int weight = 700, Color? color, double? height, double? spacing}) => TextStyle(
  fontFamily: 'Nunito',
  fontSize: size,
  fontWeight: FontWeight.values[((weight ~/ 100) - 1).clamp(0, 8)],
  fontVariations: [FontVariation('wght', weight.toDouble())],
  fontFeatures: const [FontFeature.tabularFigures()],
  color: color,
  height: height,
  letterSpacing: spacing,
);
