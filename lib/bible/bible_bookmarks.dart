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
    } catch (e) {
      appLogger.w('BibleBookmarks upsert: $e');
    }
  }

  Future<void> remove(BibleBookmark b) async {
    _items.removeWhere((x) => x.key == b.key);
    notifyListeners();
    await _saveLocal();
    final uid = _userId;
    if (uid == null) return;
    try {
      await _db
          .from(_table)
          .delete()
          .eq('user_id', uid)
          .eq('translation', b.translation)
          .eq('book', b.book)
          .eq('chapter', b.chapter)
          .eq('verses', '{${b.verses.join(',')}}');
    } catch (e) {
      appLogger.w('BibleBookmarks delete: $e');
    }
  }

  /// Zlúči lokálne a serverové záložky (zjednotenie) a chýbajúce nahrá.
  Future<void> sync() async {
    final uid = _userId;
    if (uid == null) return;
    try {
      final rows = await _db
          .from(_table)
          .select('translation, book, chapter, verses, text, created_at')
          .eq('user_id', uid);
      final remote = {
        for (final r in rows)
          BibleBookmark.fromJson(r).key: BibleBookmark.fromJson(r),
      };
      final local = {for (final b in _items) b.key: b};
      final missingRemote = local.values
          .where((b) => !remote.containsKey(b.key))
          .toList();
      final merged = {...remote, ...local};
      _items
        ..clear()
        ..addAll(merged.values);
      _sort();
      notifyListeners();
      await _saveLocal();
      if (missingRemote.isNotEmpty) {
        await _db.from(_table).upsert([
          for (final b in missingRemote) {...b.toJson(), 'user_id': uid},
        ], onConflict: 'user_id,translation,book,chapter,verses');
      }
    } catch (e) {
      appLogger.w('BibleBookmarks sync: $e');
    }
  }

  void _sort() => _items.sort((a, b) => b.createdAt.compareTo(a.createdAt));

  Future<void> _saveLocal() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kLocal,
      jsonEncode([for (final b in _items) b.toJson()]),
    );
  }
}
