import '../services/lectio_audio_mode.dart';
import '../services/app_activity_service.dart';
import 'dart:math';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'dart:async';


import '../bible/bible_text.dart';
import '../bible/screens/bible_reader_screen.dart';
import '../models/podcast_episode.dart';
import '../services/audio_download_service.dart';
import '../services/connectivity_service.dart';
import '../services/lectio_admin_service.dart';
import '../services/lectio_cache_service.dart';
import '../services/lectio_data_service.dart';
import '../services/podcast_service.dart';
import '../services/supporter_service.dart';
import '../services/error_report_service.dart';
import '../widgets/error_report_sheet.dart';
import '../shared/app_spacing.dart';
import '../shared/date_limits_config.dart';
import '../utils/app_logger.dart';
import '../utils/route_observer.dart';
import '../utils/scripture_reference.dart';
import '../services/media_player_bus.dart';
import '../services/umami_analytics_service.dart';
import '../services/lectio_completion_service.dart';
import '../widgets/brand_loading.dart';
import '../widgets/home_v2/daily_podcast_card.dart';
import '../widgets/home_v2/home_v2_tokens.dart';
import '../widgets/lectio_v2/lectio_step_card.dart';
import '../widgets/share_image/share_image_sheet.dart';
import 'lectio_reader_screen.dart';
import 'note_detail_screen.dart';
import '../services/hero_image_service.dart';
import 'settings_screen.dart';
import '../shared/app_clock.dart';

/// Prémiový Lectio screen (v2) — popri pôvodnom [LectioScreen].
/// Hero → podcast → výber biblie → karty krokov (s per-step audiom) → poznámky.
class LectioScreen extends StatefulWidget {
  final DateTime? selectedDate;
  /// Z denného pushu (11.2.4): po načítaní dňa rovno spustí kombinované audio.
  final bool autoplay;
  final String? selectedLang;

  /// Z rýchlej akcie na ploche („Audio“) je zámer jasný → prehraj bez otázky.
  /// Z notifikácie sa najprv pýtame (nechcené ťuknutie).
  final bool askBeforeAutoplay;

  const LectioScreen({
    super.key,
    this.selectedDate,
    this.selectedLang,
    this.autoplay = false,
    this.askBeforeAutoplay = true,
  });

  @override
  State<LectioScreen> createState() => _LectioScreenState();
}

class _LectioScreenState extends State<LectioScreen> with RouteAware {
  // Obrázok hore — sady podľa obdobia zo servera, inak vstavané (11.3.1).
  late final ImageProvider _heroImage = HeroImageService.instance.pick();

  late DateTime _date = widget.selectedDate ?? AppClock.now();

  Map<String, dynamic>? _data;
  bool _loading = true;

  /// Poznámka dňa, ak si ju používateľ už uložil (záložka v hlavičke).
  Map<String, dynamic>? _savedNote;
  bool _savingWord = false;

  String _selectedBible = 'biblia_1';

  /// Režim prehrávania Lectio audia (Nastavenia):
  /// 'long' = s hudbou (default), 'short' = bez hudby (viď LectioAudioMode).
  String _lectioAudioMode = 'long';

  /// Jeden hlas namiesto muža + ženy (Nastavenia, 11.3; default nie).
  bool _oneVoice = false;

  PodcastEpisode? _episode;

  final PageController _pageController = PageController();
  int _currentPage = 0;

  /// Textové kroky pre fullscreen čítačku (Biblia + Lectio…Actio), bez poznámok.
  List<LectioReaderStep> _readerSteps = [];

  /// Offline sťahovanie: 7 dní pre všetkých; podporovateľ si môže v Nastaveniach
  /// zvoliť 14 (bonus navyše, default ostáva 7). Dušan 23. 9.: 30 dní je na
  /// obsah veľa a zaberá priveľa miesta v telefóne → 14.
  static const int _offlineDaysMax = 14;
  int _offlineDaysPref = 7;
  int get _offlineDays =>
      (_isSupporter && _offlineDaysPref == 14) ? 14 : 7;
  bool _isDownloading = false;
  double _downloadProgress = 0;
  bool _isDownloaded = false;

  bool _loaded = false;
  bool _isAdmin = false;
  bool _isSupporter = false;
  bool _autoplayDone = false;

  // Posledný známy jazyk — async metódy (_load…) ho čítajú aj po zatvorení
  // obrazovky, keď `context` už neexistuje (Null check v State.context).
  String? _lastLocale;
  String get _locale {
    if (mounted) {
      _lastLocale = widget.selectedLang ?? context.locale.languageCode;
    }
    return _lastLocale ?? widget.selectedLang ?? 'sk';
  }

  @override
  void dispose() {
    AppActivityService.instance.setLectioVisible(false);
    appRouteObserver.unsubscribe(this);
    WakelockPlus.disable();
    _pageController.dispose();
    super.dispose();
  }

