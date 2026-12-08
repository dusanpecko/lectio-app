import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/app_logger.dart';
import 'bible_audio_offline.dart';
import 'bible_models.dart';
import 'bible_text.dart';

/// Stav sťahovania offline balíka prekladu.
class BibleDownload {
  final int received;
  final int? total;
  const BibleDownload(this.received, this.total);
  double? get progress =>
      total != null && total! > 0 ? (received / total!).clamp(0, 1) : null;
}

enum BibleAudioStatus {
  ok,
  needsLogin,
  supportersOnly,
  missing,
  offline,
  error,
}

class BibleAudioResult {
  final BibleAudioStatus status;
  final String? url;

  /// Začiatky veršov v nahrávke: (verš, sekundy) — prázdne pri starších.
  final List<(int, double)> verses;
  const BibleAudioResult(this.status, [this.url, this.verses = const []]);
}

/// Jediný zdroj dát SK Biblie v appke (11.3).
///
///  • **meta** (knihy, kapitoly, preklady, verzia balíka, kapitoly s audiom) —
///    z `/api/public/bible/meta`, uložené na disk → appka funguje aj offline.
///  • **text** — z offline balíka (`*.json.gz` zo Storage, ~1,6 MB na preklad).
///    SSV sa stiahne automaticky pri prvom otvorení, SEB/BOT na požiadanie.
///    Kým balík nie je, kapitola sa načíta z `/chapter`.
///  • **hľadanie** — lokálne v stiahnutom balíku, bez ohľadu na diakritiku.
///  • **audio** — URL vydáva server len predplatiteľom (Bearer token).
class BibleRepository extends ChangeNotifier {
  BibleRepository._();
  static final BibleRepository instance = BibleRepository._();

  static const defaultTranslation = 'SSV';
  static const _kTranslation = 'bible.translation';
  static const _kLast = 'bible.last';
  // Miesto zvlášť pre Starý a Nový zákon (podnet používateľky 8. 12. 2026:
  // počúva paralelne SZ aj NZ, „Pokračovať“ si pamätal len jedno).
  static const _kLastOt = 'bible.last.OT';
  static const _kLastNt = 'bible.last.NT';

  String get _baseUrl =>
      dotenv.env['NEXT_PUBLIC_BACKEND_URL'] ?? 'https://www.lectio.one';

  BibleMeta? _meta;
  BibleMeta? get meta => _meta;

  String _translation = defaultTranslation;
  String get translation => _translation;

  BiblePlace? _last; // naposledy otvorené (kvôli poradiu kariet)
  BiblePlace? _lastOt;
  BiblePlace? _lastNt;

  /// Nový zákon? null = meta ešte nie je načítaná.
  bool? isNewTestament(String book) => _meta?.book(book)?.isNewTestament;

  /// Kde pokračovať: najprv naposledy otvorené, potom miesto v druhom
  /// zákone (ak je). Najviac dve položky, každá z iného zákona.
  List<BiblePlace> get lastPlaces {
    final out = <BiblePlace>[];
    final seen = <bool?>{};
    for (final p in [_last, _lastOt, _lastNt]) {
      if (p == null) continue;
      final nt = isNewTestament(p.book);
      if (seen.contains(nt)) continue;
      seen.add(nt);
      out.add(p);
    }
    return out;
  }

  /// Dnešné lectio (súradnica, napr. „Lk 21, 5-11“) — nastavuje home, aby
  /// kapitola Biblie vedela ukázať „K tomuto úryvku je dnešné lectio“.
  String? get todayLectioRef => _todayLectioRef;
  String? _todayLectioRef;
  set todayLectioRef(String? v) {
    if (v == _todayLectioRef) return;
    _todayLectioRef = v;
    // Otvorený úvod Biblie / čítačka (napr. nový deň po návrate do appky).
    notifyListeners();
  }

  /// Skrytý úryvok lectio — len v pamäti, po reštarte appky sa karta vráti.
  String? _dismissedLectioRef;
  bool get showTodayLectio =>
      todayLectioRef != null && todayLectioRef != _dismissedLectioRef;
  void dismissTodayLectio() {
    _dismissedLectioRef = todayLectioRef;
    notifyListeners();
  }

