import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/app_logger.dart';

/// Stiahnutá kapitola — lokálny súbor + časy veršov (zvýraznenie, „od verša“).
class OfflineChapter {
  final String url; // serverová URL v čase stiahnutia (zistenie novej verzie)
  /// V manifeste RELATÍVNA k `bible_audio/` (iOS pri aktualizácii appky mení
  /// cestu ku kontajneru); [BibleAudioOffline.chapter] vracia absolútnu.
  final String path;
  final List<(int, double)> verses;
  final int bytes;
  const OfflineChapter(this.url, this.path, this.verses, this.bytes);

  Map<String, dynamic> toJson() => {
    'url': url,
    'path': path,
    'verses': [for (final (n, s) in verses) [n, s]],
    'bytes': bytes,
  };

  static OfflineChapter? fromJson(Object? j) {
    if (j is! Map) return null;
    final url = j['url'], path = j['path'];
    if (url is! String || path is! String) return null;
    return OfflineChapter(url, path, parseVerses(j['verses']), (j['bytes'] as num?)?.toInt() ?? 0);
  }

  static List<(int, double)> parseVerses(Object? raw) => [
    for (final v in (raw is List ? raw : const []))
      if (v is List && v.length >= 2 && v[0] is num && v[1] is num)
        ((v[0] as num).toInt(), (v[1] as num).toDouble()),
  ];
}

enum BookDownloadStatus { done, needsLogin, supportersOnly, nothing, offline, error }

/// Priebeh sťahovania knihy.
class BookDownloadProgress {
  final int done;
  final int total;
  const BookDownloadProgress(this.done, this.total);
}

/// Audio Biblie na počúvanie bez internetu (11.3.1, podnet používateľa
/// 7. 12. 2026) — sťahuje sa po knihách.
///
/// Vlastný priečinok `bible_audio/` (nie `offline_audio/` lectia): čistenie
/// lectia maže súbory staršie ako 14 dní a stiahnutá kniha má vydržať.
/// Prehrávanie: [BibleRepository.audioUrl] vráti lokálnu cestu, keď server
/// nie je dostupný, alebo keď má server tú istú verziu, akú máme stiahnutú.
class BibleAudioOffline extends ChangeNotifier {
  BibleAudioOffline._();
  static final BibleAudioOffline instance = BibleAudioOffline._();

  String get _baseUrl =>
      dotenv.env['NEXT_PUBLIC_BACKEND_URL'] ?? 'https://www.lectio.one';

  Directory? _dir;
  bool _loaded = false;

  /// '$t|$book' → kapitola → stiahnutý súbor.
  final Map<String, Map<int, OfflineChapter>> _books = {};
  final Map<String, BookDownloadProgress> _running = {};
  final Set<String> _cancel = {};

  static String key(String t, String book) => '${t.toUpperCase()}|$book';

