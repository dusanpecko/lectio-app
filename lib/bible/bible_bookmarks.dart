import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/app_logger.dart';

class BibleBookmark {
  final String translation;
  final String book;
  final int chapter;
  final List<int> verses; // zoradené
  final String text; // úryvok pre zoznam (offline)
  final DateTime createdAt;

  BibleBookmark({
    required this.translation,
    required this.book,
    required this.chapter,
    required List<int> verses,
    required this.text,
    DateTime? createdAt,
  }) : verses = (verses.toSet().toList()..sort()),
       createdAt = createdAt ?? DateTime.now();

  String get key => '$translation|$book|$chapter|${verses.join(',')}';

  Map<String, dynamic> toJson() => {
    'translation': translation,
    'book': book,
    'chapter': chapter,
    'verses': verses,
    'text': text,
    'created_at': createdAt.toUtc().toIso8601String(),
  };

  factory BibleBookmark.fromJson(Map<String, dynamic> j) => BibleBookmark(
    translation: j['translation'] as String,
    book: j['book'] as String,
    chapter: (j['chapter'] as num).toInt(),
    verses: [for (final v in (j['verses'] as List)) (v as num).toInt()],
    text: (j['text'] as String?) ?? '',
    createdAt: DateTime.tryParse(j['created_at'] as String? ?? ''),
  );
}

/// Záložky Biblie — lokálne (SharedPreferences), a ak je človek prihlásený,
/// zrkadlené do `bible_bookmarks` (RLS: len vlastné riadky), aby ich mal aj
/// na inom zariadení. Bez prihlásenia všetko funguje lokálne.
class BibleBookmarks extends ChangeNotifier {
  BibleBookmarks._();
  static final BibleBookmarks instance = BibleBookmarks._();

  static const _kLocal = 'bible.bookmarks';
  static const _table = 'bible_bookmarks';

  /// Účet, ktorého záložky sú v lokálnej cache (null = zatiaľ bez účtu).
  /// Po prihlásení iným účtom sa cudzia cache na server nenahrá.
  static const _kOwner = 'bible.bookmarks.owner';

  /// Kľúče záložiek, o ktorých vieme, že sú na serveri. Chýbajú pri ďalšej
  /// synchronizácii → zmazané inde, lokálne sa nevzkriesia.
  static const _kSynced = 'bible.bookmarks.synced';

  /// Lokálne zmazané záložky, ktoré sa na serveri ešte zmazať nepodarilo
  /// (offline / odhlásený) — zmažú sa pri ďalšej synchronizácii.
  static const _kDeleted = 'bible.bookmarks.deleted';

  final Set<String> _synced = {};
  final Set<String> _deleted = {};

  final List<BibleBookmark> _items = [];
  List<BibleBookmark> get items => List.unmodifiable(_items);
  bool _loaded = false;