  /// Z denného pushu: spusti kombinované audio dňa (rovnaké id/URL ako
  /// DailyPodcastCard, aby karta ukazovala stav prehrávania).
  void _maybeAutoplay(Map<String, dynamic> data) {
    if (!widget.autoplay || _autoplayDone) return;
    final episode = _audioEpisode(data);
    if (episode == null) return;
    _autoplayDone = true;
    final (:url, :variant) = episode.resolveAudio(_lectioAudioMode, oneVoice: _oneVoice);
    if (url.isEmpty) return;
    final mediaId = variant == 'podcast' ? 'podcast_${episode.id}' : 'lectio_audio_${episode.id}_$variant';
    final bus = MediaPlayerBus.instance;
    if (bus.isCurrent(mediaId) && bus.isPlaying) return;
    // Dušan (22. 9.): nechcené ťuknutie na notifikáciu by zbytočne spustilo
    // audio → najprv krátka otázka, audio až po „Prehrať“.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (widget.askBeforeAutoplay) {
        final play = await _askAutoplay();
        UmamiAnalyticsService().trackEvent(
          'autoplay_prompt',
          eventData: {'action': play == true ? 'play' : play == false ? 'skip' : 'dismiss'},
        );
        if (play != true || !mounted) return;
      }
      bus.toggle(
        id: mediaId,
        url: url,
        title: episode.title ?? tr('daily_lectio_audio'),
        artUri: episode.coverImageUrl ?? PodcastService.channelCover(episode.lang),
        contentType: variant == 'podcast' ? 'podcast' : 'lectio',
        contentId: episode.publishDate ?? episode.id,
        language: episode.lang,
      );
    });
  }

  /// Krátky sheet „Prehrať dnešné lectio?“ — true = prehrať, false = nie,
  /// null = zavreté potiahnutím.
  Future<bool?> _askAutoplay() {
    return showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return SafeArea(
          child: Container(
            margin: const EdgeInsets.all(AppSpacing.md),
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: HomeV2.card(ctx),
              borderRadius: BorderRadius.circular(HomeV2.radius),
              boxShadow: HomeV2.softShadowSm(ctx),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.headphones_rounded, color: theme.colorScheme.primary),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        tr('lectio_autoplay_title'),
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(tr('lectio_autoplay_body'), style: theme.textTheme.bodyMedium?.copyWith(height: 1.4)),
                const SizedBox(height: AppSpacing.lg),
                FilledButton.icon(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(tr('lectio_autoplay_play')),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: Text(tr('lectio_autoplay_skip')),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) appRouteObserver.subscribe(this, route);
    if (!_loaded) {
      _loaded = true;
      // 11.3.1: čas čítania lectia (vrátane čítačky na celú obrazovku nad ním)
      AppActivityService.instance.setLectioVisible(true);
      _load();
      _checkAdmin();
      _loadSupporter();
      // Hodnotenie a výzva na podporu už nie sú „pri otvorení“ — idú až po
      // dokončení lectia cez LectioCompletionService (11.2.4).
    }
  }

  /// Návrat na túto obrazovku (napr. z Nastavení) — obnov nastavenia, ktoré sa
  /// mohli zmeniť (režim Lectio audia, výber biblie). Bez nového sieťového loadu.
  @override
  void didPopNext() {
    _refreshSettings();
  }

  Future<void> _refreshSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final mode = LectioAudioMode.normalize(prefs.getString(LectioAudioMode.prefKey));
    final oneVoice = LectioAudioMode.normalizeVoice(prefs.getString(LectioAudioMode.voicePrefKey)) == LectioAudioMode.one;
    final bible = prefs.getString('selectedBible');
    if (!mounted) return;
    setState(() {
      _lectioAudioMode = mode;
      _oneVoice = oneVoice;
      if (bible != null && bible.startsWith('biblia_')) _selectedBible = bible;
    });
  }

  Future<void> _checkAdmin() async {
    final admin = await LectioAdminService.instance.isAdmin();
    if (mounted && admin) setState(() => _isAdmin = admin);
  }

  /// Podporovateľ: širšie dátumové okno (60/14) a voľba offline 7/14 dní.
  Future<void> _loadSupporter() async {
    final prefs = await SharedPreferences.getInstance();
    final days = prefs.getInt('lectio_offline_days') == 14 ? 14 : 7;
    final supporter = await SupporterService.instance.isActiveSupporter();
    if (!mounted) return;
    if (supporter != _isSupporter || days != _offlineDaysPref) {
      setState(() {
        _isSupporter = supporter;
        _offlineDaysPref = days;
      });
    }
  }

  /// Nahlásiť chybu v kroku (preklep / gramatika / význam / zlé audio) →
  /// /api/report-error → admin „Správa chýb“ + push adminom.
  Future<void> _reportError(String stepKey, String stepTitle, String stepText) async {
    final data = _data;
    final input = await showErrorReportSheet(
      context,
      stepTitle: stepTitle,
      hasAudio: ((data?[stepKey] as String?) ?? '').isNotEmpty,
    );
    if (input == null || !mounted) return;
    final ok = await ErrorReportService.instance.submit(
      kind: input.kind,
      lang: _locale,
      stepKey: stepKey,
      stepName: stepTitle,
      lectioId: (data?['id'] as num?)?.toInt(),
      lectioDate: DateFormat('yyyy-MM-dd').format(_date),
      originalText: stepText.length > 1500 ? stepText.substring(0, 1500) : stepText,
      correctedText: input.corrected,
      notes: input.notes,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(tr(ok ? 'error_report.sent' : 'error_report.failed')),
        backgroundColor: ok ? Colors.green : Colors.red,
      ),
    );
  }

  /// Po uložení upraveného textu kroku — aktualizuj lokálne dáta + rebuild.
  void _onStepTextSaved(String textField, String newText) {
    if (_data != null) setState(() => _data![textField] = newText);
  }

  /// Po pregenerovaní audia kroku — aktualizuj URL + rebuild.
  void _onStepAudioRegenerated(String audioField, String newUrl) {
    if (_data == null) return;
    setState(() => _data![audioField] = newUrl);
    // Server pregeneroval aj jednohlasný variant (ak ho deň mal) — načítaj
    // novú URL, inak by karta v režime „jeden hlas“ hrala starý text.
    final oneVoiceField = '${audioField}_1v';
    final id = _data!['id'];
    if (!LectioAudioMode.oneVoiceSteps.contains(audioField) ||
        _data![oneVoiceField] == null || id == null) {
      return;
    }
    Supabase.instance.client
        .from('lectio_sources')
        .select(oneVoiceField)
        .eq('id', id)
        .maybeSingle()
        .then((row) {
      if (!mounted || row == null || _data == null) return;
      setState(() => _data![oneVoiceField] = row[oneVoiceField]);
    }).catchError((Object e) {
      appLogger.d('🎧 Jednohlas po pregenerovaní sa nenačítal: $e');
    });
  }

  /// Admin: pregeneruje CELÉ audio dňa — podcast epizódu + dlhé/krátke
  /// kombinované audio (`/api/podcast/generate`). Spustiť po úprave krokov.
  bool _regeneratingFullAudio = false;
  Future<void> _regenerateFullAudio() async {
    if (_regeneratingFullAudio) return;
    final sourceId = (_data?['id'] as num?)?.toInt();
    if (sourceId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pre tento deň nie je lectio v databáze.')),
      );
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pregenerovať celé audio?'),
        content: const Text(
          'Z aktuálnych krokov sa nanovo poskladá podcast epizóda aj '
          'dlhé (s hudbou) a krátke audio. Trvá to desiatky sekúnd až minúty.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Zrušiť'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Generovať'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _regeneratingFullAudio = true);
    final messenger = ScaffoldMessenger.of(context);
    // Blokujúci progres (môže trvať aj minúty).
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              SizedBox(width: AppSpacing.md),
              Flexible(child: Text('Generujem celé audio…')),
            ],
          ),
        ),
      ),
    );

    try {
      final r = await LectioAdminService.instance.regenerateFullAudio(sourceId);
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
      await _load(); // znovu načítaj deň → nové URL audia
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Hotovo — dlhé ${r.long ? "✓" : "✗"}, krátke ${r.short ? "✓" : "✗"}'
            '${r.durationSeconds != null ? " (podcast ${r.durationSeconds}s)" : ""}',
          ),
        ),
      );
    } catch (e) {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text('Generovanie zlyhalo: $e'),
          backgroundColor: const Color(0xFFC0392B),
        ),
      );
    } finally {
      if (mounted) setState(() => _regeneratingFullAudio = false);
    }
  }

  Future<void> _load() async {
    final reqDate = _date;
    // Ak hrá audio z INÉHO dňa (napr. zostalo hrať a z home sme otvorili iný
    // deň), zastav ho — nový deň začne od začiatku. V rámci toho istého dňa
    // (rovnaké contentId) audio pokračuje, takže pauza/play funguje.
    final reqDayId = DateFormat('yyyy-MM-dd').format(reqDate);
    final bus = MediaPlayerBus.instance;
    if (bus.currentId != null && bus.currentContentId != reqDayId) {
      bus.stop();
    }
    final prefs = await SharedPreferences.getInstance();
    final savedBible = prefs.getString('selectedBible');
    if (savedBible != null && savedBible.startsWith('biblia_')) {
      _selectedBible = savedBible;
    }
    _lectioAudioMode = LectioAudioMode.normalize(prefs.getString(LectioAudioMode.prefKey));
    _oneVoice = LectioAudioMode.normalizeVoice(prefs.getString(LectioAudioMode.voicePrefKey)) == LectioAudioMode.one;

    // Keep-awake počas Lectio (podľa nastavenia).
    if (prefs.getBool('keep_screen_on') ?? true) {
      WakelockPlus.enable();
    }

    // Offline: sieť preskoč ÚPLNE — čakanie na connection timeouty
    // (getDailyLectio = viac sekvenčných dopytov + podcast) držalo otvorenie
    // obrazovky ~8 s, hoci dáta boli stiahnuté lokálne. Timeout navyše kryje
    // „polomŕtve" pripojenie (wifi bez internetu).
    Map<String, dynamic>? networkData;
    PodcastEpisode? episode;
    if (ConnectivityService.instance.isOnline) {
      try {
        final results = await Future.wait([
          LectioDataService.instance.getDailyLectio(
            date: reqDate,
            locale: _locale,
          ),
          PodcastService.instance.fetchEpisodeForDate(reqDate, _locale),
        ]).timeout(const Duration(seconds: 6));
        networkData = results[0] as Map<String, dynamic>?;
        episode = results[1] as PodcastEpisode?;
      } on TimeoutException {
        appLogger.w('⏱️ Lectio load timeout — padám na offline cache');
      } catch (e) {
        appLogger.w('⚠️ Lectio load zlyhal ($e) — padám na offline cache');
      }
    }
    final dateStr = DateFormat('yyyy-MM-dd').format(reqDate);
    // ignoreExpiry: stiahnuté dni musia platiť celé 7-dňové okno, nie len 24 h.
    final cached = await LectioCacheService.instance.getCachedLectio(
      dateStr,
      _locale,
      ignoreExpiry: true,
    );
    // Ignoruj výsledok ak sa medzitým zmenil deň (rýchle prepínanie).
    if (!mounted || reqDate != _date) return;
    setState(() {
      // Offline / výpadok siete: padni na stiahnuté dáta z cache. `_episode`
      // ostane null a kombinované audio sa vyrobí z `_data` v `_audioEpisode`.
      _data = networkData ?? cached?.rawData;
      _episode = episode;
      _isDownloaded = cached != null;
      _loading = false;
    });
    if (_data != null) {
      _maybeAutoplay(_data!);
      _loadSavedNote();
    }
  }

  // ── Prepínanie dňa ────────────────────────────────────────────────────────
  void _changeDate(DateTime d) {
    setState(() {
      _date = DateTime(d.year, d.month, d.day);
      _loading = true;
      _data = null;
      _episode = null;
      _savedNote = null;
      _isDownloaded = false;
      _currentPage = 0;
    });
    if (_pageController.hasClients) _pageController.jumpToPage(0);
    _load();
  }

  // Admin nemá obmedzenie pohybu po dátumoch (môže do minulosti aj budúcnosti).
  bool get _canPrev =>
      _isAdmin ||
      DateLimitsConfig.canGoToPreviousDay(_date, isSupporter: _isSupporter);
  bool get _canNext =>
      _isAdmin ||
      DateLimitsConfig.canGoToNextDay(_date, isSupporter: _isSupporter);

  void _previousDay() {
    if (!_canPrev) return;
    _changeDate(_date.subtract(const Duration(days: 1)));
  }

  void _nextDay() {
    if (!_canNext) return;
    _changeDate(_date.add(const Duration(days: 1)));
  }

  Future<void> _showDatePicker() async {
    // Admin: bez obmedzenia (široký rozsah); bežný používateľ: limity.
    final firstDate = _isAdmin
        ? DateTime(2000)
        : DateLimitsConfig.getMinDate(isSupporter: _isSupporter);
    final lastDate = _isAdmin
        ? DateTime(2100)
        : DateLimitsConfig.getMaxDate(isSupporter: _isSupporter);
    // initialDate MUSÍ byť v [firstDate, lastDate], inak sa picker v release
    // builde (vypnuté asserty) na Androide správa chybne (nedá sa posúvať).
    var initialDate = _date;
    if (initialDate.isBefore(firstDate)) initialDate = firstDate;
    if (initialDate.isAfter(lastDate)) initialDate = lastDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      locale: context.locale,
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      builder: (context, child) => HomeV2.datePickerTheme(context, child!),
    );
    if (picked != null) _changeDate(picked);
  }

  Future<void> _downloadOffline() async {
    if (_isDownloading || _isDownloaded || _data == null) return;
    if (_offlineDays >= 14) {
      // 14 dní audia = pol GB → vedomé rozhodnutie s odhadom veľkosti
      // (~40 MB/deň: 5 krokov + 3 biblie + dlhé a krátke celé audio).
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('offline.download_confirm_title')),
          content: Text(
            tr('offline.download_confirm_body', args: ['${_offlineDays * 40}']),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr('offline.download_confirm_ok')),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    setState(() {
      _isDownloading = true;
      _downloadProgress = 0;
    });
    try {
      // Aktuálny deň + 6 nasledujúcich (text do cache + audio).
      for (int i = 0; i < _offlineDays; i++) {
        final day = _date.add(Duration(days: i));
        final dateStr = DateFormat('yyyy-MM-dd').format(day);
        final dayData = i == 0
            ? _data!
            : await LectioDataService.instance.getDailyLectio(
                date: day,
                locale: _locale,
              );
        if (dayData == null) continue;

        await LectioCacheService.instance.cacheLectio(
          _toCache(dateStr, dayData),
        );
        await AudioDownloadService.instance.downloadAllForDay(
          lectioData: dayData,
          date: dateStr,
          selectedBible: _selectedBible,
          onProgress: (current, total, progress) {
            if (mounted) {
              setState(() => _downloadProgress = (i + progress) / _offlineDays);
            }
          },
        );

        // Podcast epizóda pre daný deň (ak existuje).
        final ep = i == 0
            ? _episode
            : await PodcastService.instance.fetchEpisodeForDate(day, _locale);
        if (ep?.audioUrl != null && ep!.audioUrl!.isNotEmpty) {
          await AudioDownloadService.instance.downloadAudio(
            ep.audioUrl!,
            dateKey: dateStr,
            trackKey: 'podcast',
          );
        }

        // Cover obrázok do offline (rovnaká disk-cache, akú číta
        // CachedNetworkImage v DailyPodcastCard) — inak je offline len placeholder.
        await _precacheCover(
          ep?.coverImageUrl ?? dayData['podcast_cover_url'] as String?,
        );
      }
      // Kanálový fallback cover (keď epizóda nemá vlastný) — stačí raz.
      await _precacheCover(PodcastService.channelCover(_locale));
      if (mounted) setState(() => _isDownloaded = true);
    } catch (e) {
      appLogger.e('❌ Offline download: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(tr('offline.download_error'))));
      }
    } finally {
      if (mounted) setState(() => _isDownloading = false);
    }
  }

  /// Predcachuje cover URL do disk-cache zdieľanej s CachedNetworkImage.
  /// Best-effort — `getSingleFile` stiahne len ak ešte nie je v cache.
  Future<void> _precacheCover(String? url) async {
    if (url == null || url.isEmpty) return;
    try {
      await DefaultCacheManager().getSingleFile(url);
    } catch (e) {
      appLogger.d('🖼️ Cover precache zlyhalo: $e');
    }
  }

  CachedLectioData _toCache(String dateStr, Map<String, dynamic> d) =>
      CachedLectioData(
        date: dateStr,
        locale: _locale,
        lectioHlava: d['hlava'] as String?,
        actioText: d['actio_text'] as String?,
        lectioText: d['lectio_text'] as String?,
        meditatioText: d['meditatio_text'] as String?,
        oratioText: d['oratio_text'] as String?,
        contemplatioText: d['contemplatio_text'] as String?,
        reference: d['reference'] as String?,
        cachedAt: DateTime.now(),
        rawLectioSource: d,
      );

  Future<void> _confirmRemove() async {
    const danger = Color(0xFFD9544D);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: HomeV2.card(ctx),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HomeV2.radius),
        ),
        insetPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxxl),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: danger.withValues(alpha: 0.12),
                ),
                child: const Icon(
                  Icons.delete_outline_rounded,
                  color: danger,
                  size: 28,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                tr('offline.remove_confirm'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  height: 1.3,
                  color: HomeV2.textDark(ctx),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: HomeV2.textMuted(ctx),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        side: BorderSide(
                          color: HomeV2.textMuted(ctx).withValues(alpha: 0.3),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.full),
                        ),
                      ),
                      child: Text(tr('cancel')),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: danger,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        textStyle: const TextStyle(fontWeight: FontWeight.w600),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.full),
                        ),
                      ),
                      child: Text(tr('delete')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (ok == true) await _removeOffline();
  }

  Future<void> _removeOffline() async {
    // Maž celé možné okno — používateľ mohol stiahnuť 14 a potom prepnúť na 7.
    for (int i = 0; i < _offlineDaysMax; i++) {
      final dateStr = DateFormat(
        'yyyy-MM-dd',
      ).format(_date.add(Duration(days: i)));
      await LectioCacheService.instance.removeCachedLectio(dateStr, _locale);
      await AudioDownloadService.instance.deleteAudioForDate(dateStr);
    }
    if (mounted) {
      setState(() {
        _isDownloaded = false;
        _downloadProgress = 0;
      });
    }
  }

  // ── Uložiť si slovo / poznámky ─────────────────────────────────────────
  // Uložené slovo = poznámka dňa (názov = dátum, rovnaká súradnica), takže sa
  // započíta aj poznámka pridaná cez kartu Poznámky a nevzniknú duplikáty.
  String get _noteTitle => DateFormat('d.M.yyyy').format(_date);

  String get _noteReference => ScriptureReference.format(
    _data?['suradnice_pismo'] as String?,
    _locale,
  );

  Future<void> _loadSavedNote() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    final reqDate = _date;
    if (userId == null || _data == null) {
      if (mounted) setState(() => _savedNote = null);
      return;
    }
    try {
      final row = await Supabase.instance.client
          .from('notes')
          .select()
          .eq('user_id', userId)
          .eq('title', _noteTitle)
          .eq('bible_reference', _noteReference)
          .order('created_at')
          .limit(1)
          .maybeSingle();
      if (!mounted || reqDate != _date) return;
      setState(() => _savedNote = row);
    } catch (e) {
      appLogger.w('⚠️ Kontrola uloženého slova zlyhala ($e)');
    }
  }

  Future<void> _openNote(Map<String, dynamic> note) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => NoteDetailScreen(note: note)));
    // Poznámku mohol upraviť alebo zmazať → stav záložky znova z DB.
    if (mounted) await _loadSavedNote();
  }

  bool _requireLogin() {
    if (Supabase.instance.client.auth.currentSession != null) return true;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(tr('login_required'))));
    return false;
  }

  /// Časť na uloženie pre každý slide (index = slide), plní `_buildSlides`.
  /// null = slide bez textu kroku: Písmo je v poznámke ako `bible_quote`,
  /// posledný slide sú poznámky.
  final List<({String key, String header, String text})?> _slideNoteParts =
      [];

  static const _noteRule = '────────────';

  ({String key, String header, String text})? _notePartAt(int index) =>
      index >= 0 && index < _slideNoteParts.length
      ? _slideNoteParts[index]
      : null;

  /// Krok už v poznámke je (nadpis + začiatok textu), druhýkrát sa nepridá.
  bool _noteHasPart(
    Map<String, dynamic> note,
    ({String key, String header, String text}) part,
  ) {
    final text = part.text.trim();
    final head = text.substring(0, min(60, text.length));
    return ((note['content'] as String?) ?? '').contains('${part.header}\n$head');
  }

  bool get _isCurrentSaved => _isSavedAt(_currentPage);

  /// Slide [index] už je v poznámke dňa (karta aj celoobrazovková čítačka).
  bool _isSavedAt(int index) {
    final note = _savedNote;
    if (note == null) return false;
    final part = _notePartAt(index);
    return part == null || _noteHasPart(note, part);
  }

  /// Záložka v hlavičke: pridá krok, na ktorom používateľ práve je, na koniec
  /// poznámky dňa (názov kroku, text, čiara — pod ňu vlastná myšlienka) a
  /// otvorí poznámku. Jedna poznámka na deň; text sa kopíruje, ostane teda
  /// aj po skončení obsahového okna.
  ///
  /// [index] = slide (celoobrazovková čítačka, 11.3.1), inak aktuálny slide.
  /// Future skončí až po zatvorení poznámky — čítačka potom obnoví ikonu.
  Future<void> _saveWord([int? index]) async {
    if (!_requireLogin() || _data == null || _savingWord) return;
    final part = _notePartAt(index ?? _currentPage);
    final note = _savedNote;
    if (note != null && (part == null || _noteHasPart(note, part))) {
      await _openNote(note);
      return;
    }
    Future<void>? opened;
    setState(() => _savingWord = true);
    try {
      final client = Supabase.instance.client;
      final section = part == null
          ? ''
          : '${part.header}\n${part.text.trim()}\n$_noteRule\n';
      final now = DateTime.now().toIso8601String();
      final Map<String, dynamic> row;
      if (note == null) {
        row = await client
            .from('notes')
            .insert({
              'title': _noteTitle,
              'content': section,
              'bible_reference': _noteReference,
              'bible_quote': _data?[_selectedBible] ?? '',
              'user_id': client.auth.currentUser!.id,
              'updated_at': now,
            })
            .select()
            .single();
      } else {
        final old = ((note['content'] as String?) ?? '').trimRight();
        row = await client
            .from('notes')
            .update({
              'content': old.isEmpty ? section : '$old\n\n$section',
              'updated_at': now,
            })
            .eq('id', note['id'])
            .select()
            .single();
      }
      if (!mounted) return;
      setState(() => _savedNote = row);
      UmamiAnalyticsService().trackEvent(
        'lectio_word_saved',
        eventData: {'language': _locale, 'step': part?.key ?? 'gospel'},
      );
      opened = _openNote(row);
    } catch (e) {
      appLogger.w('⚠️ Uloženie slova zlyhalo ($e)');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(tr('note_save_error'))));
      }
    } finally {
      if (mounted) setState(() => _savingWord = false);
    }
    await opened;
  }

  void _addNote() {
    if (!_requireLogin()) return;
    final saved = _savedNote;
    if (saved != null) {
      _openNote(saved);
      return;
    }
    _openNote({
      'id': null,
      'title': _noteTitle,
      'content': '',
      'bible_reference': _noteReference,
      'bible_quote': _data?[_selectedBible] ?? '',
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Ikony stavového riadka podľa témy, nie natvrdo: `Brightness.dark`
      // znamená ČIERNE ikony, takže v tmavom režime boli čierne na tmavom
      // pozadí a hodiny ani wifi nebolo vidieť.
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness:
            HomeV2.isDark(context) ? Brightness.light : Brightness.dark,
        statusBarBrightness:
            HomeV2.isDark(context) ? Brightness.dark : Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: HomeV2.background(context),
        body: _loading ? const BrandLoading() : _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    final data = _data;
    if (data == null) {
      return Column(
        children: [
          _buildHero(title: tr('lectio_divina')),
          Expanded(child: Center(child: Text(tr('quote_not_available')))),
        ],
      );
    }

    final title = (data['hlava'] as String?)?.trim();
    final slides = _buildSlides(data);
    final safe = _currentPage.clamp(0, slides.length - 1);

    return Column(
      children: [
        _buildHero(
          title: title?.isNotEmpty == true ? title! : tr('lectio_divina'),
        ),
        if (_audioEpisode(data) != null) ...[
          const SizedBox(height: AppSpacing.md),
          DailyPodcastCard(
            episode: _audioEpisode(data)!,
            showPrimaryButton: false,
            dense: true,
            audioMode: _lectioAudioMode,
            oneVoice: _oneVoice,
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            itemCount: slides.length,
            onPageChanged: (i) {
              setState(() => _currentPage = i);
              // Posledný krok (Actio) = dočítané lectio → ponuka rannej pripomienky
              if (i == slides.length - 1) {
                LectioCompletionService.instance.onLectioFinished(context);
              }
            },
            itemBuilder: (_, i) => slides[i].child,
          ),
        ),
        _buildProgress(slides, safe),
      ],
    );
  }

  /// Epizóda pre prehrávač „Lectio audio (celé)". Preferuje reálnu podcast
  /// epizódu (kvôli coveru/Spotify), ale ak pre daný deň+jazyk neexistuje a
  /// lectio_source MÁ kombinované audio (`full_long_audio`/`full_short_audio`),
  /// vyrobí syntetickú epizódu priamo z dát — aby sa prehrávač zobrazil aj bez
  /// vygenerovaného podcastu (napr. sviatky / jazyky bez podcast epizódy).
  PodcastEpisode? _audioEpisode(Map<String, dynamic> data) {
    // Epizóda dňa musí patriť tomu istému lectio záznamu, ktorý zobrazujeme.
    // 23. 9. 2026: stale epizóda (lang sk, ale lectio 417 = EN) vyhrala výber
    // podľa dátumu a SK lectio hralo po anglicky. Pri nezhode ID epizódu
    // ignorujeme a audio berieme priamo zo zobrazeného záznamu.
    final ep = _episode;
    if (ep != null) {
      final dataId = data['id']?.toString();
      final epSourceId = ep.lectioSourceId?.toString();
      if (epSourceId == null || dataId == null || epSourceId == dataId) {
        return ep;
      }
      appLogger.w(
        '🎧 Epizóda dňa patrí inému lectiu ($epSourceId ≠ $dataId) — ignorujem',
      );
    }

    String? col(String key) {
      final v = (data[key] as String?)?.trim();
      return v == null || v.isEmpty ? null : v;
    }
    final long = col('full_long_audio');
    final short = col('full_short_audio');
    final long1v = col('full_long_audio_1v');
    final short1v = col('full_short_audio_1v');
    if (long == null && short == null && long1v == null && short1v == null) return null;

    final hlava = (data['hlava'] as String?)?.trim() ?? '';
    final sur = ScriptureReference.format(
      data['suradnice_pismo'] as String?,
      _locale,
    );
    return PodcastEpisode(
      id: (data['id']).toString(),
      lang: _locale,
      title: sur.isNotEmpty ? '$hlava — $sur' : hlava,
      coverImageUrl: data['podcast_cover_url'] as String?,
      fullLongAudio: long,
      fullShortAudio: short,
      fullLongAudio1v: long1v,
      fullShortAudio1v: short1v,
    );
  }

  /// 11.3: celá kapitola v Biblii so zvýrazneným úryvkom, v rovnakom
  /// preklade ako lectio (biblia_1 = SSV, biblia_2 = Jeruzalemská/BOT,
  /// biblia_3 = SEB).
  void _openInBible(String? suradnice) {
    final ref = BibleRef.parse(suradnice);
    if (ref == null) return;
    const map = {'biblia_1': 'SSV', 'biblia_2': 'BOT', 'biblia_3': 'SEB'};
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BibleReaderScreen(
          book: ref.book,
          chapter: ref.chapter,
          highlight: ref.verses,
          translation: map[_selectedBible],
        ),
        settings: const RouteSettings(name: '/bible/reader'),
      ),
    );
  }

  void _openReader(int index) {
    if (_readerSteps.isEmpty) return;
    // Reader index ↔ slide index je 1:1 (čítací krok sa pridáva paralelne so
    // slidom). Po zatvorení čítačky zosynchronizujeme malý slide na krok, na
    // ktorom používateľ skončil — nech sa nevráti tam, kde čítačku otvoril.
    var lastIndex = index;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LectioReaderScreen(
          steps: List.of(_readerSteps),
          initialIndex: index,
          isSaved: _data == null ? null : _isSavedAt,
          onSaveWord: _data == null ? null : _saveWord,
          onIndexChanged: (i) {
            lastIndex = i;
            if (i == _readerSteps.length - 1 && mounted) {
              LectioCompletionService.instance.onLectioFinished(context);
            }
          },
        ),
      ),
    ).then((_) {
      if (!mounted || lastIndex == index) return;
      if (_pageController.hasClients) _pageController.jumpToPage(lastIndex);
    });
  }

  /// Texty z admina môžu prísť ako HTML (`AITextField` s `enableRichText`),
  /// karty aj čítačka ich však vykresľujú ako čistý text — bez tohto by sa
  /// používateľovi zobrazili priamo značky `<p>`, `<br>`. Odstraňujeme ich pri
  /// čítaní, aby jeden zle uložený záznam nepokazil obrazovku.
  static String _plainText(String? raw) {
    final s = raw ?? '';
    return s.contains('<') ? stripReaderHtml(s) : s;
  }

  List<({String label, Widget child})> _buildSlides(Map<String, dynamic> data) {
    final suradnice = ScriptureReference.format(
      data['suradnice_pismo'] as String?,
      _locale,
    );
    final dateId = DateFormat('yyyy-MM-dd').format(_date);
    final slides = <({String label, Widget child})>[];
    _readerSteps = []; // textové kroky pre fullscreen čítačku (paralelne)
    _slideNoteParts.clear(); // časti pre záložku (paralelne so slidmi)

    final sourceId = (data['id'] as num?)?.toInt();

    void addStep(String labelKey, String textField, String audioField) {
      final text = _plainText(data[textField] as String?);
      if (text.trim().isEmpty) return;
      final readerIndex = _readerSteps.length;
      _readerSteps.add(
        LectioReaderStep(
          stepKey: audioField,
          title: tr(labelKey),
          text: text,
          audioUrl: LectioAudioMode.stepAudio(data, audioField, _oneVoice),
          analyticsId: dateId,
          language: _locale,
          isAdmin: _isAdmin,
          sourceId: sourceId,
          stepField: labelKey,
          textField: textField,
          onTextSaved: (t) => _onStepTextSaved(textField, t),
          onAudioRegenerated: (url) => _onStepAudioRegenerated(audioField, url),
          onReport: () => _reportError(audioField, tr(labelKey), text),
        ),
      );
      _slideNoteParts.add((
        key: labelKey,
        header: tr(labelKey).toUpperCase(),
        text: text,
      ));
      slides.add((
        label: tr(labelKey),
        child: LectioStepCard(
          stepKey: audioField,
          title: tr(labelKey),
          text: text,
          audioUrl: LectioAudioMode.stepAudio(data, audioField, _oneVoice),
          analyticsId: dateId,
          language: _locale,
          onExpand: () => _openReader(readerIndex),
          onReport: () => _reportError(audioField, tr(labelKey), text),
          // 11.3.1: prosba a actio ako obrázok s fotkou (FB/IG štýl)
          onShareImage: labelKey == 'prosba' || labelKey == 'actio'
              ? () => showShareImageSheet(
                  context,
                  text: text,
                  label: tr(labelKey),
                  reference: suradnice.isNotEmpty ? suradnice : null,
                  filePrefix: 'lectio-$labelKey',
                )
              : null,
          // Admin in-app editácia
          isAdmin: _isAdmin,
          sourceId: sourceId,
          stepField: labelKey,
          textField: textField,
          onTextSaved: (t) => _onStepTextSaved(textField, t),
          onAudioRegenerated: (url) => _onStepAudioRegenerated(audioField, url),
        ),
      ));
    }

    // Úvodná modlitba + Prosba — voliteľné kroky PRED Písmom (Advent, Pôst).
    // Mimo týchto období sú polia prázdne → addStep ich preskočí a obrazovka
    // vyzerá ako doteraz.
    addStep('modlitba', 'modlitba_text', 'modlitba_audio');
    addStep('prosba', 'prosba_text', 'prosba_audio');

    // Biblický text (preklad z Nastavení) — prvý slide, ak deň nemá úvodnú
    // modlitbu/prosbu (podcast je tlačidlo nad slidmi)
    final bibleText = _plainText(data[_selectedBible] as String?);
    if (bibleText.trim().isNotEmpty) {
      final bibleTitle =
          (data['nazov_$_selectedBible'] as String?)?.trim().isNotEmpty == true
          ? data['nazov_$_selectedBible'] as String
          : tr('lectio_divina');
      final readerIndex = _readerSteps.length;
      _readerSteps.add(
        LectioReaderStep(
          stepKey: '${_selectedBible}_audio',
          title: bibleTitle,
          text: bibleText,
          reference: suradnice.isNotEmpty ? suradnice : null,
          audioUrl: data['${_selectedBible}_audio'] as String?,
          analyticsId: dateId,
          language: _locale,
          onReport: () => _reportError('${_selectedBible}_audio', bibleTitle, bibleText),
        ),
      );
      _slideNoteParts.add(null);
      slides.add((
        label: suradnice.isNotEmpty ? suradnice : bibleTitle,
        child: LectioStepCard(
          stepKey: '${_selectedBible}_audio',
          title: bibleTitle,
          text: bibleText,
          reference: suradnice.isNotEmpty ? suradnice : null,
          audioUrl: data['${_selectedBible}_audio'] as String?,
          analyticsId: dateId,
          language: _locale,
          onExpand: () => _openReader(readerIndex),
          onReport: () => _reportError('${_selectedBible}_audio', bibleTitle, bibleText),
          onOpenBible: _locale == 'sk' && suradnice.isNotEmpty
              ? () => _openInBible(data['suradnice_pismo'] as String?)
              : null,
        ),
      ));
    }

    addStep('lectio', 'lectio_text', 'lectio_audio');
    addStep('meditatio', 'meditatio_text', 'meditatio_audio');
    addStep('oratio', 'oratio_text', 'oratio_audio');
    addStep('contemplatio', 'contemplatio_text', 'contemplatio_audio');
    addStep('actio', 'actio_text', 'actio_audio');

    // Poznámky + offline (posledný slide)
    _slideNoteParts.add(null);
    slides.add((
      label: tr('notes_title'),
      child: _scrollSlide(
        Column(
          children: [
            _buildNotesCard(),
            const SizedBox(height: AppSpacing.lg),
            _buildOfflineCard(),
            const SizedBox(height: AppSpacing.lg),
            _buildSettingsCard(),
          ],
        ),
      ),
    ));

    return slides;
  }

  /// Slide pre obsah, ktorý nevypĺňa celú výšku (podcast, poznámky).
  Widget _scrollSlide(Widget child) => SingleChildScrollView(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
    child: child,
  );

  // ── Spodný progres ──────────────────────────────────────────────────────
  /// Spodná lišta: jeden nízky riadok — šípka, bodky krokov, šípka.
  /// Názov kroku tu už nie je (je na karte pod ikonami), rezerva pod bodkami
  /// je len minimálna nad ochrannou zónou (Dušan 23. 9.: footer bol privysoký,
  /// karta s textom má mať čo najviac miesta).
  Widget _buildProgress(
    List<({String label, Widget child})> slides,
    int current,
  ) {
    final bottom = MediaQuery.of(context).viewPadding.bottom;
    Widget arrow(IconData icon, String tooltip, VoidCallback? onTap) => IconButton(
      icon: Icon(icon, size: 28),
      color: HomeV2.primary,
      disabledColor: HomeV2.textMuted(context).withValues(alpha: 0.3),
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 40, minHeight: 36),
      onPressed: onTap,
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.sm,
        0,
        AppSpacing.sm,
        bottom + AppSpacing.xs,
      ),
      child: Row(
        children: [
          arrow(
            Icons.chevron_left_rounded,
            'a11y_previous_section'.tr(),
            current > 0
                ? () => _pageController.animateToPage(
                    current - 1,
                    duration: HomeV2.anim,
                    curve: HomeV2.curve,
                  )
                : null,
          ),
          Expanded(
            child: Semantics(
              label: '${slides[current].label} — ${current + 1} / ${slides.length}',
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(slides.length, (i) {
                  final active = i == current;
                  return AnimatedContainer(
                    duration: HomeV2.anim,
                    curve: HomeV2.curve,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: active ? 22 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: active
                          ? HomeV2.primary
                          : HomeV2.primary.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  );
                }),
              ),
            ),
          ),
          arrow(
            Icons.chevron_right_rounded,
            'a11y_next_section'.tr(),
            current < slides.length - 1
                ? () => _pageController.animateToPage(
                    current + 1,
                    duration: HomeV2.anim,
                    curve: HomeV2.curve,
                  )
                : null,
          ),
        ],
      ),
    );
  }

  // ── Hero ──────────────────────────────────────────────────────────────────
  Widget _heroDateArrow(
    IconData icon,
    bool enabled,
    VoidCallback onTap, {
    required String semanticLabel,
  }) {
    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled
            ? () {
                HapticFeedback.selectionClick();
                onTap();
              }
            : null,
        // Väčšia tap plocha (~44×40) pre pohodlné prepínanie — ikona ostáva 22px.
        child: SizedBox(
          width: 44,
          height: 40,
          child: Center(
            child: Icon(
              icon,
              size: 22,
              color: enabled
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.35),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHero({required String title}) {
    final topPad = MediaQuery.of(context).padding.top;
    final bg = HomeV2.background(context);
    final dateLabel = DateFormat.yMMMMd(_locale).format(_date);

    return SizedBox(
      height: 230,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(HomeV2.radius + 6),
            ),
            child: Image(
              image: _heroImage,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              errorBuilder: (_, _, _) =>
                  ColoredBox(color: HomeV2.primary.withValues(alpha: 0.15)),
            ),
          ),
          ClipRRect(
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(HomeV2.radius + 6),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    bg.withValues(alpha: 0.55),
                    Colors.transparent,
                    bg.withValues(alpha: 0.6),
                    bg,
                  ],
                  stops: const [0.0, 0.25, 0.75, 1.0],
                ),
              ),
            ),
          ),
          // Späť
          Positioned(
            top: topPad + AppSpacing.sm,
            left: AppSpacing.lg,
            child: _CircleButton(
              icon: Icons.arrow_back_rounded,
              onTap: () => Navigator.of(context).maybePop(),
            ),
          ),
          // Uložiť si slovo — pri adminovi vľavo od tlačidla podcastu.
          if (_data != null)
            Positioned(
              top: topPad + AppSpacing.sm,
              right: _isAdmin ? AppSpacing.lg + 44 + AppSpacing.sm : AppSpacing.lg,
              child: _CircleButton(
                icon: _isCurrentSaved
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
                onTap: _saveWord,
                semanticLabel: tr('lectio_save.button'),
              ),
            ),
          // Admin: pregenerovať celé audio dňa (podcast + dlhé/krátke)
          if (_isAdmin)
            Positioned(
              top: topPad + AppSpacing.sm,
              right: AppSpacing.lg,
              child: _CircleButton(
                icon: Icons.podcasts_rounded,
                onTap: _regenerateFullAudio,
              ),
            ),
          // Titul + dátum
          Positioned(
            left: AppSpacing.xl,
            right: AppSpacing.xl,
            bottom: AppSpacing.lg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Prepínanie dňa: ‹ dátum (→ kalendár) › — zaoblený priesvitný
                // podklad (primary) s bielymi šípkami/kalendárom/textom, aby boli
                // čitateľné na svetlej aj tmavej časti hero obrázka.
                // Kompaktný prepínač — bez globálneho škálovania písma.
                MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.noScaling),
                  child: Container(
                    decoration: BoxDecoration(
                      color: HomeV2.primary.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _heroDateArrow(
                          Icons.chevron_left_rounded,
                          _canPrev,
                          _previousDay,
                          semanticLabel: 'a11y_previous_day'.tr(),
                        ),
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _showDatePicker,
                          child: Padding(
                            // Väčšia tap plocha aj pre dátum (otvára kalendár).
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 11,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.calendar_today_rounded,
                                  size: 13,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  dateLabel,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        _heroDateArrow(
                          Icons.chevron_right_rounded,
                          _canNext,
                          _nextDay,
                          semanticLabel: 'a11y_next_day'.tr(),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  title,
                  style: HomeV2.serifTitle(context, size: 19, height: 1.2),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Poznámky ────────────────────────────────────────────────────────────
  Widget _buildNotesCard() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      decoration: BoxDecoration(
        color: HomeV2.card(context),
        borderRadius: BorderRadius.circular(HomeV2.radius),
        boxShadow: HomeV2.softShadow(context),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(HomeV2.radius),
          onTap: _addNote,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: HomeV2.iconAccent(context).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(
                    Icons.edit_note_rounded,
                    color: HomeV2.iconAccent(context),
                    size: 24,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('notes_title'),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: HomeV2.textDark(context),
                        ),
                      ),
                      Text(
                        tr('add_note'),
                        style: TextStyle(
                          fontSize: 13,
                          color: HomeV2.textMuted(context),
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: HomeV2.textMuted(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Nastavenia ────────────────────────────────────────────────────────────
  Widget _buildSettingsCard() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      decoration: BoxDecoration(
        color: HomeV2.card(context),
        borderRadius: BorderRadius.circular(HomeV2.radius),
        boxShadow: HomeV2.softShadow(context),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(HomeV2.radius),
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: HomeV2.iconAccent(context).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(
                    Icons.settings_rounded,
                    color: HomeV2.iconAccent(context),
                    size: 22,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    tr('settings'),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: HomeV2.textDark(context),
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: HomeV2.textMuted(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Stiahnuť na offline ───────────────────────────────────────────────────
  Widget _buildOfflineCard() {
    final accent = HomeV2.iconAccent(context);
    final green = const Color(0xFF3FAE6B);

    Widget leading;
    String title;
    String subtitle;

    if (_isDownloaded) {
      leading = Icon(Icons.cloud_done_rounded, color: green, size: 24);
      title = tr('offline.download_success');
      subtitle = tr('offline.cached_data');
    } else if (_isDownloading) {
      leading = SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(
          value: _downloadProgress > 0 ? _downloadProgress : null,
          strokeWidth: 2.5,
          valueColor: AlwaysStoppedAnimation(accent),
        ),
      );
      title = tr('offline.download_progress');
      subtitle = '${(_downloadProgress * 100).round()} %';
    } else {
      leading = Icon(Icons.download_rounded, color: accent, size: 24);
      title = tr('offline.download_days', args: ['$_offlineDays']);
      subtitle = tr('offline.download_description_days', args: ['$_offlineDays']);
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      decoration: BoxDecoration(
        color: HomeV2.card(context),
        borderRadius: BorderRadius.circular(HomeV2.radius),
        boxShadow: HomeV2.softShadow(context),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(HomeV2.radius),
          onTap: (_isDownloading || _isDownloaded) ? null : _downloadOffline,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: (_isDownloaded ? green : accent).withValues(
                      alpha: 0.12,
                    ),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: leading,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: HomeV2.textDark(context),
                        ),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 13,
                          color: HomeV2.textMuted(context),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (_isDownloaded)
                  IconButton(
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      color: HomeV2.textMuted(context),
                    ),
                    tooltip: tr('delete'),
                    onPressed: _confirmRemove,
                  )
                else if (!_isDownloading)
                  Icon(
                    Icons.chevron_right_rounded,
                    color: HomeV2.textMuted(context),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String? semanticLabel;
  const _CircleButton({
    required this.icon,
    required this.onTap,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: HomeV2.card(context).withValues(alpha: 0.92),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(icon, color: HomeV2.primary, size: 22),
        ),
      ),
    );
    if (semanticLabel == null) return button;
    return Tooltip(message: semanticLabel!, child: button);
  }
}

