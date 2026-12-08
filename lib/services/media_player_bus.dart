import 'dart:async';
import 'audio_exclusive.dart';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../utils/app_logger.dart';
import 'audio_download_service.dart';
import 'lectio_audio_player.dart';
import 'app_activity_service.dart';
import 'umami_analytics_service.dart';
import '../shared/audio_constants.dart';

/// Jednotná audio zbernica pre v2 (denný podcast aj jednotlivé kroky lectio).
///
/// Používa JEDINÚ povolenú inštanciu [AudioPlayer] (zo singletonu
/// [LectioAudioPlayer]) — `just_audio_background` dovolí len jeden background
/// player, takže vlastné playery by spôsobili pád
/// ("supports only a single player instance"). Zdieľaním tej istej inštancie
/// to obídeme a zároveň sa NEaktivuje starý mini-player (ten reaguje len na
/// playlist `currentTrackKey`, ktorý priamym setAudioSource nenastavujeme).
class MediaPlayerBus extends ChangeNotifier {
  MediaPlayerBus._() {
    // Umami audio_heartbeat_2m — štart/stop podľa stavu prehrávania.
    _player.playingStream.listen((playing) {
      if (playing) {
        _beginSession();
        _startHeartbeat();
      } else {
        _stopHeartbeat();
      }
    });
    // Najďalej dosiahnutá pozícia v relácii (pre `percent` v audio_finish).
    _player.positionStream.listen((p) {
      final s = _session;
      if (s != null && p > s.furthest) s.furthest = p;
    });
    // Dohrané = koniec relácie. Posledný úsek pripísať ešte pred ukončením
    // (stav už je completed, bežné pripisovanie by ho preskočilo).
    _player.processingStateStream.listen((state) {
      if (state == ProcessingState.completed) {
        _finishedId = _currentId;
        _creditListening(force: true);
        _endSession();
        _resetAfterCompleted();
      }
    });
  }
  static final MediaPlayerBus instance = MediaPlayerBus._();

  /// Po dohraní vráti prehrávač na začiatok a do pauzy (11.2.7, Dušan 17. 11.:
  /// „keď skončí, nevráti na začiatok a potom neviem pustiť krok“).
  /// just_audio necháva po dohraní `playing=true` — ďalší `toggle` iného kroku
  /// to bral ako „hrá“ a namiesto spustenia pauzol. Pauza ide hneď (pred
  /// prípadným automatickým pustením ďalšej kapitoly v inom listeneri),
  /// seek len ak sa médium medzitým nezmenilo.
  Future<void> _resetAfterCompleted() async {
    final id = _currentId;
    try {
      await _player.pause();
      if (_currentId == id &&
          _player.processingState == ProcessingState.completed) {
        await _player.seek(Duration.zero, index: 0);
      }
    } catch (e) {
      appLogger.w('MediaPlayerBus: reset po dohraní zlyhal: $e');
    }
    notifyListeners();
  }

  AudioPlayer get _player => LectioAudioPlayer().player;

  String? _currentId;
  String? get currentId => _currentId;
  bool isCurrent(String id) => _currentId == id;

  /// Aktuálne médium dohralo (po dohraní je v pauze na začiatku — bez tohto
  /// príznaku by sa nedalo odlíšiť od pauzy používateľom). Home podľa neho
  /// vráti kartu lectia namiesto karty Biblie (Dušan 29. 11. 2026).
  String? _finishedId;
  bool get currentFinished => _currentId != null && _finishedId == _currentId;

  void _clearFinished() {
    if (_finishedId == null) return;
    _finishedId = null;
    notifyListeners();
  }

  /// Identifikátor obsahu aktuálneho média (pre Lectio = deň „yyyy-MM-dd").
  /// Slúži na zistenie, či hrá audio z iného dňa.
  String? get currentContentId => _contentId;

  // Analytics metadáta aktuálneho média.
  String? _contentType;
  String? _contentId;
  String _language = 'sk';
  Timer? _heartbeatTimer;

  bool get isPlaying => _player.playing;
  Duration get position => _player.position;
  Duration? get duration => _player.duration;

  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<bool> get playingStream => _player.playingStream;

  /// Kombinovaný stav (playing + processingState) — UI z neho vie, že po
  /// dohraní má ukázať ▶ (just_audio necháva `playing=true` aj po completed).
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;
  PlayerState get playerState => _player.playerState;
  Stream<ProcessingState> get processingStateStream =>
      _player.processingStateStream;

