import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/app_logger.dart';
import 'potulky_models.dart';

/// Ukážkový deň Potuliek (Abrahám) — načítanie z API s offline cache
/// a lokálny stav „dokončené“ (bez tabuliek a synchronizácie).
class PotulkyService {
  PotulkyService._();
  static final PotulkyService instance = PotulkyService._();

  static const _kCache = 'potulky.demo.json';
  static const _kDone = 'potulky.demo.completed';
  static const _kIntroSeen = 'potulky.intro_seen';

  String get _baseUrl =>
      dotenv.env['NEXT_PUBLIC_BACKEND_URL'] ?? 'https://www.lectio.one';

  /// Posledná známa verzia z cache (okamžité zobrazenie / offline).
  Future<PotulkyDay?> cachedDemo() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kCache);
      if (raw == null) return null;
      return _parse(raw);
    } catch (e) {
      appLogger.w('Potulky cache: $e');
      return null;
    }
  }

  /// Čerstvá verzia z API (videá sa dopĺňajú v admine bez novej verzie appky).
  /// Pri chybe vráti cache, inak null.
  Future<PotulkyDay?> loadDemo({String lang = 'sk'}) async {
    try {
      final res = await http
          .get(Uri.parse('$_baseUrl/api/public/potulky/demo?lang=$lang'))
          .timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) {
        final body = utf8.decode(res.bodyBytes);
        final day = _parse(body);
        if (day != null) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_kCache, body);
          return day;
        }
      }
      appLogger.w('Potulky demo: HTTP ${res.statusCode}');
    } catch (e) {
      appLogger.w('Potulky demo: $e');
    }
    return cachedDemo();
  }

  PotulkyDay? _parse(String raw) {
    final j = jsonDecode(raw);
    if (j is! Map || j['day'] is! Map) return null;
    return PotulkyDay.fromJson(Map<String, dynamic>.from(j['day'] as Map));
  }

  Future<bool> isCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kDone) ?? false;
  }

  Future<void> markCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kDone, true);
  }

  /// Úvodné video série už bolo pozreté (pri prvom otvorení sa spustí samo).
  Future<bool> isIntroSeen() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kIntroSeen) ?? false;
  }

  Future<void> markIntroSeen() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kIntroSeen, true);
  }
}
