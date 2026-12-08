import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/media_player_bus.dart';
import '../shared/audio_constants.dart';
import '../utils/app_logger.dart';
import 'bible_models.dart';
import 'bible_repository.dart';
import 'widgets/bible_book_picker.dart';

String bibleAudioId(String t, String book, int chapter) =>
    'bible:$t:$book:$chapter';

/// Počúvanie Biblie po kapitolách — žije počas celého behu appky, nie len
/// v čítačke (Dušan 29. 11. 2026: „pustím kapitolu, odídem — má pokračovať
/// ďalšou, kým nedám stop“).
///
///  • po dohraní kapitoly pustí ďalšiu (ak má audio a [autoContinue] platí),
///    aj keď je čítačka zavretá alebo je appka na pozadí,
///  • drží časy veršov (zvýraznenie čítaného verša v čítačke),
///  • [stop] = koniec počúvania (✕ v čítačke aj na karte na home).
///
/// Čítačka, ak je otvorená, len posunie stránku za audiom (počúva [MediaPlayerBus]).
class BibleAudioQueue extends ChangeNotifier {
  BibleAudioQueue._() {
    _bus.processingStateStream.listen(_onState);
    // Pauza (aj zo zamknutej obrazovky) → zapamätaj miesto v kapitole.
    _bus.playingStream.listen((playing) {
      if (!playing) _rememberPosition();
    });
    SharedPreferences.getInstance().then((p) {
      for (final s in p.getStringList(_kResumes) ?? const <String>[]) {
        final raw = s.split('|');
        if (raw.length == 2) _resumes[raw[0]] = int.tryParse(raw[1]) ?? 0;
      }
      // Staršia verzia mala jediný záznam.
      final old = p.getString(_kResumeOld)?.split('|');
      if (old != null && old.length == 2) {
        _resumes.putIfAbsent(old[0], () => int.tryParse(old[1]) ?? 0);
        p.remove(_kResumeOld);
        _persistResumes();
      }
      notifyListeners();
    });
  }
  static final BibleAudioQueue instance = BibleAudioQueue._();

  final _bus = MediaPlayerBus.instance;
  final _repo = BibleRepository.instance;

  /// Po dohraní pokračovať ďalšou kapitolou (zapína [playChapter], vypína [stop]).
  bool autoContinue = false;

  /// Práve sa načítava ďalšia kapitola — home medzitým nechá kartu Biblie
  /// (inak by na chvíľu bliklo lectio).
  bool get advancing => _advancing;
  bool _advancing = false;

  final Map<String, List<(int, double)>> verseTimes = {};

  // ── Pokračovať v počúvaní (Dušan 29. 11.) ─────────────────────────────────
  // Kde sa počúvanie zastavilo (✕ / pauza): kapitola + čas. Pri ďalšom
  // spustení tej istej kapitoly sa pokračuje odtiaľ, nie od začiatku.
  // Od 8. 12. 2026 pre viac kapitol naraz (zoznam „Naposledy“ — paralelne
  // SZ, NZ, žalmy…); najnovšie posledné, najviac [_resumeMax].
  static const _kResumes = 'bible_audio_resumes';
  static const _kResumeOld = 'bible_audio_resume';
  static const _resumeMax = 10;
  final Map<String, int> _resumes = {};

  /// Miesto, odkiaľ pokračovať v kapitole [id] (null = od začiatku).
  Duration? resumePositionFor(String id) {
    final ms = _resumes[id];
    if (ms == null || ms < 5000) return null;
    return Duration(milliseconds: ms);
  }

  void _persistResumes() {
    final list = [for (final e in _resumes.entries) '${e.key}|${e.value}'];
    SharedPreferences.getInstance().then(
      (p) => p.setStringList(_kResumes, list),
    );
  }

  void _rememberPosition() {
    final id = _bus.currentId;
    if (id == null || !id.startsWith('bible:')) return;
    if (_bus.playerState.processingState == ProcessingState.completed) return;
    final ms = _bus.position.inMilliseconds;
    if (ms < 5000) return; // začiatok kapitoly / práve načítaná ďalšia
    _resumes.remove(id); // presun na koniec = najnovšie
    _resumes[id] = ms;
    while (_resumes.length > _resumeMax) {
      _resumes.remove(_resumes.keys.first);
    }
    _persistResumes();
    notifyListeners(); // zoznam „Naposledy“ ukazuje čas
  }

  String title(String book, int chapter) =>
      '${_repo.meta?.book(book)?.name ?? book} ${bibleChapterLabel(chapter)}';

  /// Spustí kapitolu (URL už overená v čítačke) a zapne pokračovanie.
  Future<void> playChapter({
    required String t,
    required String book,
    required int chapter,
    required BibleAudioResult res,
    Duration start = Duration.zero,
  }) async {
    final id = bibleAudioId(t, book, chapter);
    autoContinue = true;
    // „Pokračovať v čítaní“ ide s audiom — aj keď kapitoly pribúdajú pri
    // zamknutej obrazovke a čítačka je zavretá.
    _repo.saveLastPlace(BiblePlace(t, book, chapter));
    if (res.verses.isNotEmpty) verseTimes[id] = res.verses;
    await _bus.play(
      id: id,
      url: res.url!,
      title: title(book, chapter),
      // Bez obrázka iPhone na zamknutej obrazovke ukáže prázdnu ikonu.
      artUri: AudioConstants.defaultArtworkUrl,
      contentType: 'bible',
      contentId: '$t/$book/$chapter',
      language: 'sk',
      start: start,
    );
  }

  /// Koniec počúvania — zastaví audio, home vráti kartu lectia.
  Future<void> stop() async {
    appLogger.d('🎧 BibleAudioQueue.stop (✕) ${_bus.currentId}');
    _rememberPosition();
    autoContinue = false;
    _setAdvancing(false);
    await _bus.stop();
  }

  void _setAdvancing(bool v) {
    if (_advancing == v) return;
    _advancing = v;
    notifyListeners();
  }

  Future<void> _onState(ProcessingState s) async {
    if (s != ProcessingState.completed) return;
    // Dohraná kapitola → miesto na pokračovanie už neplatí.
    if (_resumes.remove(_bus.currentId) != null) _persistResumes();
    if (!autoContinue) return;
    appLogger.d(
      '🎧 BibleAudioQueue: dohrané ${_bus.currentId} → ďalšia kapitola',
    );
    final id = _bus.currentId;
    if (id == null || !id.startsWith('bible:')) return;
    final parts = id.split(':');
    if (parts.length < 4) return;
    final t = parts[1];
    final pages = _repo.flatChapters(t);
    final i = pages.indexOf((parts[2], int.tryParse(parts[3]) ?? -1));
    if (i < 0 || i + 1 >= pages.length) {
      autoContinue = false;
      return;
    }
    final (nb, nc) = pages[i + 1];
    if (!(_repo.meta?.translation(t)?.hasAudio(nb, nc) ?? false)) {
      autoContinue = false; // ďalšia kapitola ešte nemá audio → koniec
      return;
    }
    _setAdvancing(true);
    try {
      final res = await _repo.audioUrl(t, nb, nc);
      // Medzitým stop alebo iné médium (lectio) → nepokračovať.
      if (!autoContinue || _bus.currentId != id) return;
      if (res.status != BibleAudioStatus.ok) {
        autoContinue = false;
        return;
      }
      await playChapter(t: t, book: nb, chapter: nc, res: res);
    } catch (e) {
      appLogger.w('BibleAudioQueue: ďalšia kapitola zlyhala: $e');
      autoContinue = false;
    } finally {
      _setAdvancing(false);
    }
  }
}