  Future<void> _setSource({
    required String id,
    required String url,
    required String title,
    String? artUri,
    String? contentType,
    String? contentId,
    String? language,
  }) async {
    // Len skutočná adresa (http/https) alebo lokálny súbor. 29. 11. na Pixeli:
    // karta Biblie poslala náhradnú URL 'cached' pre médium, ktoré už medzitým
    // nebolo aktuálne → prehrávač sa pokúsil načítať „cached“ a ostal rozbitý.
    final uri = Uri.tryParse(url);
    final validUrl = uri != null &&
        ((uri.hasScheme && uri.host.isNotEmpty) || url.startsWith('/') || uri.scheme == 'file');
    if (!validUrl) {
      throw ArgumentError('MediaPlayerBus: neplatná URL média „$url“ (id $id)');
    }
    _endSession(); // iné médium = koniec predošlej relácie
    _currentId = id;
    _contentType = contentType;
    _contentId = contentId;
    if (language != null) _language = language;
    // Ak je audio stiahnuté offline, prehraj lokálny súbor.
    await AudioDownloadService.instance.initialize();
    // Lokálny súbor: stiahnutý cez AudioDownloadService (lectio), alebo
    // priamo cesta (stiahnutá kniha Biblie, 11.3.1).
    final localPath = AudioDownloadService.instance.getLocalPath(url) ??
        (url.startsWith('/') ? url : (uri.scheme == 'file' ? uri.toFilePath() : null));
    // Zmenši artwork pre media notifikáciu (nenačítavaj plné rozlíšenie do
    // pamäte — Google Play upozornenie na loadArtBitmap).
    final sizedArt = AudioConstants.sizedArtwork(artUri);
    final tag = MediaItem(
      id: id,
      title: title,
      artist: 'Lectio Divina',
      artUri: sizedArt != null ? Uri.tryParse(sizedArt) : null,
    );
    // Offline súbor → lokálne; inak stream s diskovou cache (LockCaching) —
    // seek a opakované prehratie sú potom okamžité.
    _streamUri = localPath == null ? Uri.parse(url) : null;
    _streamTag = tag;
    _direct = false;
    // Výhradný slot natívneho playera (just_audio_background = 1 naraz).
    await AudioExclusive.acquire(_player);
    if (localPath != null) {
      await _player.setAudioSource(AudioSource.uri(Uri.file(localPath), tag: tag));
    } else if (_proxyBroken) {
      await _setDirect();
    } else {
      try {
        // ignore: experimental_member_use  (LockCaching je stabilný napriek @experimental)
        await _player.setAudioSource(LockCachingAudioSource(Uri.parse(url), tag: tag));
      } catch (e) {
        // Proxy just_audio (127.0.0.1) po dlhom pozadí na iPhone nežije.
        appLogger.w('🎧 MediaPlayerBus: cache zdroj zlyhal ($e) → priamy stream');
        _proxyBroken = true;
        await _setDirect();
      }
    }
    notifyListeners();
  }

  // ── Zaseknuté prehrávanie (iPhone 7. 12. 2026) ───────────────────────────
  // Ráno lectio, po hodinách na pozadí Biblia: ikona ⏸, ale ticho, pomohol
  // až reštart appky. LockCachingAudioSource ide cez lokálny HTTP proxy
  // just_audio (127.0.0.1); iOS po dlhom uspatí zavrie jeho socket, proxy
  // o tom nevie (`_running` ostane true) a prehrávač čaká na dáta navždy.
  // Strážca: ak po play() do [_stallTimeout] nepribudne pozícia a stav je
  // loading/buffering, prepne na priamy stream (bez proxy) od tej istej
  // pozície. Proxy sa potom do reštartu appky nepoužíva.
  static const _stallTimeout = Duration(seconds: 8);
  bool _proxyBroken = false;
  bool _direct = false;
  Uri? _streamUri;
  MediaItem? _streamTag;
  int _watchGen = 0;

  Future<void> _setDirect({Duration? at}) async {
    final uri = _streamUri;
    if (uri == null) return;
    _direct = true;
    await _player.setAudioSource(
      AudioSource.uri(uri, tag: _streamTag),
      initialPosition: at,
    );
  }

