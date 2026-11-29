import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../services/media_player_bus.dart';
import '../shared/audio_constants.dart';
import '../utils/app_logger.dart';
import 'bible_repository.dart';
import 'widgets/bible_book_picker.dart';

String bibleAudioId(String t, String book, int chapter) => 'bible:$t:$book:$chapter';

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
    if (s != ProcessingState.completed || !autoContinue) return;
    appLogger.d('🎧 BibleAudioQueue: dohrané ${_bus.currentId} → ďalšia kapitola');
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
