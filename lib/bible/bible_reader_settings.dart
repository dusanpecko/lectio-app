import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../shared/app_colors.dart';

// Sépia je od 11.3.1 aj téma celej appky (Nastavenia → Téma). Čítačka ju
// preberá cez „Podľa appky“ alebo si ju človek zvolí len pre Bibliu.
enum BibleReaderTheme { system, light, sepia, night }

/// Farby čítačky podľa zvoleného režimu.
class BiblePalette {
  final Color background;
  final Color text;
  final Color muted;
  final Color accent; // čísla veršov, nadpisy
  final Color highlight; // úryvok z lectio
  final Color selection; // vybrané verše
  final bool isDark;

  const BiblePalette({
    required this.background,
    required this.text,
    required this.muted,
    required this.accent,
    required this.highlight,
    required this.selection,
    required this.isDark,
  });

  static const light = BiblePalette(
    background: Color(0xFFFFFFFF),
    text: Color(0xFF1E1B2E),
    muted: Color(0xFF6B6880),
    accent: Color(0xFF4A5085),
    highlight: Color(0x33D4A853),
    selection: Color(0x264A5085),
    isDark: false,
  );

  static const sepia = BiblePalette(
    background: Color(0xFFF4ECD8),
    text: Color(0xFF433422),
    muted: Color(0xFF7A6A55),
    accent: Color(0xFF8A5A2B),
    highlight: Color(0x40D4A853),
    selection: Color(0x268A5A2B),
    isDark: false,
  );

  /// Nočný režim v brandových farbách (navy · cream · gold).
  static const night = BiblePalette(
    background: Color(0xFF0A0E1A),
    text: Color(0xFFE8DCC8),
    muted: Color(0xFF9A927F),
    accent: Color(0xFFD4A853),
    highlight: Color(0x33D4A853),
    selection: Color(0x336B73A8),
    isDark: true,
  );
}

/// Nastavenia čítačky (veľkosť písma, režim) — lokálne v zariadení.
class BibleReaderSettings extends ChangeNotifier {
  BibleReaderSettings._();
  static final BibleReaderSettings instance = BibleReaderSettings._();

  static const _kFont = 'bible.fontSize';
  static const _kTheme = 'bible.theme';
  static const _kSerif = 'bible.serif';
  static const minFont = 16.0;
  static const maxFont = 34.0;

  double _fontSize = 21;
  double get fontSize => _fontSize;
  BibleReaderTheme _theme = BibleReaderTheme.system;
  BibleReaderTheme get theme => _theme;

  /// false = písmo appky (ako lectio), true = knižné pätkové (Cormorant).
  bool _serif = false;
  bool get serif => _serif;
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final prefs = await SharedPreferences.getInstance();
    _fontSize = (prefs.getDouble(_kFont) ?? _fontSize).clamp(minFont, maxFont);
    final t = prefs.getString(_kTheme);
    _theme = BibleReaderTheme.values.firstWhere(
      (e) => e.name == t,
      orElse: () => BibleReaderTheme.system,
    );
    _serif = prefs.getBool(_kSerif) ?? false;
    notifyListeners();
  }

  Future<void> setFontSize(double v) async {
    _fontSize = v.clamp(minFont, maxFont);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_kFont, _fontSize);
  }

  Future<void> setSerif(bool v) async {
    _serif = v;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kSerif, v);
  }

  Future<void> setTheme(BibleReaderTheme t) async {
    _theme = t;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kTheme, t.name);
  }

  BiblePalette palette(BuildContext context) {
    switch (_theme) {
      case BibleReaderTheme.light:
        return BiblePalette.light;
      case BibleReaderTheme.sepia:
        return BiblePalette.sepia;
      case BibleReaderTheme.night:
        return BiblePalette.night;
      case BibleReaderTheme.system:
        if (AppColors.isDark(context)) return BiblePalette.night;
        return AppColors.isSepia(context)
            ? BiblePalette.sepia
            : BiblePalette.light;
    }
  }
}