  void _watchStall() {
    if (_streamUri == null || _direct) return;
    final gen = ++_watchGen;
    final id = _currentId;
    final from = _player.position;
    Future<void>.delayed(_stallTimeout, () async {
      if (gen != _watchGen || id != _currentId || _direct) return;
      final st = _player.processingState;
      if (!isStalledForTest(
        playing: _player.playing,
        state: st,
        from: from,
        now: _player.position,
      )) {
        return;
      }
      appLogger.w('🎧 MediaPlayerBus: zaseknuté ($st, ${_player.position}) → priamy stream $id');
      UmamiAnalyticsService().trackEvent(
        'audio_stall_recovered',
        eventData: {'type': _contentType ?? '-'},
      );
      _proxyBroken = true;
      try {
        await _setDirect(at: from);
        if (id == _currentId) {
          unawaited(_player.play().catchError(
            (Object e) => appLogger.e('❌ MediaPlayerBus: obnova po zaseknutí: $e'),
          ));
        }
      } catch (e) {
        appLogger.e('❌ MediaPlayerBus: priamy stream zlyhal: $e');
      }
    });
  }

  /// Pre testy: rozhodnutie strážcu bez prehrávača.
  @visibleForTesting
  static bool isStalledForTest({
    required bool playing,
    required ProcessingState state,
    required Duration from,
    required Duration now,
  }) =>
      playing &&
      (state == ProcessingState.loading || state == ProcessingState.buffering) &&
      now <= from + const Duration(milliseconds: 500);

  /// Spustí / pozastaví médium s daným [id]. Pri zmene [id] načíta nový zdroj.
  /// [contentType]/[contentId]/[language] sa použijú pre Umami eventy.
  Future<void> toggle({
    required String id,
    required String url,
    String title = 'Lectio Divina',
    String? artUri,
    String? contentType,
    String? contentId,
    String? language,
  }) async {
    if (url.isEmpty) return;
    try {
      // Iné médium (napr. krok po dohratom celom lectiu) = vždy spustiť.
      // Predtým rozhodoval len `playing`, ktoré po dohraní ostáva true →
      // nový krok sa namiesto spustenia pauzol.
      final switched = _currentId != id;
      if (switched) {
        await _setSource(
          id: id,
          url: url,
          title: title,
          artUri: artUri,
          contentType: contentType,
          contentId: contentId,
          language: language,
        );
      }
      appLogger.d(
        '🎧 toggle id=$id switched=$switched playing=${_player.playing} '
        'state=${_player.processingState}',
      );
      if (!switched &&
          _player.playing &&
          _player.processingState != ProcessingState.completed) {
        // Bez čakania na natívnu odpoveď — ďalšie ťuknutie nesmie visieť
        // na nedokončenej pauze (iPhone 29. 11.: pauza až na 3.–4. ťuknutie).
        await _player.pause().timeout(
          const Duration(seconds: 3),
          onTimeout: () => appLogger.w('🎧 toggle: pauza nevrátila do 3 s'),
        );
      } else {
        await AudioExclusive.acquire(_player);
        // Po dohraní začni odznova — play() na konci by nič neurobil.
        if (_player.processingState == ProcessingState.completed) {
          await _player.seek(Duration.zero);
        }
        _clearFinished();
        // Pri prepnutí média počas hrania `playing` nezmení stav → relácia
        // by sa nezačala. Pred play() (jeho Future končí až pri zastavení).
        _beginSession();
        _watchStall();
        await _player.play();
      }
    } catch (e) {
      appLogger.e('❌ MediaPlayerBus: $e');
    }
  }

  /// Pauza / pokračovanie toho, čo práve hrá — bez id a URL (karta Biblie na
  /// home, lišta čítačky). Nič nenačítava, takže sa nedá „prepnúť“ na iné
  /// médium so zlou adresou.
  Future<void> togglePlayPause() async {
    if (_currentId == null) return;
    try {
      if (_player.playing &&
          _player.processingState != ProcessingState.completed) {
        await _player.pause().timeout(
          const Duration(seconds: 3),
          onTimeout: () => appLogger.w('🎧 togglePlayPause: pauza nevrátila do 3 s'),
        );
      } else {
        await AudioExclusive.acquire(_player);
        _clearFinished();
        if (_player.processingState == ProcessingState.completed) {
          await _player.seek(Duration.zero);
        }
        _beginSession();
        _watchStall();
        unawaited(_player.play().catchError(
          (Object e) => appLogger.e('❌ MediaPlayerBus.togglePlayPause: $e'),
        ));
      }
    } catch (e) {
      appLogger.e('❌ MediaPlayerBus.togglePlayPause: $e');
    }
  }