  SupabaseClient get _db => Supabase.instance.client;
  String? get _userId => _db.auth.currentUser?.id;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kLocal);
      if (raw != null) {
        _items
          ..clear()
          ..addAll([
            for (final e in (jsonDecode(raw) as List))
              BibleBookmark.fromJson((e as Map).cast<String, dynamic>()),
          ]);
        _sort();
      }
      _synced
        ..clear()
        ..addAll(prefs.getStringList(_kSynced) ?? const []);
      _deleted
        ..clear()
        ..addAll(prefs.getStringList(_kDeleted) ?? const []);
    } catch (e) {
      appLogger.w('BibleBookmarks load: $e');
    }
    notifyListeners();
    unawaited(sync());
  }

  bool isBookmarked(String t, String book, int chapter, int verse) =>
      _items.any(
        (b) =>
            b.translation == t &&
            b.book == book &&
            b.chapter == chapter &&
            b.verses.contains(verse),
      );

  Future<void> add(BibleBookmark b) async {
    await load();
    _items.removeWhere((x) => x.key == b.key);
    _items.add(b);
    _deleted.remove(b.key);
    _sort();
    notifyListeners();
    await _saveLocal();
    final uid = _userId;
    if (uid == null) return;
    try {
      await _db.from(_table).upsert({
        ...b.toJson(),
        'user_id': uid,
      }, onConflict: 'user_id,translation,book,chapter,verses');
      _synced.add(b.key);
      await _saveLocal(owner: uid);
    } catch (e) {
      appLogger.w('BibleBookmarks upsert: $e');
    }
  }

  Future<void> remove(BibleBookmark b) async {
    _items.removeWhere((x) => x.key == b.key);
    // Na serveri môže byť (synchronizovaná, alebo upsert prešiel) → kým sa
    // nezmaže aj tam, drž ju ako zmazanú, inak ju sync vráti.
    _deleted.add(b.key);
    notifyListeners();
    await _saveLocal();
    final uid = _userId;
    if (uid == null) return;
    if (await _deleteRemote(uid, b.key)) await _saveLocal();
  }

  /// Zmaže záložku [key] na serveri; true = podarilo sa (alebo nebola).
  Future<bool> _deleteRemote(String uid, String key) async {
    final p = key.split('|');
    final chapter = p.length == 4 ? int.tryParse(p[2]) : null;
    if (chapter == null) {
      _deleted.remove(key);
      return true;
    }
    try {
      await _db
          .from(_table)
          .delete()
          .eq('user_id', uid)
          .eq('translation', p[0])
          .eq('book', p[1])
          .eq('chapter', chapter)
          .eq('verses', '{${p[3]}}');
      _deleted.remove(key);
      _synced.remove(key);
      return true;
    } catch (e) {
      appLogger.w('BibleBookmarks delete: $e');
      return false;
    }
  }

  /// Zlúči lokálne a serverové záložky a chýbajúce nahrá. Záložky zmazané
  /// lokálne sa najprv zmažú aj na serveri; záložky, ktoré už na serveri boli
  /// a teraz chýbajú (zmazané na inom zariadení), sa lokálne nevracajú.
  Future<void> sync() async {
    final uid = _userId;
    if (uid == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final owner = prefs.getString(_kOwner);
      if (owner != null && owner != uid) {
        // Cache patrí inému účtu (odhlásenie → prihlásenie iným) — nenahrávať.
        _items.clear();
        _synced.clear();
        _deleted.clear();
      }
      for (final key in _deleted.toList()) {
        await _deleteRemote(uid, key);
      }
      final rows = await _db
          .from(_table)
          .select('translation, book, chapter, verses, text, created_at')
          .eq('user_id', uid);
      final remote = <String, BibleBookmark>{
        for (final r in rows)
          if (!_deleted.contains(BibleBookmark.fromJson(r).key))
            BibleBookmark.fromJson(r).key: BibleBookmark.fromJson(r),
      };
      final missingRemote = _items
          .where((b) => !remote.containsKey(b.key) && !_synced.contains(b.key))
          .toList();
      final merged = {
        ...remote,
        for (final b in _items)
          if (remote.containsKey(b.key) || !_synced.contains(b.key)) b.key: b,
      };
      _items
        ..clear()
        ..addAll(merged.values);
      _synced
        ..clear()
        ..addAll(remote.keys);
      _sort();
      notifyListeners();
      await _saveLocal(owner: uid);
      if (missingRemote.isNotEmpty) {
        await _db.from(_table).upsert([
          for (final b in missingRemote) {...b.toJson(), 'user_id': uid},
        ], onConflict: 'user_id,translation,book,chapter,verses');
        _synced.addAll(missingRemote.map((b) => b.key));
        await _saveLocal(owner: uid);
      }
    } catch (e) {
      appLogger.w('BibleBookmarks sync: $e');
    }
  }

  void _sort() => _items.sort((a, b) => b.createdAt.compareTo(a.createdAt));

  Future<void> _saveLocal({String? owner}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kLocal,
      jsonEncode([for (final b in _items) b.toJson()]),
    );
    await prefs.setStringList(_kSynced, _synced.toList());
    await prefs.setStringList(_kDeleted, _deleted.toList());
    if (owner != null) await prefs.setString(_kOwner, owner);
  }
}
