/// Potulky s Bibliou — obsah jedného dňa (kontrakt `/api/public/potulky/demo`,
/// tvar podľa `backend/src/data/potulky/types.ts`).
library;

String _s(Object? v) => v is String ? v : '';
String? _sn(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
int _i(Object? v, [int d = 0]) => v is num ? v.toInt() : d;
Map<String, dynamic> _m(Object? v) =>
    v is Map ? Map<String, dynamic>.from(v) : const {};
List<String> _ls(Object? v) =>
    v is List ? v.whereType<String>().toList() : const [];

enum WordDir { right, down, downRight }

WordDir? _dir(Object? v) => switch (v) {
  'right' => WordDir.right,
  'down' => WordDir.down,
  'down-right' => WordDir.downRight,
  _ => null,
};

class WordPlacement {
  final String word;
  final int row;
  final int col;
  final WordDir dir;
  const WordPlacement(this.word, this.row, this.col, this.dir);

  /// Bunky slova v mriežke (riadok, stĺpec).
  List<(int, int)> get cells {
    final (dr, dc) = switch (dir) {
      WordDir.right => (0, 1),
      WordDir.down => (1, 0),
      WordDir.downRight => (1, 1),
    };
    return [
      for (var i = 0; i < word.runes.length; i++) (row + i * dr, col + i * dc),
    ];
  }
}

class WordsearchConfig {
  final int gridSize;
  final List<WordDir> directions;
  final List<List<String>> grid;
  final List<String> words;
  final List<WordPlacement> placements;
  final String targetWord;
  final List<String> hints;
  final String mercyText;
  final String intro;
  final String foundText;
  final String targetFoundText;

  const WordsearchConfig({
    required this.gridSize,
    required this.directions,
    required this.grid,
    required this.words,
    required this.placements,
    required this.targetWord,
    required this.hints,
    required this.mercyText,
    required this.intro,
    required this.foundText,
    required this.targetFoundText,
  });

  factory WordsearchConfig.fromJson(Map<String, dynamic> j) {
    final grid = [
      for (final row in _ls(j['grid']))
        [for (final r in row.runes) String.fromCharCode(r)],
    ];
    return WordsearchConfig(
      gridSize: _i(j['grid_size'], grid.length),
      directions: [
        for (final d in (j['directions'] as List? ?? const [])) ?_dir(d),
      ],
      grid: grid,
      words: _ls(j['words']),
      placements: [
        for (final p in (j['placements'] as List? ?? const []))
          if (p is Map && _dir(p['dir']) != null)
            WordPlacement(
              _s(p['word']),
              _i(p['row']),
              _i(p['col']),
              _dir(p['dir'])!,
            ),
      ],
      targetWord: _s(j['target_word']),
      hints: _ls(j['hints']),
      mercyText: _s(j['mercy_text']),
      intro: _s(j['intro']),
      foundText: _s(j['found_text']),
      targetFoundText: _s(j['target_found_text']),
    );
  }
}

class PotulkyLetter {
  final String char;
  final String name;
  final String sound;
  final int position;
  final String funfact;
  final String positionText;
  const PotulkyLetter({
    required this.char,
    required this.name,
    required this.sound,
    required this.position,
    required this.funfact,
    required this.positionText,
  });
}

class ReflectionPart {
  final String title;
  final String videoLabel;
  final String? videoUrl;
  const ReflectionPart(this.title, this.videoLabel, this.videoUrl);
}

class PotulkyDay {
  final String seriesName;
  final String verse;
  final String verseRef;
  final int charCount;

  /// Úvodné video série (~1 min) — voliteľné.
  final String? introVideoUrl;
  final int dayNumber;
  final String slug;
  final String name;
  final String theme;
  final String bibleRef;
  final String? illustrationUrl;
  final int nextDayNumber;
  final String nextName;
  final String nextTheme;
  final String welcomeText;
  final String? welcomeAudioUrl;
  final WordsearchConfig activity;
  final String unlockText;
  final String? videoUrl;
  final String? videoPosterUrl;
  final String videoCaption;
  final PotulkyLetter letter;
  final ReflectionPart catechesis;
  final String catechesisText;
  final ReflectionPart oratio;
  final String fixedPrayer;
  final String openPrompt;
  final String? oratioAudioUrl;
  final ReflectionPart actio;
  final String actioQuestion;
  final String actioDeed;
  final String parentTextRef;
  final String parentMeditatio;
  final String parentOratio;
  final String parentActio;
  final String parentNote;
  final String doneSummary;
  final String doneFarewell;

  const PotulkyDay({
    required this.seriesName,
    required this.verse,
    required this.verseRef,
    required this.charCount,
    required this.introVideoUrl,
    required this.dayNumber,
    required this.slug,
    required this.name,
    required this.theme,
    required this.bibleRef,
    required this.illustrationUrl,
    required this.nextDayNumber,
    required this.nextName,
    required this.nextTheme,
    required this.welcomeText,
    required this.welcomeAudioUrl,
    required this.activity,
    required this.unlockText,
    required this.videoUrl,
    required this.videoPosterUrl,
    required this.videoCaption,
    required this.letter,
    required this.catechesis,
    required this.catechesisText,
    required this.oratio,
    required this.fixedPrayer,
    required this.openPrompt,
    required this.oratioAudioUrl,
    required this.actio,
    required this.actioQuestion,
    required this.actioDeed,
    required this.parentTextRef,
    required this.parentMeditatio,
    required this.parentOratio,
    required this.parentActio,
    required this.parentNote,
    required this.doneSummary,
    required this.doneFarewell,
  });

  /// Písmená tajnej vety bez medzier (v poradí zápisu, hebrejčina sprava).
  List<String> get verseLetters => [
    for (final r in verse.replaceAll(RegExp(r'\s'), '').runes)
      String.fromCharCode(r),
  ];

  factory PotulkyDay.fromJson(Map<String, dynamic> j) {
    final series = _m(j['series']);
    final next = _m(j['next']);
    final welcome = _m(j['welcome']);
    final video = _m(j['video']);
    final letter = _m(j['letter']);
    final refl = _m(j['reflection']);
    final cat = _m(refl['catechesis']);
    final ora = _m(refl['oratio']);
    final act = _m(refl['actio']);
    final parent = _m(j['parent_lectio']);
    final done = _m(j['done']);
    return PotulkyDay(
      seriesName: _s(series['name']),
      verse: _s(series['verse']),
      verseRef: _s(series['verse_ref']),
      charCount: _i(series['char_count'], 27),
      introVideoUrl: _sn(series['intro_video_url']),
      dayNumber: _i(j['day_number'], 1),
      slug: _s(j['slug']),
      name: _s(j['name']),
      theme: _s(j['theme']),
      bibleRef: _s(j['bible_ref']),
      illustrationUrl: _sn(j['illustration_url']),
      nextDayNumber: _i(next['day_number']),
      nextName: _s(next['name']),
      nextTheme: _s(next['theme']),
      welcomeText: _s(welcome['text']),
      welcomeAudioUrl: _sn(welcome['audio_url']),
      activity: WordsearchConfig.fromJson(_m(j['activity'])),
      unlockText: _s(j['unlock_text']),
      videoUrl: _sn(video['url']),
      videoPosterUrl: _sn(video['poster_url']),
      videoCaption: _s(video['caption']),
      letter: PotulkyLetter(
        char: _s(letter['char']),
        name: _s(letter['name']),
        sound: _s(letter['sound']),
        position: _i(letter['position'], 1),
        funfact: _s(letter['funfact']),
        positionText: _s(letter['position_text']),
      ),
      catechesis: ReflectionPart(
        _s(cat['title']),
        _s(cat['video_label']),
        _sn(cat['video_url']),
      ),
      catechesisText: _s(cat['text']),
      oratio: ReflectionPart(
        _s(ora['title']),
        _s(ora['video_label']),
        _sn(ora['video_url']),
      ),
      fixedPrayer: _s(ora['fixed_prayer']),
      openPrompt: _s(ora['open_prompt']),
      oratioAudioUrl: _sn(ora['audio_url']),
      actio: ReflectionPart(
        _s(act['title']),
        _s(act['video_label']),
        _sn(act['video_url']),
      ),
      actioQuestion: _s(act['question']),
      actioDeed: _s(act['deed']),
      parentTextRef: _s(parent['text_ref']),
      parentMeditatio: _s(parent['meditatio']),
      parentOratio: _s(parent['oratio']),
      parentActio: _s(parent['actio']),
      parentNote: _s(parent['note']),
      doneSummary: _s(done['summary']),
      doneFarewell: _s(done['farewell']),
    );
  }
}