  /// Vždy spustí (re-štartne) dané médium — pre kapitoly, dots, prev/next a
  /// automatické prehranie ďalšej kapitoly. [start] = od tejto pozície
  /// (Biblia: „Vypočuť“ od verša).
  Future<void> play({
    required String id,
    required String url,
    String title = 'Lectio Divina',
    String? artUri,
    String? contentType,
    String? contentId,
    String? language,
    Duration start = Duration.zero,
  }) async {
    if (url.isEmpty) return;
    try {
      if (_currentId != id) {
        await _setSource(
          id: id,
          url: url,
          title: title,
          artUri: artUri,
          contentType: contentType,
          contentId: contentId,
          language: language,
        );
        if (start > Duration.zero) await _player.seek(start);
      } else {
        await _player.seek(start);
      }
      await AudioExclusive.acquire(_player);
      _clearFinished();
      _beginSession();
      _watchStall();
      // Bez await: Future z just_audio play() skončí až pri pauze/stope, takže
      // volajúci (fronta kapitol Biblie) by visel celé prehrávanie.
      unawaited(_player.play().catchError(
        (Object e) => appLogger.e('❌ MediaPlayerBus.play: $e'),
      ));
    } catch (e) {
      appLogger.e('❌ MediaPlayerBus.play: $e');
    }
  }

  Future<void> seek(Duration position) async => _player.seek(position);

  /// Zastaví prehrávanie a zruší aktuálne médium. Ďalšie `toggle`/`play`
  /// (aj rovnaké id) tak začne od začiatku — používa sa pri prepnutí dňa v Lectio
  /// a pri ✕ (Biblia).
  ///
  /// Stav sa zruší HNEĎ a až potom sa čaká na natívnu pauzu (s limitom):
  /// 29. 11. na iPhone ✕ na karte Biblie nereagovalo — keď `pause()` nevráti,
  /// médium ostalo „aktuálne“ a karta nezmizla.
  Future<void> stop() async {
    _endSession();
    _currentId = null;
    _contentId = null;
    _finishedId = null;
    // Notifikácia v mikroúlohe: stop() volajú aj dispose() obrazoviek
    // (ruženec, adorácia, krížová cesta, Potulky) — synchrónne
    // notifyListeners počas odpájania stromu = „markNeedsBuild() called when
    // widget tree was locked“. Mikroúloha beží hneď po aktuálnom snímku.
    scheduleMicrotask(notifyListeners);
    try {
      await _player.pause().timeout(const Duration(seconds: 3));
    } catch (e) {
      appLogger.w('🎧 MediaPlayerBus.stop: pauza nevrátila: $e');
    }
  }

  // ── Umami audio_heartbeat_2m (každé 2 min počas prehrávania) ─────────────
  // Časovač tiká po 30 s kvôli _creditListening (strop 60 s na úsek), do
  // Umami ide len každý 4. tik a s minimom vlastností: Umami účtuje každú
  // vlastnosť ako ďalšiu udalosť — 30-s heartbeat so 4 vlastnosťami tvoril
  // ~2,3 mil. z 2,44 mil. účtovaných udalostí za 9–10/2026. Presný čas
  // počúvania nesie audio_finish (`seconds`); heartbeat je záloha pre
  // relácie, ktoré skončia zabitím appky.
  int _heartbeatTicks = 0;