  Directory? _dir;
  final Map<String, int> _downloaded = {}; // kód → verzia na disku
  final Map<String, _BundleData> _bundles = {}; // načítané v pamäti
  final Map<String, Future<_BundleData?>> _bundleLoading = {};
  final Map<String, BibleDownload> _downloads = {}; // práve sa sťahuje
  final Map<String, BibleChapter> _chapterCache = {}; // z API (bez balíka)

  bool isDownloaded(String code) => _downloaded.containsKey(code);
  BibleDownload? downloadOf(String code) => _downloads[code];

  Future<void>? _init;

  /// Načíta preferencie, meta z disku a (na pozadí) obnoví meta zo siete.
  /// Bezpečné volať opakovane.
  Future<void> init() => _init ??= _doInit();

  Future<void> _doInit() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Prvé otvorenie: preklad podľa Nastavení appky (Biblia pre lectio).
      _translation =
          prefs.getString(_kTranslation) ??
          switch (prefs.getString('selectedBible')) {
            'biblia_2' => 'BOT',
            'biblia_3' => 'SEB',
            _ => defaultTranslation,
          };
      _last = BiblePlace.decode(prefs.getString(_kLast));
      _lastOt = BiblePlace.decode(prefs.getString(_kLastOt));
      _lastNt = BiblePlace.decode(prefs.getString(_kLastNt));

      final support = await getApplicationSupportDirectory();
      _dir = Directory('${support.path}/bible');
      await _dir!.create(recursive: true);
      for (final f in _dir!.listSync().whereType<File>()) {
        final m = RegExp(r'sk-(\w+)-v(\d+)\.json\.gz$').firstMatch(f.path);
        if (m != null) _downloaded[m.group(1)!] = int.parse(m.group(2)!);
      }

