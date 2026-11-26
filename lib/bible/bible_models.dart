/// Dátové modely SK Biblie (11.3). Štruktúra prichádza z
/// `/api/public/bible/meta`, text z offline balíka alebo `/chapter`.
library;

class BibleTranslation {
  final String code; // SSV, SEB, BOT
  final String name;
  final String attribution;
  final int? bundleVersion;
  final String? bundleUrl;
  final int? bundleBytes;

  /// Kapitoly s hotovým audiom: kód knihy → čísla kapitol.
  final Map<String, Set<int>> audio;

  const BibleTranslation({
    required this.code,
    required this.name,
    required this.attribution,
    this.bundleVersion,
    this.bundleUrl,
    this.bundleBytes,
    this.audio = const {},
  });

  bool hasAudio(String book, int chapter) =>
      audio[book]?.contains(chapter) ?? false;

  factory BibleTranslation.fromJson(Map<String, dynamic> j) {
    final bundle = j['bundle'] as Map<String, dynamic>?;
    final audioRaw = (j['audio'] as Map?)?.cast<String, dynamic>() ?? const {};
    return BibleTranslation(
      code: j['code'] as String,
      name: (j['name'] as String?) ?? j['code'] as String,
      attribution: (j['attribution'] as String?) ?? '',
      bundleVersion: (bundle?['version'] as num?)?.toInt(),
      bundleUrl: bundle?['url'] as String?,
      bundleBytes: (bundle?['bytes'] as num?)?.toInt(),
      audio: {
        for (final e in audioRaw.entries)
          e.key: {for (final c in (e.value as List)) (c as num).toInt()},
      },
    );
  }
}

class BibleBook {
  final String code; // Jn, 1Kor, Ž …
  final String name; // Ján
  final String fullName; // Evanjelium podľa Jána
  final int order; // kanonické poradie 1–75
  final bool isNewTestament;

  /// Kapitoly podľa prekladu: kód prekladu → [(kapitola, počet veršov)].
  final Map<String, List<(int, int)>> chapters;

  const BibleBook({
    required this.code,
    required this.name,
    required this.fullName,
    required this.order,
    required this.isNewTestament,
    required this.chapters,
  });

  List<int> chaptersOf(String translation) =>
      chapters[translation]?.map((e) => e.$1).toList() ?? const [];

  bool hasTranslation(String translation) =>
      chapters[translation]?.isNotEmpty ?? false;

  factory BibleBook.fromJson(Map<String, dynamic> j) {
    final ch = (j['chapters'] as Map?)?.cast<String, dynamic>() ?? const {};
    return BibleBook(
      code: j['code'] as String,
      name: (j['name'] as String?) ?? j['code'] as String,
      fullName: (j['full_name'] as String?) ?? (j['name'] as String? ?? ''),
      order: (j['order'] as num?)?.toInt() ?? 0,
      isNewTestament: j['testament'] == 'NT',
      chapters: {
        for (final e in ch.entries)
          e.key: [
            for (final pair in (e.value as List))
              ((pair[0] as num).toInt(), (pair[1] as num).toInt()),
          ],
      },
    );
  }
}

class BibleMeta {
  final List<BibleTranslation> translations;
  final List<BibleBook> books;

  const BibleMeta({required this.translations, required this.books});

  BibleTranslation? translation(String code) {
    for (final t in translations) {
      if (t.code == code) return t;
    }
    return null;
  }

  BibleBook? book(String code) {
    final lc = code.toLowerCase();
    for (final b in books) {
      if (b.code.toLowerCase() == lc) return b;
    }
    return null;
  }

  factory BibleMeta.fromJson(Map<String, dynamic> j) => BibleMeta(
    translations: [
      for (final t in (j['translations'] as List? ?? const []))
        BibleTranslation.fromJson((t as Map).cast<String, dynamic>()),
    ],
    books: [
      for (final b in (j['books'] as List? ?? const []))
        BibleBook.fromJson((b as Map).cast<String, dynamic>()),
    ]..sort((a, b) => a.order.compareTo(b.order)),
  );
}

class BibleVerse {
  final int number;
  final String text;
  const BibleVerse(this.number, this.text);
}

/// Nadpis úseku — vykreslí sa pred veršom [beforeVerse].
class BibleHeading {
  final int beforeVerse;
  final String title;
  const BibleHeading(this.beforeVerse, this.title);
}

class BibleChapter {
  final String translation;
  final String book;
  final int chapter;
  final List<BibleVerse> verses;
  final List<BibleHeading> headings;

  const BibleChapter({
    required this.translation,
    required this.book,
    required this.chapter,
    required this.verses,
    required this.headings,
  });

  /// Text vybraných veršov (pre kopírovanie/zdieľanie) — bez čísel pri jednom
  /// verši, s číslami pri viacerých.
  String textOf(Iterable<int> numbers) {
    final set = numbers.toSet();
    final picked = verses.where((v) => set.contains(v.number)).toList();
    if (picked.length == 1) return picked.first.text;
    return picked.map((v) => '${v.number} ${v.text}').join(' ');
  }
}

/// Miesto v Písme (kapitola v preklade).
class BiblePlace {
  final String translation;
  final String book;
  final int chapter;
  const BiblePlace(this.translation, this.book, this.chapter);

  String encode() => '$translation|$book|$chapter';

  static BiblePlace? decode(String? s) {
    final p = s?.split('|');
    if (p == null || p.length != 3) return null;
    final c = int.tryParse(p[2]);
    if (c == null) return null;
    return BiblePlace(p[0], p[1], c);
  }
}

/// Výsledok hľadania.
class BibleSearchHit {
  final String book;
  final int chapter;
  final int verse;
  final String text;
  const BibleSearchHit(this.book, this.chapter, this.verse, this.text);
}

/// Formátovanie súradnice „Jn 10, 1-5“ z vybraných veršov.
String formatBibleRef(String bookName, int chapter, Iterable<int> verses) {
  final ch = chapter == 0 ? 'Prológ' : '$chapter';
  final list = verses.toSet().toList()..sort();
  if (list.isEmpty) return '$bookName $ch';
  final parts = <String>[];
  var start = list.first;
  var prev = start;
  for (final v in list.skip(1)) {
    if (v == prev + 1) {
      prev = v;
      continue;
    }
    parts.add(start == prev ? '$start' : '$start-$prev');
    start = prev = v;
  }
  parts.add(start == prev ? '$start' : '$start-$prev');
  return '$bookName $ch, ${parts.join('. ')}';
}