  void _startHeartbeat() {
    if (_heartbeatTimer != null) return;
    _listenMark = DateTime.now();
    _heartbeatTicks = 0;
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _creditListening();
      if (_contentType == null) return;
      if (++_heartbeatTicks % 4 != 0) return;
      UmamiAnalyticsService().trackEvent(
        'audio_heartbeat_2m',
        eventData: {'language': _language},
      );
    });
  }

  void _stopHeartbeat() {
    _creditListening();
    _listenMark = null;
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
  }

  // ── Čas počúvania (11.2.5) → AppActivityService, oddelene od popredia ──────
  DateTime? _listenMark;

  /// Pripíše čas od poslednej značky. just_audio necháva `playing=true` aj po
  /// dohraní, preto sa ráta len stav ready/buffering; strop 60 s na jeden úsek
  /// (časovač mohol byť uspatý).
  void _creditListening({bool force = false}) {
    final mark = _listenMark;
    final now = DateTime.now();
    _listenMark = now;
    if (mark == null) return;
    final state = _player.processingState;
    if (!force &&
        state != ProcessingState.ready &&
        state != ProcessingState.buffering) {
      return;
    }
    final seconds = now.difference(mark).inSeconds.clamp(0, 60);
    AppActivityService.instance.addListenSeconds(
      seconds,
      lectio: _contentType == 'lectio' || _contentType == 'podcast',
    );
    _session?.listened += seconds;
  }

  // ── Umami audio_start / audio_finish (11.2.5) ──────────────────────────────
  // Relácia = jedno médium od prvého spustenia po dohranie, prepnutie na iné
  // médium, stop() alebo odchod z appky s pozastaveným audiom. Pauza reláciu
  // nekončí (človek pokračuje). Meria sa PERCENTO (najďalej dosiahnutá
  // pozícia), nie „dokončené áno/nie“: dĺžka závisí od variantu (dlhé s hudbou,
  // krátke) a kto prestane po Actio, modlitbu dokončil (Dušan 25. 9.).
  _ListenSession? _session;

  void _beginSession() {
    final id = _currentId;
    if (_session != null || id == null) return;
    final session = _ListenSession(
      variant: _variantOf(id, _contentType),
      contentType: _contentType ?? 'other',
      language: _language,
    );
    _session = session;
    UmamiAnalyticsService().trackEvent(
      'audio_start',
      eventData: {
        'variant': session.variant,
        'content_type': session.contentType,
        'language': session.language,
      },
    );
  }

  void _endSession() {
    final s = _session;
    _session = null;
    if (s == null) return;
    final total = _player.duration?.inSeconds ?? 0;
    final percent = total > 0
        ? (s.furthest.inSeconds * 100 / total).round().clamp(0, 100)
        : null;
    UmamiAnalyticsService().trackEvent(
      'audio_finish',
      eventData: {
        'variant': s.variant,
        'content_type': s.contentType,
        'language': s.language,
        'seconds': s.listened,
        'total_seconds': total,
        'percent': ?percent,
      },
    );
    // 11.3.1: koniec počúvania → hneď poslať denné súčty (aj pri zamknutom
    // telefóne), inak by čas prišiel až pri ďalšom otvorení appky. Sekunda
    // počkania, kým sa zapíše posledný úsek (_creditListening).
    if (s.listened > 0) {
      Future<void>.delayed(
        const Duration(seconds: 1),
        () => AppActivityService.instance.flushUsage(force: true),
      );
    }
  }

  /// Appka odchádza do pozadia: ak audio nehrá (pauza / dohrané), relácia
  /// končí — inak by sa pri zatvorení appky stratila. Hrajúce audio na
  /// pozadí reláciu nekončí.
  void endSessionIfIdle() {
    if (_player.playing &&
        _player.processingState != ProcessingState.completed) {
      return;
    }
    _endSession();
  }

  /// Variant pre analytiku: `lectio_audio_<id>_<long|short>` → long/short,
  /// `podcast_<id>` → podcast, audio jedného kroku lectia (`*_audio`) → step,
  /// inak typ obsahu (rosary, news, …).
  @visibleForTesting
  static String variantOfForTest(String id) => _variantOf(id, null);

  static String _variantOf(String id, String? contentType) {
    // lectio_audio_<id>_<variant>; variant môže mať podčiarnik (long_1v).
    final combined = RegExp(r'^lectio_audio_[^_]+_(.+)$').firstMatch(id);
    if (combined != null) return combined.group(1)!;
    if (id.startsWith('podcast_')) return 'podcast';
    if (contentType == 'lectio' && id.endsWith('_audio')) return 'step';
    return contentType ?? 'other';
  }
}

class _ListenSession {
  _ListenSession({
    required this.variant,
    required this.contentType,
    required this.language,
  });
  final String variant;
  final String contentType;
  final String language;
  int listened = 0;
  Duration furthest = Duration.zero;
}