      final metaFile = File('${_dir!.path}/meta.json');
      if (await metaFile.exists()) {
        try {
          _meta = BibleMeta.fromJson(
            jsonDecode(await metaFile.readAsString()) as Map<String, dynamic>,
          );
        } catch (e) {
          appLogger.w('Bible: poškodené meta na disku: $e');
        }
      }
      notifyListeners();
    } catch (e) {
      appLogger.e('Bible init: $e');
    }
    // Sieť: ak meta ešte nemáme, počkaj; inak obnov na pozadí.
    if (_meta == null) {
      await refreshMeta();
    } else {
      unawaited(refreshMeta());
    }
  }

  Future<bool> refreshMeta() async {
    try {
      final res = await http
          .get(Uri.parse('$_baseUrl/api/public/bible/meta'))
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
      final body = utf8.decode(res.bodyBytes);
      _meta = BibleMeta.fromJson(jsonDecode(body) as Map<String, dynamic>);
      if (_dir != null) {
        await File('${_dir!.path}/meta.json').writeAsString(body);
      }
      if (_meta!.translation(_translation) == null) {
        _translation = defaultTranslation;
      }
      notifyListeners();
      // Zastaraný balík (admin ho pregeneroval) → stiahni novú verziu.
      for (final e in _downloaded.entries.toList()) {
        final v = _meta!.translation(e.key)?.bundleVersion;
        if (v != null && v > e.value) unawaited(download(e.key));
      }
      return true;
    } catch (e) {
      appLogger.w('Bible meta: $e');
      return false;
    }
  }

  /// Pri prvom otvorení stiahne predvolený preklad (SSV) na čítanie offline.
  Future<void> ensureDefaultDownloaded() async {
    await init();
    if (!isDownloaded(defaultTranslation)) {
      unawaited(download(defaultTranslation));
    }
    // Aj zvolený preklad (napr. BOT z Nastavení), aby fungoval offline.
    if (_translation != defaultTranslation &&
        _meta?.translation(_translation) != null &&
        !isDownloaded(_translation)) {
      unawaited(download(_translation));
    }
  }

  /// [notify] = false pri volaní z `initState` (notifikácia počas buildu by
  /// prekreslila iné obrazovky) — potom zavolať [touch] po prvom snímku.
  Future<void> setTranslation(String code, {bool notify = true}) async {
    if (_translation == code) return;
    _translation = code;
    if (notify) notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kTranslation, code);
  }

  void touch() => notifyListeners();

  /// Skryje „Pokračovať v čítaní“ pre zákon, do ktorého patrí [place]
  /// (pri ďalšom čítaní sa pozícia uloží znova).
  Future<void> clearLastPlace(BiblePlace place) async {
    final nt = isNewTestament(place.book);
    bool same(BiblePlace? p) => p != null && isNewTestament(p.book) == nt;
    if (same(_last)) _last = null;
    if (same(_lastOt)) _lastOt = null;
    if (same(_lastNt)) _lastNt = null;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    if (_last == null) await prefs.remove(_kLast);
    if (_lastOt == null) await prefs.remove(_kLastOt);
    if (_lastNt == null) await prefs.remove(_kLastNt);
  }

  Future<void> saveLastPlace(BiblePlace place) async {
    // Prechod zo starších verzií: jediné uložené miesto zaradíme do jeho
    // zákona skôr, než ho prepíše miesto z druhého zákona.
    final prev = _last;
    final prevNt = prev != null ? isNewTestament(prev.book) : null;
    if (prevNt == false && _lastOt == null) _lastOt = prev;
    if (prevNt == true && _lastNt == null) _lastNt = prev;
    _last = place;
    final nt = isNewTestament(place.book);
    if (nt == true) _lastNt = place;
    if (nt == false) _lastOt = place;
    // Úvod Biblie (karta „Pokračovať v čítaní“) je pod čítačkou v zásobníku —
    // bez notifikácie by po návrate ukazoval starú kapitolu. Až po snímke,
    // lebo sa volá aj z nastavenia strán v čítačke.
    SchedulerBinding.instance.addPostFrameCallback((_) => notifyListeners());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLast, place.encode());
    if (_lastNt != null) await prefs.setString(_kLastNt, _lastNt!.encode());
    if (_lastOt != null) await prefs.setString(_kLastOt, _lastOt!.encode());
  }

  // ── Offline balíky ───────────────────────────────────────────────────────

  Future<bool> download(String code) async {
    await init();
    if (_downloads.containsKey(code)) return false;
    final t = _meta?.translation(code);
    final url = t?.bundleUrl;
    final version = t?.bundleVersion;
    if (url == null || version == null || _dir == null) return false;

    _downloads[code] = BibleDownload(0, t!.bundleBytes);
    notifyListeners();
    final client = http.Client();
    try {
      final res = await client
          .send(http.Request('GET', Uri.parse(url)))
          .timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
      final total = res.contentLength ?? t.bundleBytes;
      final bytes = BytesBuilder(copy: false);
      var lastNotify = DateTime.now();
      await for (final chunk in res.stream.timeout(
        const Duration(seconds: 30),
      )) {
        bytes.add(chunk);
        final now = DateTime.now();
        if (now.difference(lastNotify).inMilliseconds > 150) {
          lastNotify = now;
          _downloads[code] = BibleDownload(bytes.length, total);
          notifyListeners();
        }
      }
      final data = bytes.takeBytes();
      // Overenie pred uložením — rozbitý súbor by čítačku zablokoval.
      final parsed = await _parseInIsolate(data);
      final file = File('${_dir!.path}/sk-$code-v$version.json.gz');
      await file.writeAsBytes(data, flush: true);
      for (final f in _dir!.listSync().whereType<File>()) {
        if (f.path.contains('sk-$code-v') && f.path != file.path) {
          await f.delete().catchError((_) => f);
        }
      }
      _downloaded[code] = version;
      _bundles[code] = parsed;
      _bundleLoading.remove(code);
      return true;
    } catch (e) {
      appLogger.w('Bible download $code: $e');
      return false;
    } finally {
      client.close();
      _downloads.remove(code);
      notifyListeners();
    }
  }

  Future<void> deleteDownload(String code) async {
    if (_dir == null) return;
    for (final f in _dir!.listSync().whereType<File>()) {
      if (f.path.contains('sk-$code-v')) await f.delete();
    }
    _downloaded.remove(code);
    _bundles.remove(code);
    _bundleLoading.remove(code);
    notifyListeners();
  }

  Future<_BundleData?> _bundle(String code) {
    final mem = _bundles[code];
    if (mem != null) return Future.value(mem);
    final v = _downloaded[code];
    if (v == null || _dir == null) return Future.value(null);
    return _bundleLoading[code] ??= () async {
      try {
        final bytes = await File(
          '${_dir!.path}/sk-$code-v$v.json.gz',
        ).readAsBytes();
        final parsed = await _parseInIsolate(bytes);
        _bundles[code] = parsed;
        return parsed;
      } catch (e) {
        appLogger.w('Bible: balík $code sa nedá načítať ($e) — mažem');
        await deleteDownload(code);
        return null;
      } finally {
        _bundleLoading.remove(code);
      }
    }();
  }

  // ── Text ─────────────────────────────────────────────────────────────────

  /// Kapitola z pamäte (ak je balík načítaný) — synchrónne, bez blikania.
  BibleChapter? chapterSync(String t, String book, int chapter) =>
      _bundles[t]?.chapters[book]?[chapter] ??
      _chapterCache['$t|$book|$chapter'];

  Future<BibleChapter?> chapter(String t, String book, int chapter) async {
    await init();
    final sync = chapterSync(t, book, chapter);
    if (sync != null) return sync;
    final b = await _bundle(t);
    if (b != null) return b.chapters[book]?[chapter];
    try {
      final uri = Uri.parse(
        '$_baseUrl/api/public/bible/chapter',
      ).replace(queryParameters: {'t': t, 'b': book, 'c': '$chapter'});
      final res = await http.get(uri).timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return null;
      final j = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final ch = BibleChapter(
        translation: t,
        book: book,
        chapter: chapter,
        verses: [
          for (final v in (j['verses'] as List? ?? const []))
            BibleVerse((v[0] as num).toInt(), v[1] as String),
        ],
        headings: [
          for (final h in (j['headings'] as List? ?? const []))
            BibleHeading((h[0] as num).toInt(), h[1] as String),
        ],
      );
      _chapterCache['$t|$book|$chapter'] = ch;
      return ch;
    } catch (e) {
      appLogger.w('Bible chapter $t $book $chapter: $e');
      return null;
    }
  }

  // ── Hľadanie ─────────────────────────────────────────────────────────────

  /// Hľadá vo [t] (musí byť stiahnutý). Všetky slová musia byť vo verši;
  /// diakritika a veľkosť písmen sa ignorujú. null = preklad nie je offline.
  Future<List<BibleSearchHit>?> search(
    String t,
    String query, {
    int limit = 300,
    bool? newTestament, // null = celé Písmo
  }) async {
    final b = await _bundle(t);
    if (b == null) return null;
    final words = normalizeForSearch(
      query,
    ).split(RegExp(r'\s+')).where((w) => w.length >= 2).toList();
    if (words.isEmpty) return const [];
    final scope = newTestament == null
        ? null
        : {
            for (final bk in _meta?.books ?? const <BibleBook>[])
              if (bk.isNewTestament == newTestament) bk.code,
          };
    final hits = <BibleSearchHit>[];
    final idx = b.index;
    for (var i = 0; i < idx.length; i++) {
      // Dlhé hľadanie nesmie zamraziť UI — pustiť snímku každých 4000 veršov
      // (pred `continue`, inak by sa sem nedošlo pri nezhode).
      if (i > 0 && i % 4000 == 0) await Future<void>.delayed(Duration.zero);
      final e = idx[i];
      if (scope != null && !scope.contains(e.book)) continue;
      var ok = true;
      for (final w in words) {
        if (!e.norm.contains(w)) {
          ok = false;
          break;
        }
      }
      if (!ok) continue;
      final verse = b.chapters[e.book]![e.chapter]!.verses[e.pos];
      hits.add(BibleSearchHit(e.book, e.chapter, verse.number, verse.text));
      if (hits.length >= limit) break;
    }
    return hits;
  }

  // ── Audio (predplatitelia) ───────────────────────────────────────────────

  Future<BibleAudioResult> audioUrl(String t, String book, int chapter) async {
    // Stiahnutá kapitola (11.3.1, počúvanie offline): bez internetu sa hrá
    // ona; s internetom rozhoduje server (prístup) a ak má tú istú verziu,
    // hrá sa lokálny súbor. Kratší limit, nech offline nečaká 12 s.
    await BibleAudioOffline.instance.init();
    final local = BibleAudioOffline.instance.chapter(t, book, chapter);
    // Pýtame sa servera aj bez prihlásenia — admin môže audio dočasne
    // otvoriť všetkým (napr. Vianoce); inak server vráti 401 → needsLogin.
    final token = Supabase.instance.client.auth.currentSession?.accessToken;
    try {
      final uri = Uri.parse(
        '$_baseUrl/api/public/bible/audio',
      ).replace(queryParameters: {'t': t, 'b': book, 'c': '$chapter'});
      final res = await http
          .get(
            uri,
            headers: {
              if (token != null && token.isNotEmpty)
                'Authorization': 'Bearer $token',
            },
          )
          .timeout(Duration(seconds: local != null ? 4 : 12));
      switch (res.statusCode) {
        case 200:
          final j = jsonDecode(res.body) as Map;
          final url = j['url'] as String?;
          if (local != null && url == local.url) {
            return BibleAudioResult(
              BibleAudioStatus.ok,
              local.path,
              local.verses,
            );
          }
          final verses = [
            for (final v in (j['verses'] as List? ?? const []))
              if (v is List && v.length >= 2)
                ((v[0] as num).toInt(), (v[1] as num).toDouble()),
          ];
          return url == null
              ? const BibleAudioResult(BibleAudioStatus.missing)
              : BibleAudioResult(BibleAudioStatus.ok, url, verses);
        case 401:
          return const BibleAudioResult(BibleAudioStatus.needsLogin);
        case 403:
          return const BibleAudioResult(BibleAudioStatus.supportersOnly);
        case 404:
          return const BibleAudioResult(BibleAudioStatus.missing);
        default:
          return const BibleAudioResult(BibleAudioStatus.error);
      }
    } catch (e) {
      appLogger.w('Bible audio: $e');
      // Bez internetu (aj na simulátore, kde connectivity hlási „online“).
      if (e is SocketException ||
          e is TimeoutException ||
          e is http.ClientException) {
        if (local != null) {
          return BibleAudioResult(
            BibleAudioStatus.ok,
            local.path,
            local.verses,
          );
        }
        return const BibleAudioResult(BibleAudioStatus.offline);
      }
      return const BibleAudioResult(BibleAudioStatus.error);
    }
  }

  // ── Navigácia ────────────────────────────────────────────────────────────

  /// Všetky kapitoly prekladu v kanonickom poradí — pre listovanie naprieč
  /// knihami.
  List<(String, int)> flatChapters(String t) => [
    for (final b in _meta?.books ?? const <BibleBook>[])
      for (final c in b.chaptersOf(t)) (b.code, c),
  ];
}