  Future<void> init() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final docs = await getApplicationDocumentsDirectory();
      _dir = Directory('${docs.path}/bible_audio');
      final f = File('${_dir!.path}/manifest.json');
      if (await f.exists()) {
        _books.addAll(decodeManifest(await f.readAsString()));
      }
      // Súbory, ktoré systém medzitým zmazal, vyradíme.
      for (final chapters in _books.values) {
        chapters.removeWhere((_, c) => !_file(c).existsSync());
      }
      _books.removeWhere((_, chapters) => chapters.isEmpty);
    } catch (e) {
      appLogger.w('Bible offline audio (init): $e');
    }
  }

  static Map<String, Map<int, OfflineChapter>> decodeManifest(String raw) {
    final out = <String, Map<int, OfflineChapter>>{};
    try {
      final j = jsonDecode(raw);
      if (j is! Map) return out;
      for (final e in j.entries) {
        if (e.value is! Map) continue;
        final chapters = <int, OfflineChapter>{};
        for (final c in (e.value as Map).entries) {
          final n = int.tryParse('${c.key}');
          final ch = OfflineChapter.fromJson(c.value);
          if (n != null && ch != null) chapters[n] = ch;
        }
        if (chapters.isNotEmpty) out['${e.key}'] = chapters;
      }
    } catch (_) {}
    return out;
  }

  Future<void> _save() async {
    final dir = _dir;
    if (dir == null) return;
    await dir.create(recursive: true);
    final json = {
      for (final e in _books.entries)
        e.key: {for (final c in e.value.entries) '${c.key}': c.value.toJson()},
    };
    final tmp = File('${dir.path}/manifest.json.tmp');
    await tmp.writeAsString(jsonEncode(json));
    await tmp.rename('${dir.path}/manifest.json');
  }

  File _file(OfflineChapter c) => File('${_dir!.path}/${c.path}');

  /// Stiahnutá kapitola (s absolútnou cestou), ak súbor naozaj je na disku.
  OfflineChapter? chapter(String t, String book, int c) {
    final ch = _books[key(t, book)]?[c];
    if (ch == null || _dir == null) return null;
    final f = _file(ch);
    if (!f.existsSync()) return null;
    return OfflineChapter(ch.url, f.path, ch.verses, ch.bytes);
  }

  int downloadedChapters(String t, String book) => _books[key(t, book)]?.length ?? 0;

  int bookBytes(String t, String book) =>
      (_books[key(t, book)]?.values ?? const <OfflineChapter>[])
          .fold(0, (s, c) => s + c.bytes);

  int get totalBytes =>
      _books.values.expand((m) => m.values).fold(0, (s, c) => s + c.bytes);

  /// Stiahnuté knihy: (preklad, kniha, počet kapitol, bajty).
  List<(String, String, int, int)> get books => [
    for (final e in _books.entries)
      (
        e.key.split('|').first,
        e.key.split('|').last,
        e.value.length,
        e.value.values.fold(0, (s, c) => s + c.bytes),
      ),
  ];

  BookDownloadProgress? progressOf(String t, String book) => _running[key(t, book)];

  void cancel(String t, String book) => _cancel.add(key(t, book));

  /// Stiahne všetky hotové kapitoly knihy (už stiahnuté rovnakej verzie
  /// preskočí). Pravidlá prístupu rovnaké ako pri počúvaní (server).
  Future<BookDownloadStatus> downloadBook(String t, String book) async {
    await init();
    final k = key(t, book);
    if (_running.containsKey(k) || _dir == null) return BookDownloadStatus.error;
    _cancel.remove(k);
    _running[k] = const BookDownloadProgress(0, 0);
    notifyListeners();
    final client = http.Client();
    try {
      final token = Supabase.instance.client.auth.currentSession?.accessToken;
      final res = await client
          .get(
            Uri.parse('$_baseUrl/api/public/bible/audio/book').replace(
              queryParameters: {'t': t, 'b': book},
            ),
            headers: {
              if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 15));
      if (res.statusCode == 401) return BookDownloadStatus.needsLogin;
      if (res.statusCode == 403) return BookDownloadStatus.supportersOnly;
      if (res.statusCode != 200) return BookDownloadStatus.error;
      final list = ((jsonDecode(res.body) as Map)['chapters'] as List? ?? const [])
          .whereType<Map>()
          .where((m) => m['chapter'] is num && m['url'] is String)
          .toList();
      if (list.isEmpty) return BookDownloadStatus.nothing;

      final rel = '${_safe(t)}/${_safe(book)}';
      final folder = Directory('${_dir!.path}/$rel');
      await folder.create(recursive: true);
      final chapters = _books.putIfAbsent(k, () => {});
      var done = 0;
      for (final m in list) {
        if (_cancel.contains(k)) break;
        final n = (m['chapter'] as num).toInt();
        final url = m['url'] as String;
        final have = chapters[n];
        if (have == null || have.url != url || !_file(have).existsSync()) {
          final bytes = await _downloadFile(client, url, '${folder.path}/$n.mp3');
          chapters[n] = OfflineChapter(url, '$rel/$n.mp3', OfflineChapter.parseVerses(m['verses']), bytes);
          await _save();
        }
        done++;
        _running[k] = BookDownloadProgress(done, list.length);
        notifyListeners();
      }
      return BookDownloadStatus.done;
    } catch (e) {
      appLogger.w('Bible offline audio ($k): $e');
      if (e is SocketException || e is TimeoutException || e is http.ClientException) {
        return BookDownloadStatus.offline;
      }
      return BookDownloadStatus.error;
    } finally {
      client.close();
      _running.remove(k);
      _cancel.remove(k);
      if (_books[k]?.isEmpty ?? false) _books.remove(k);
      notifyListeners();
    }
  }

  /// Dočasný súbor + premenovanie — prerušené sťahovanie nenechá polovičný mp3.
  Future<int> _downloadFile(http.Client client, String url, String path) async {
    final res = await client.send(http.Request('GET', Uri.parse(url)))
        .timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}', uri: Uri.parse(url));
    final tmp = File('$path.part');
    final sink = tmp.openWrite();
    var bytes = 0;
    try {
      await for (final chunk in res.stream.timeout(const Duration(seconds: 30))) {
        sink.add(chunk);
        bytes += chunk.length;
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
    await tmp.rename(path);
    return bytes;
  }

  Future<void> deleteBook(String t, String book) async {
    await init();
    final k = key(t, book);
    final chapters = _books.remove(k);
    for (final c in chapters?.values ?? const <OfflineChapter>[]) {
      try {
        await _file(c).delete();
      } catch (_) {}
    }
    await _save();
    notifyListeners();
  }

  static String _safe(String s) => s.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
}
