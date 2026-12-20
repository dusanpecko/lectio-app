import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../shared/app_clock.dart';
import '../utils/app_logger.dart';

/// Obrázky hore na úvodnej obrazovke a v lectiu (11.3.1) — sady podľa
/// liturgického obdobia, mení ich admin v /admin/creator-gallery (tag
/// `hero:<obdobie>`), endpoint `/api/public/hero-images`.
///
/// Bez blikania a offline: pri štarte sa vyberá LEN z obrázkov, ktoré už sú
/// stiahnuté na disku (rozhodne sa ešte pred prvým snímkom). Nový zoznam sa
/// stiahne na pozadí a prejaví sa pri ďalšom spustení. Prázdny zoznam alebo
/// nič stiahnuté = vstavané obrázky v appke.
class HeroImageService {
  HeroImageService._();
  static final HeroImageService instance = HeroImageService._();

  static const _kList = 'hero_images_v1';

  /// Vlastná cache — bežná by obrázky po 30 dňoch nepoužívania zmazala
  /// a vytlačili by ich iné (avatary, články).
  static final cache = CacheManager(
    Config(
      'heroImages',
      stalePeriod: const Duration(days: 365),
      maxNrOfCacheObjects: 40,
    ),
  );

  static const fallbackAssets = <String>[
    'assets/images/slide0.webp',
    'assets/images/slide1.webp',
    'assets/images/slide2.webp',
    'assets/images/slide3.webp',
    'assets/images/slide4.webp',
    'assets/images/slide5.webp',
  ];

  final _random = Random();
  List<File> _ready = const [];
  bool _refreshing = false;

  /// Pri štarte (rýchle — len prefs + disk): ktoré obrázky sú pripravené.
  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final urls = decodeList(prefs.getString(_kList));
      final files = <File>[];
      for (final url in urls) {
        final info = await cache.getFileFromCache(url);
        if (info != null && info.file.existsSync()) files.add(info.file);
      }
      _ready = files;
    } catch (e) {
      appLogger.w('Hero obrázky (init): $e');
    }
    unawaited(refresh());
  }

  /// Náhodný obrázok: zo servera (ak je stiahnutý), inak vstavaný.
  ImageProvider pick() {
    if (_ready.isNotEmpty) return FileImage(_ready[_random.nextInt(_ready.length)]);
    return AssetImage(fallbackAssets[_random.nextInt(fallbackAssets.length)]);
  }

  /// Načíta zoznam pre dnešné obdobie a stiahne chýbajúce obrázky.
  Future<void> refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      final base = dotenv.env['NEXT_PUBLIC_BACKEND_URL'] ?? 'https://www.lectio.one';
      // Snímky s pevným dňom (AppClock): obdobie podľa zvoleného dňa.
      final day = AppClock.isFaked ? '?date=${AppClock.todayIso()}' : '';
      final res = await http
          .get(Uri.parse('$base/api/public/hero-images$day'))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return;
      final urls = parseResponse(res.body);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kList, jsonEncode(urls));
      for (final url in urls) {
        if (await cache.getFileFromCache(url) != null) continue;
        try {
          await cache.downloadFile(url);
        } catch (e) {
          appLogger.w('Hero obrázok sa nestiahol ($url): $e');
        }
      }
    } catch (e) {
      appLogger.w('Hero obrázky (refresh): $e');
    } finally {
      _refreshing = false;
    }
  }

  /// URL z odpovede servera (testované bez siete).
  static List<String> parseResponse(String body) {
    final images = (jsonDecode(body) as Map)['images'];
    if (images is! List) return const [];
    return images
        .whereType<Map>()
        .map((m) => m['url'])
        .whereType<String>()
        .where((u) => u.startsWith('http'))
        .toList();
  }

  static List<String> decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      return (jsonDecode(raw) as List).whereType<String>().toList();
    } catch (_) {
      return const [];
    }
  }
}