// ── Parsovanie balíka (v izoláte) ──────────────────────────────────────────

class _IndexEntry {
  final String book;
  final int chapter;
  final int pos; // index verša v kapitole
  final String norm;
  const _IndexEntry(this.book, this.chapter, this.pos, this.norm);
}

class _BundleData {
  final Map<String, Map<int, BibleChapter>> chapters;
  final List<_IndexEntry> index;
  const _BundleData(this.chapters, this.index);
}

/// Rozbalenie balíka mimo hlavného vlákna. MUSÍ byť top-level: closure
/// v metóde repozitára zachytí aj `this` (s Future vo vnútri) a
/// `Isolate.run` ho odmietne („object is unsendable“). Tak sa v 11.3.0
/// pri každom načítaní z disku balík zmazal → text offline nefungoval
/// (Pixel 7. 12. 2026).
Future<_BundleData> _parseInIsolate(Uint8List bytes) =>
    Isolate.run(() => _parseBundle(bytes));

_BundleData _parseBundle(Uint8List bytes) {
  // Storage posiela application/gzip bez Content-Encoding → rozbaliť tu.
  final raw = bytes.length > 2 && bytes[0] == 0x1f && bytes[1] == 0x8b
      ? gzip.decode(bytes)
      : bytes;
  final j = jsonDecode(utf8.decode(raw)) as Map<String, dynamic>;
  final t = j['translation'] is Map
      ? (j['translation'] as Map)['code'] as String
      : j['translation'].toString();
  final chapters = <String, Map<int, BibleChapter>>{};
  final index = <_IndexEntry>[];
  for (final b in (j['books'] as List)) {
    final code = b['code'] as String;
    final map = chapters[code] = {};
    for (final c in (b['chapters'] as List)) {
      final n = (c['c'] as num).toInt();
      final verses = [
        for (final v in (c['v'] as List? ?? const []))
          BibleVerse((v[0] as num).toInt(), v[1] as String),
      ];
      map[n] = BibleChapter(
        translation: t,
        book: code,
        chapter: n,
        verses: verses,
        headings: [
          for (final h in (c['h'] as List? ?? const []))
            BibleHeading((h[0] as num).toInt(), h[1] as String),
        ],
      );
      for (var i = 0; i < verses.length; i++) {
        index.add(_IndexEntry(code, n, i, normalizeForSearch(verses[i].text)));
      }
    }
  }
  return _BundleData(chapters, index);
}
