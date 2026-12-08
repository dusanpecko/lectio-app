import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:just_audio/just_audio.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../screens/auth_screen.dart';
import '../../screens/donation_screen.dart';
import '../../screens/lectio_screen.dart';
import '../../screens/note_detail_screen.dart';
import '../../services/media_player_bus.dart';
import '../../services/umami_analytics_service.dart';
import '../../shared/app_spacing.dart';
import '../../widgets/home_v2/home_v2_tokens.dart';
import '../bible_audio_queue.dart';
import '../bible_bookmarks.dart';
import '../bible_models.dart';
import '../bible_reader_settings.dart';
import '../bible_repository.dart';
import '../bible_text.dart';
import '../widgets/bible_book_picker.dart';
import '../widgets/bible_pill.dart';
import '../widgets/bible_pray_sheet.dart';
import '../widgets/bible_translation_sheet.dart';
import '../../services/error_report_service.dart';
import '../../widgets/error_report_sheet.dart';
import '../bible_audio_offline.dart';
import '../widgets/bible_audio_offline_sheet.dart';
import '../widgets/bible_verse_image.dart';

/// Čítačka Biblie — listovanie po kapitolách naprieč celým Písmom.
class BibleReaderScreen extends StatefulWidget {
  final String book;
  final int chapter;

  /// Verše na zvýraznenie (úryvok z lectio) v úvodnej kapitole.
  final Set<int> highlight;

  /// Preklad, v ktorom sa má otvoriť (napr. podľa nastavenia lectio).
  final String? translation;

  const BibleReaderScreen({
    super.key,
    required this.book,
    required this.chapter,
    this.highlight = const {},
    this.translation,
  });

  @override
  State<BibleReaderScreen> createState() => _BibleReaderScreenState();
}

class _BibleReaderScreenState extends State<BibleReaderScreen> {
  final _repo = BibleRepository.instance;
  final _settings = BibleReaderSettings.instance;
  final _bus = MediaPlayerBus.instance;

  late String _t;
  List<(String, int)> _pages = const [];
  PageController? _controller;
  int _index = 0;
  final Set<int> _selection = {};

  /// Preklady zobrazené pod hlavným (prázdne = porovnanie vypnuté).
  Set<String> _compareWith = {};
  late (String, int) _highlightPlace;
  Set<int> _highlight = const {};
  bool _audioLoading = false;

  /// Pokračovanie ďalšou kapitolou a časy veršov drží [BibleAudioQueue]
  /// (beží aj po zavretí čítačky); tu sa len posúva stránka za audiom.
  final _queue = BibleAudioQueue.instance;
  String? _lastAudioId;

  /// Časy veršov podľa id audia + práve čítaný verš (zvýraznenie).
  Map<String, List<(int, double)>> get _verseTimes => _queue.verseTimes;
  int? _playingVerse;
  StreamSubscription<Duration>? _posSub;

  (String, int) get _current =>
      _pages.isEmpty ? (widget.book, widget.chapter) : _pages[_index];

  @override
  void initState() {
    super.initState();
    _highlightPlace = (widget.book, widget.chapter);
    _highlight = widget.highlight;
    // Otvorenie v konkrétnom preklade (záložka, lectio) ho nastaví ako
    // aktuálny — inak by ho zmena v repozitári hneď prepla späť.
    final wanted = widget.translation;
    if (wanted != null &&
        wanted != _repo.translation &&
        (_repo.meta == null || _repo.meta!.translation(wanted) != null)) {
      _repo.setTranslation(wanted, notify: false);
      WidgetsBinding.instance.addPostFrameCallback((_) => _repo.touch());
    }
    _t = wanted ?? _repo.translation;
    _repo.addListener(_onRepo);
    _settings.addListener(_onRepo);
    _bus.addListener(_onRepo);
    _settings.load();
    BibleBookmarks.instance.load();
    _lastAudioId = _bus.currentId;
    _bus.addListener(_followAudio);
    _posSub = _bus.positionStream.listen(_onPosition);
    _setup(widget.book, widget.chapter);
    // Z lectio sa dá prísť skôr než cez úvod Biblie → aj tu spustiť
    // stiahnutie predvoleného prekladu.
    _repo.ensureDefaultDownloaded().then((_) {
      if (mounted && _pages.isEmpty) _setup(widget.book, widget.chapter);
    });
  }

  void _setup(String book, int chapter) {
    final pages = _repo.flatChapters(_t);
    if (pages.isEmpty) return;
    // Skratka z lectio („jn“, „1kor“) → kód knihy v meta (porovnanie bez
    // ohľadu na veľkosť písmen ako `meta.book`), inak by čítačka spadla na
    // začiatok Písma a úryvok by sa nezvýraznil.
    final canonical = _repo.meta?.book(book)?.code ?? book;
    if (canonical != book &&
        _highlightPlace == (widget.book, widget.chapter) &&
        book == widget.book) {
      _highlightPlace = (canonical, widget.chapter);
    }
    book = canonical;
    var i = pages.indexOf((book, chapter));
    if (i < 0) {
      // Kapitola v tomto preklade nie je (iné číslovanie) → začiatok knihy.
      i = pages.indexWhere((p) => p.$1 == book);
      if (i < 0) i = 0;
    }
    final old = _controller;
    setState(() {
      _pages = pages;
      _index = i;
      _controller = PageController(initialPage: i);
      _selection.clear();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
    _repo.saveLastPlace(BiblePlace(_t, pages[i].$1, pages[i].$2));
  }

  @override
  void dispose() {
    _repo.removeListener(_onRepo);
    _settings.removeListener(_onRepo);
    _bus.removeListener(_onRepo);
    _bus.removeListener(_followAudio);
    _posSub?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  void _onRepo() {
    if (!mounted) return;
    // Zmena prekladu v paneli → prestav strany na rovnaké miesto.
    if (_repo.translation != _t) {
      final (b, c) = _current;
      _t = _repo.translation;
      _setup(b, c);
      return;
    }
    if (_pages.isEmpty && _repo.meta != null) {
      _setup(widget.book, widget.chapter);
      return;
    }
    setState(() {});
  }

  void _onPage(int i) {
    setState(() {
      _index = i;
      _selection.clear();
    });
    final (b, c) = _pages[i];
    _repo.saveLastPlace(BiblePlace(_t, b, c));
  }

  void _jump(String book, int chapter) {
    final i = _pages.indexOf((book, chapter));
    if (i < 0) return;
    _controller?.jumpToPage(i);
  }

  BibleBook? _book(String code) => _repo.meta?.book(code);

  String _title() {
    final (b, c) = _current;
    return '${_book(b)?.name ?? b} ${bibleChapterLabel(c)}';
  }

  // ── Audio ────────────────────────────────────────────────────────────────

  bool get _hasAudio {
    final (b, c) = _current;
    return _repo.meta?.translation(_t)?.hasAudio(b, c) ?? false;
  }

  bool get _isCurrentAudio {
    final (b, c) = _current;
    return _bus.isCurrent(bibleAudioId(_t, b, c));
  }

  /// Čítaný verš podľa pozície prehrávania (len pre zobrazenú kapitolu).
  void _onPosition(Duration pos) {
    if (!mounted || _pages.isEmpty) return;
    final (b, c) = _current;
    final id = bibleAudioId(_t, b, c);
    int? verse;
    final times = _bus.isCurrent(id) ? _verseTimes[id] : null;
    if (times != null) {
      final s = pos.inMilliseconds / 1000 + 0.05;
      for (final (n, t) in times) {
        if (t > s) break;
        verse = n;
      }
    }
    if (verse != _playingVerse) setState(() => _playingVerse = verse);
  }

  double? _timeOf(String id, int verse) {
    final times = _verseTimes[id];
    if (times == null) return null;
    for (final (n, t) in times) {
      if (n >= verse) return t;
    }
    return null;
  }

  Future<void> _playChapter(
    String book,
    int chapter, {
    bool toggle = true,
    int? fromVerse,
  }) async {
    final id = bibleAudioId(_t, book, chapter);
    if (_bus.isCurrent(id)) {
      final t = fromVerse != null ? _timeOf(id, fromVerse) : null;
      if (t != null) {
        await _bus.seek(Duration(milliseconds: (t * 1000).round()));
        if (!_bus.isPlaying) await _bus.togglePlayPause();
        return;
      }
      if (toggle && fromVerse == null) {
        await _bus.togglePlayPause();
        return;
      }
    }
    setState(() => _audioLoading = true);
    final res = await _repo.audioUrl(_t, book, chapter);
    if (!mounted) return;
    setState(() => _audioLoading = false);
    switch (res.status) {
      case BibleAudioStatus.ok:
        if (res.verses.isNotEmpty) _verseTimes[id] = res.verses;
        final start = fromVerse != null ? _timeOf(id, fromVerse) : null;
        // Bez výberu verša pokračuj tam, kde sa počúvanie tejto kapitoly
        // zastavilo (✕ / pauza), inak od začiatku.
        final resume = fromVerse == null ? _queue.resumePositionFor(id) : null;
        await _queue.playChapter(
          t: _t,
          book: book,
          chapter: chapter,
          res: res,
          // Pozícia ide priamo do prehrávača (predtým seek cez stav „ready“,
          // ktorý play() hneď prepísal na začiatok).
          start: start != null
              ? Duration(milliseconds: (start * 1000).round())
              : resume ?? Duration.zero,
        );
      case BibleAudioStatus.needsLogin:
      case BibleAudioStatus.supportersOnly:
        _showAudioGift(res.status == BibleAudioStatus.needsLogin);
      case BibleAudioStatus.missing:
        _snack(tr('bible_module.audio_missing'));
      case BibleAudioStatus.offline:
        _snack(tr('bible_module.audio_offline'));
      case BibleAudioStatus.error:
        _snack(tr('bible_module.audio_error'));
    }
  }

  /// Fronta ([BibleAudioQueue]) pustila ďalšiu kapitolu → ak čítateľ stál na
  /// práve dohranej, posuň stránku za audiom.
  void _followAudio() {
    final prev = _lastAudioId;
    final id = _bus.currentId;
    _lastAudioId = id;
    if (!mounted || id == null || id == prev || prev == null) return;
    if (!id.startsWith('bible:$_t:') || !prev.startsWith('bible:$_t:')) return;
    final p = prev.split(':');
    final n = id.split(':');
    final pi = _pages.indexOf((p[2], int.tryParse(p[3]) ?? -1));
    final ni = _pages.indexOf((n[2], int.tryParse(n[3]) ?? -1));
    if (pi < 0 || ni != pi + 1 || _index != pi) return;
    _controller?.animateToPage(ni, duration: HomeV2.anim, curve: HomeV2.curve);
  }

  /// Umami `bible_audio_gift`: kto narazil na darčekový panel audia a čo urobil.
  /// reason = login (neprihlásený) | support (bez predplatného);
  /// action = shown | support | login | close.
  void _trackGift(String reason, String action) {
    UmamiAnalyticsService().trackEvent(
      'bible_audio_gift',
      eventData: {'reason': reason, 'action': action},
    );
  }

  /// Počúvanie bez internetu — stiahnuť knihu [book] (11.3.1).
  void _openOfflineAudio(String t, String book) {
    showBibleAudioOfflineSheet(
      context,
      translation: t,
      book: book,
      onNeedsAccess: _showAudioGift,
    );
  }

  void _showAudioGift(bool needsLogin) {
    final reason = needsLogin ? 'login' : 'support';
    var acted = false;
    _trackGift(reason, 'shown');
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: HomeV2.card(context),
      shape: RoundedRectangleBorder(borderRadius: AppRadius.bottomSheet),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.card_giftcard_rounded,
                size: 40,
                color: HomeV2.gold,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                tr('bible_module.audio_gift_title'),
                textAlign: TextAlign.center,
                style: HomeV2.serifTitle(ctx, size: 20),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                tr('bible_module.audio_gift_text'),
                textAlign: TextAlign.center,
                style: TextStyle(height: 1.5, color: HomeV2.textMuted(ctx)),
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: HomeV2.gold,
                  foregroundColor: const Color(0xFF0A0E1A),
                  minimumSize: const Size.fromHeight(48),
                ),
                icon: const Icon(Icons.favorite_rounded),
                label: Text(tr('bible_module.audio_support')),
                onPressed: () {
                  acted = true;
                  _trackGift(reason, 'support');
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          const DonationScreen(origin: 'bible_audio'),
                      settings: const RouteSettings(name: '/donation'),
                    ),
                  );
                },
              ),
              if (needsLogin) ...[
                const SizedBox(height: AppSpacing.sm),
                TextButton(
                  onPressed: () {
                    acted = true;
                    _trackGift(reason, 'login');
                    Navigator.pop(ctx);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AuthScreen(),
                        settings: const RouteSettings(name: '/auth'),
                      ),
                    );
                  },
                  child: Text(tr('bible_module.audio_login')),
                ),
              ],
            ],
          ),
        ),
      ),
    ).whenComplete(() {
      if (!acted) _trackGift(reason, 'close');
    });
  }

  // ── Akcie verša ──────────────────────────────────────────────────────────

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  BibleChapter? get _chapterNow {
    final (b, c) = _current;
    return _repo.chapterSync(_t, b, c);
  }

  String _selectionRef() {
    final (b, c) = _current;
    return formatBibleRef(_book(b)?.name ?? b, c, _selection);
  }

  String _selectionText() => _chapterNow?.textOf(_selection) ?? '';

  Future<void> _copy() async {
    await Clipboard.setData(
      ClipboardData(text: '${_selectionText()}\n(${_selectionRef()}, $_t)'),
    );
    _snack(tr('bible_module.copied'));
    setState(_selection.clear);
  }

  Future<void> _share() async {
    final box = context.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(
      ShareParams(
        text: '${_selectionText()}\n(${_selectionRef()}, $_t)\n\nlectio.one',
        sharePositionOrigin: box != null
            ? box.localToGlobal(Offset.zero) & box.size
            : null,
      ),
    );
  }

  void _shareImage() {
    showBibleVerseImageSheet(
      context,
      text: _selectionText(),
      reference: '${_selectionRef()} · $_t',
    );
  }

  Future<void> _bookmark() async {
    final (b, c) = _current;
    final bm = BibleBookmarks.instance;
    final existing = bm.items.where(
      (x) =>
          x.translation == _t &&
          x.book == b &&
          x.chapter == c &&
          _selection.every(x.verses.contains) &&
          x.verses.length == _selection.length,
    );
    if (existing.isNotEmpty) {
      await bm.remove(existing.first);
      _snack(tr('bible_module.bookmark_removed'));
    } else {
      await bm.add(
        BibleBookmark(
          translation: _t,
          book: b,
          chapter: c,
          verses: _selection.toList(),
          text: _selectionText(),
        ),
      );
      _snack(tr('bible_module.bookmark_added'));
    }
    setState(_selection.clear);
  }

  void _listenFromSelection() {
    final (b, c) = _current;
    final from = _selection.reduce((a, b) => a < b ? a : b);
    setState(_selection.clear);
    _playChapter(b, c, fromVerse: from);
  }

  /// Nahlásiť chybu v označených veršoch (11.3.1) — text aj audio; ide tam,
  /// kam nahlásenia z lectia (`/admin/error-reports`, push adminom).
  /// `step_key` = `bible:SSV:Mt:5:3` (prvý označený verš) → admin otvorí
  /// kapitolu v /admin/bible a vie pregenerovať jej audio.
  Future<void> _report() async {
    final (b, c) = _current;
    final first = _selection.reduce((a, b) => a < b ? a : b);
    final ref = _selectionRef();
    final text = _selectionText();
    final input = await showErrorReportSheet(
      context,
      stepTitle: '$ref · $_t',
      hasAudio: _hasAudio,
    );
    if (input == null || !mounted) return;
    final ok = await ErrorReportService.instance.submit(
      kind: input.kind,
      lang: 'sk',
      stepKey: 'bible:$_t:$b:$c:$first',
      stepName: '$ref ($_t)',
      originalText: text.length > 1500 ? text.substring(0, 1500) : text,
      correctedText: input.corrected,
      notes: input.notes,
    );
    if (!mounted) return;
    if (ok) setState(_selection.clear);
    _snack(tr(ok ? 'error_report.sent' : 'error_report.failed'));
  }

  /// Poznámka k veršu (11.3.1): nová poznámka s odkazom a textom Písma —
  /// rovnaké polia ako poznámky z lectia (`bible_reference`, `bible_quote`).
  Future<void> _addNote() async {
    final loggedIn = Supabase.instance.client.auth.currentSession != null;
    if (!loggedIn) {
      _snack(tr('login_required'));
      return;
    }
    final ref = _selectionRef();
    final quote = _selectionText();
    setState(_selection.clear);
    UmamiAnalyticsService().trackEvent('bible_note');
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => NoteDetailScreen(
          note: {
            'title': ref,
            'bible_reference': '$ref ($_t)',
            'bible_quote': quote,
          },
        ),
        settings: const RouteSettings(name: '/notes/detail'),
      ),
    );
  }

  void _pray() {
    showBiblePraySheet(
      context,
      text: _selectionText(),
      reference: _selectionRef(),
    );
  }

  // ── Panely ───────────────────────────────────────────────────────────────

  void _openNavigator() {
    final meta = _repo.meta;
    if (meta == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: HomeV2.background(context),
      shape: RoundedRectangleBorder(borderRadius: AppRadius.bottomSheet),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        maxChildSize: 0.95,
        builder: (ctx, controller) => Padding(
          padding: const EdgeInsets.only(top: AppSpacing.lg),
          child: BibleBookPicker(
            meta: meta,
            translation: _t,
            initialBook: _current.$1,
            scrollable: true,
            controller: controller,
            onPick: (b, c) {
              Navigator.pop(ctx);
              _jump(b.code, c);
            },
          ),
        ),
      ),
    );
  }

  void _openDisplaySettings() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: HomeV2.card(context),
      shape: RoundedRectangleBorder(borderRadius: AppRadius.bottomSheet),
      builder: (ctx) => ListenableBuilder(
        listenable: _settings,
        builder: (ctx, _) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('bible_module.display'),
                  style: HomeV2.serifTitle(ctx, size: 20),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(tr('bible_module.font_size')),
                Row(
                  children: [
                    const Icon(Icons.text_decrease_rounded, size: 18),
                    Expanded(
                      child: Slider(
                        min: BibleReaderSettings.minFont,
                        max: BibleReaderSettings.maxFont,
                        divisions:
                            (BibleReaderSettings.maxFont -
                                    BibleReaderSettings.minFont)
                                .round(),
                        value: _settings.fontSize,
                        onChanged: _settings.setFontSize,
                      ),
                    ),
                    const Icon(Icons.text_increase_rounded, size: 22),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(tr('bible_module.font')),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    BiblePill(
                      label: tr('bible_module.font_app'),
                      selected: !_settings.serif,
                      onTap: () => _settings.setSerif(false),
                    ),
                    BiblePill(
                      label: tr('bible_module.font_serif'),
                      labelStyle: GoogleFonts.cormorantGaramond(fontSize: 17),
                      selected: _settings.serif,
                      onTap: () => _settings.setSerif(true),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(tr('bible_module.mode')),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final t in BibleReaderTheme.values)
                      BiblePill(
                        label: tr('bible_module.theme_${t.name}'),
                        selected: _settings.theme == t,
                        onTap: () => _settings.setTheme(t),
                      ),
                  ],
                ),
                if (_hasAudio) ...[
                  const SizedBox(height: AppSpacing.lg),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.download_for_offline_outlined,
                      color: HomeV2.iconAccent(ctx),
                    ),
                    title: Text(tr('bible_module.offline_audio_open')),
                    subtitle: Text(_book(_current.$1)?.name ?? _current.$1),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.pop(ctx);
                      _openOfflineAudio(_t, _current.$1);
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── UI ───────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final p = _settings.palette(context);
    final controller = _controller;
    return Theme(
      data: Theme.of(
        context,
      ).copyWith(brightness: p.isDark ? Brightness.dark : Brightness.light),
      child: Scaffold(
        backgroundColor: p.background,
        appBar: AppBar(
          backgroundColor: p.background,
          surfaceTintColor: Colors.transparent,
          foregroundColor: p.text,
          systemOverlayStyle: p.isDark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          titleSpacing: 0,
          title: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: _openNavigator,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      _title(),
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: p.text,
                      ),
                    ),
                  ),
                  Icon(Icons.expand_more_rounded, color: p.muted),
                ],
              ),
            ),
          ),
          actions: [
            if (_hasAudio)
              _audioLoading
                  ? const Padding(
                      padding: EdgeInsets.all(14),
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : StreamBuilder<PlayerState>(
                      stream: _bus.playerStateStream,
                      builder: (context, snap) {
                        final st = snap.data ?? _bus.playerState;
                        final playing =
                            _isCurrentAudio &&
                            st.playing &&
                            st.processingState != ProcessingState.completed;
                        return IconButton(
                          tooltip: tr('bible_module.audio_listen'),
                          icon: Icon(
                            playing
                                ? Icons.pause_circle_filled_rounded
                                : Icons.headphones_rounded,
                            color: p.accent,
                          ),
                          onPressed: () {
                            final (b, c) = _current;
                            _playChapter(b, c);
                          },
                        );
                      },
                    ),
            TextButton(
              onPressed: () => showBibleTranslationSheet(
                context,
                compareWith: _compareWith,
                onCompare: (v) => setState(() => _compareWith = v),
              ),
              child: Text(
                _t,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: p.accent,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            IconButton(
              tooltip: tr('bible_module.display'),
              icon: Icon(Icons.text_fields_rounded, color: p.text),
              onPressed: _openDisplaySettings,
            ),
          ],
        ),
        body: controller == null
            ? const Center(child: CircularProgressIndicator())
            : PageView.builder(
                controller: controller,
                itemCount: _pages.length,
                onPageChanged: _onPage,
                itemBuilder: (ctx, i) {
                  final (b, c) = _pages[i];
                  final isHl = (b, c) == _highlightPlace;
                  return _ChapterPage(
                    key: ValueKey(
                      '$_t|$b|$c|${_compareWith.join(',')}|${_settings.serif}',
                    ),
                    translation: _t,
                    book: b,
                    bookName: _book(b)?.fullName ?? b,
                    chapter: c,
                    palette: p,
                    fontSize: _settings.fontSize,
                    highlight: isHl ? _highlight : const {},
                    selection: i == _index ? _selection : const {},
                    playingVerse: i == _index ? _playingVerse : null,
                    compareWith: _compareWith,
                    serif: _settings.serif,
                    onVerseTap: (v) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        if (_selection.contains(v)) {
                          _selection.remove(v);
                        } else {
                          _selection.add(v);
                        }
                      });
                    },
                    onOpenLectio: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            LectioScreen(selectedDate: DateTime.now()),
                        settings: const RouteSettings(name: '/lectio'),
                      ),
                    ),
                  );
                },
              ),
        bottomNavigationBar: _selection.isNotEmpty
            ? _SelectionBar(
                palette: p,
                reference: _selectionRef(),
                onCopy: _copy,
                onShare: _share,
                onImage: _shareImage,
                onBookmark: _bookmark,
                onPray: _pray,
                onNote: _addNote,
                onReport: _report,
                onListen: _hasAudio ? _listenFromSelection : null,
                onClose: () => setState(_selection.clear),
              )
            : (_bus.currentId?.startsWith('bible:') ?? false)
            ? _AudioBar(
                palette: p,
                onToggle: _bus.togglePlayPause,
                onDownload: _openOfflineAudio,
                // Zastaví audio a zavrie lištu (bus.stop zruší aktuálne médium).
                onClose: () {
                  _queue.stop();
                  setState(() => _playingVerse = null);
                },
              )
            : null,
      ),
    );
  }
}

// ── Kapitola ───────────────────────────────────────────────────────────────

class _ChapterPage extends StatefulWidget {
  final String translation;
  final String book;
  final String bookName;
  final int chapter;
  final BiblePalette palette;
  final double fontSize;
  final Set<int> highlight;
  final Set<int> selection;
  final Set<String> compareWith;
  final bool serif;
  final ValueChanged<int> onVerseTap;
  final VoidCallback onOpenLectio;

  /// Práve čítaný verš (audio) — zvýraznenie a posun textu za hlasom.
  final int? playingVerse;

  const _ChapterPage({
    super.key,
    required this.translation,
    required this.book,
    required this.bookName,
    required this.chapter,
    required this.palette,
    required this.fontSize,
    required this.highlight,
    required this.selection,
    required this.compareWith,
    required this.serif,
    required this.onVerseTap,
    required this.onOpenLectio,
    this.playingVerse,
  });

  @override
  State<_ChapterPage> createState() => _ChapterPageState();
}

class _ChapterPageState extends State<_ChapterPage> {
  final _repo = BibleRepository.instance;

  bool get _compare => widget.compareWith.any((c) => c != widget.translation);
  BibleChapter? _chapter;
  Map<String, BibleChapter> _others = const {};
  bool _failed = false;
  final Map<int, GlobalKey> _verseKeys = {};
  GlobalKey _keyFor(int verse) => _verseKeys[verse] ??= GlobalKey();

  @override
  void didUpdateWidget(covariant _ChapterPage old) {
    super.didUpdateWidget(old);
    final v = widget.playingVerse;
    if (v != null && v != old.playingVerse) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _followVerse(v));
    }
  }

  /// Posunie text, len ak je čítaný verš mimo obrazovky (nech človek môže
  /// listovať sám).
  void _followVerse(int verse) {
    final ctx = _verseKeys[verse]?.currentContext;
    final box = ctx?.findRenderObject() as RenderBox?;
    if (ctx == null || box == null || !box.attached) return;
    final top = box.localToGlobal(Offset.zero).dy;
    final h = MediaQuery.of(context).size.height;
    if (top > 120 && top + box.size.height < h - 180) return;
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.25,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeInOut,
    );
  }

  @override
  void initState() {
    super.initState();
    _chapter = _repo.chapterSync(
      widget.translation,
      widget.book,
      widget.chapter,
    );
    _load();
  }

  Future<void> _load() async {
    _chapter ??= await _repo.chapter(
      widget.translation,
      widget.book,
      widget.chapter,
    );
    if (_compare) {
      final others = <String, BibleChapter>{};
      for (final t in _repo.meta?.translations ?? const <BibleTranslation>[]) {
        if (t.code == widget.translation) continue;
        if (!widget.compareWith.contains(t.code)) continue;
        final ch = await _repo.chapter(t.code, widget.book, widget.chapter);
        if (ch != null) others[t.code] = ch;
      }
      _others = others;
    }
    if (!mounted) return;
    setState(() => _failed = _chapter == null);
    if (widget.highlight.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final first = widget.highlight.reduce((a, b) => a < b ? a : b);
        final ctx = _verseKeys[first]?.currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(
            ctx,
            alignment: 0.12,
            duration: const Duration(milliseconds: 400),
          );
        }
      });
    }
  }

  bool get _isTodayLectio {
    final ref = BibleRef.parse(_repo.todayLectioRef);
    return ref != null &&
        ref.book.toLowerCase() == widget.book.toLowerCase() &&
        ref.chapter == widget.chapter;
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final ch = _chapter;
    if (ch == null) {
      if (!_failed) return const Center(child: CircularProgressIndicator());
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tr('bible_module.load_error'),
                textAlign: TextAlign.center,
                style: TextStyle(color: p.text),
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton(
                onPressed: () {
                  setState(() => _failed = false);
                  _load();
                },
                child: Text(tr('bible_module.retry')),
              ),
            ],
          ),
        ),
      );
    }

    // Predvolene písmo appky (ako text lectia); „Knižné“ = Cormorant Garamond.
    // Cormorant je opticky menší → písmo appky v pomere 0,86 (21 → 18 ako lectio).
    final baseSize = widget.serif ? widget.fontSize : widget.fontSize * 0.86;
    final verseStyle = widget.serif
        ? GoogleFonts.cormorantGaramond(
            fontSize: baseSize,
            height: 1.5,
            fontWeight: FontWeight.w500,
            color: p.text,
          )
        : TextStyle(fontSize: baseSize, height: 1.7, color: p.text);
    final numberStyle = TextStyle(
      fontSize: baseSize * (widget.serif ? 0.55 : 0.62),
      fontWeight: FontWeight.w700,
      color: p.accent,
      fontFeatures: const [FontFeature.superscripts()],
    );
    final headingsBefore = <int, List<String>>{};
    for (final h in ch.headings) {
      (headingsBefore[h.beforeVerse] ??= []).add(h.title);
    }
    final bm = BibleBookmarks.instance;

    final children = <Widget>[
      Text(
        widget.bookName.toUpperCase(),
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 11,
          letterSpacing: 2,
          fontWeight: FontWeight.w600,
          color: p.muted,
        ),
      ),
      const SizedBox(height: 4),
      Text(
        widget.chapter == 0 ? tr('bible_module.prologue') : '${widget.chapter}',
        textAlign: TextAlign.center,
        style: widget.serif
            ? GoogleFonts.cormorantGaramond(
                fontSize: 44,
                fontWeight: FontWeight.w600,
                color: p.accent,
                height: 1.1,
              )
            : GoogleFonts.playfairDisplay(
                fontSize: 38,
                fontWeight: FontWeight.w700,
                color: p.accent,
                height: 1.15,
              ),
      ),
      const SizedBox(height: AppSpacing.md),
      if (_isTodayLectio)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: Material(
            color: p.highlight,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: widget.onOpenLectio,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Icon(Icons.wb_twilight_rounded, color: p.accent, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        tr('bible_module.lectio_banner'),
                        style: TextStyle(color: p.text, fontSize: 14),
                      ),
                    ),
                    Text(
                      tr('bible_module.open_lectio'),
                      style: TextStyle(
                        color: p.accent,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
    ];

    for (final v in ch.verses) {
      for (final h in headingsBefore[v.number] ?? const <String>[]) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: 18, bottom: 8),
            child: Text(
              // Kapitálky jednotne vo všetkých prekladoch (SSV má nadpisy
              // často verzálkami, ostatné nie).
              h.toUpperCase(),
              style: widget.serif
                  ? GoogleFonts.cormorantGaramond(
                      fontSize: widget.fontSize * 0.72,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.4,
                      color: p.accent,
                      height: 1.3,
                    )
                  : TextStyle(
                      fontSize: baseSize * 0.68,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                      color: p.accent,
                      height: 1.4,
                    ),
            ),
          ),
        );
      }
      final selected = widget.selection.contains(v.number);
      final highlighted = widget.highlight.contains(v.number);
      final playing = widget.playingVerse == v.number;
      final bookmarked = bm.isBookmarked(
        widget.translation,
        widget.book,
        widget.chapter,
        v.number,
      );
      final others = _compare
          ? [
              for (final e in _others.entries)
                for (final ov in e.value.verses)
                  if (ov.number == v.number) (e.key, ov.text),
            ]
          : const <(String, String)>[];

      children.add(
        GestureDetector(
          key: _keyFor(v.number),
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onVerseTap(v.number),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            margin: const EdgeInsets.symmetric(vertical: 1),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: selected
                  ? p.selection
                  : playing
                  ? p.accent.withValues(alpha: 0.14)
                  : highlighted
                  ? p.highlight
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: '${v.number} ', style: numberStyle),
                      if (bookmarked)
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: Icon(
                              Icons.bookmark_rounded,
                              size: widget.fontSize * 0.6,
                              color: HomeV2.gold,
                            ),
                          ),
                        ),
                      TextSpan(text: v.text),
                    ],
                  ),
                  style: verseStyle,
                ),
                for (final (code, text) in others)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 6),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '$code  ',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: p.accent,
                              letterSpacing: 0.5,
                            ),
                          ),
                          TextSpan(text: text),
                        ],
                      ),
                      style: verseStyle.copyWith(
                        fontSize: baseSize * 0.86,
                        color: p.muted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    children.add(const SizedBox(height: 120));

    return Scrollbar(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          0,
        ),
        child: Center(
          child: ConstrainedBox(
            // Na tablete čitateľná šírka riadku.
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ),
    );
  }
}

// ── Spodné lišty ───────────────────────────────────────────────────────────

class _SelectionBar extends StatelessWidget {
  final BiblePalette palette;
  final String reference;
  final VoidCallback onCopy, onShare, onImage, onBookmark, onPray, onClose;
  final VoidCallback onNote;
  final VoidCallback onReport;

  /// „Vypočuť od tohto verša“ — len ak má kapitola audio.
  final VoidCallback? onListen;

  const _SelectionBar({
    required this.palette,
    required this.reference,
    required this.onCopy,
    required this.onShare,
    required this.onImage,
    required this.onBookmark,
    required this.onPray,
    required this.onNote,
    required this.onClose,
    required this.onReport,
    this.onListen,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    // Akcie sa posúvajú do strany (Dušan 7. 12.: 7–8 akcií bolo natesno).
    // Pevná šírka ~4,6 akcie na telefóne → posledná vytŕča a je vidno, že
    // sa dá posúvať.
    final itemW = (MediaQuery.sizeOf(context).width - 16) / 4.6;
    Widget action(IconData icon, String label, VoidCallback onTap) => SizedBox(
      width: itemW.clamp(64.0, 96.0),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: p.accent),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: p.text),
              ),
            ],
          ),
        ),
      ),
    );
    return Container(
      decoration: BoxDecoration(
        color: p.isDark ? const Color(0xFF151A2A) : Colors.white,
        boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 16)],
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      reference,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: p.text,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: tr('error_report.tooltip'),
                    icon: const Icon(Icons.flag_outlined, color: kReportRed),
                    onPressed: onReport,
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: p.muted),
                    onPressed: onClose,
                  ),
                ],
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    action(Icons.copy_rounded, tr('bible_module.copy'), onCopy),
                    action(
                      Icons.ios_share_rounded,
                      tr('bible_module.share'),
                      onShare,
                    ),
                    action(
                      Icons.image_outlined,
                      tr('bible_module.share_image'),
                      onImage,
                    ),
                    action(
                      Icons.bookmark_add_outlined,
                      tr('bible_module.bookmark'),
                      onBookmark,
                    ),
                    action(
                      Icons.edit_note_rounded,
                      tr('bible_module.note'),
                      onNote,
                    ),
                    action(
                      Icons.favorite_border_rounded,
                      tr('bible_module.pray'),
                      onPray,
                    ),
                    if (onListen != null)
                      action(
                        Icons.headphones_rounded,
                        tr('bible_module.listen_from'),
                        onListen!,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AudioBar extends StatelessWidget {
  final BiblePalette palette;
  final VoidCallback onToggle;
  final VoidCallback onClose;

  /// Stiahnuť práve počúvanú knihu na počúvanie offline (preklad, kniha).
  final void Function(String t, String book) onDownload;
  const _AudioBar({
    required this.palette,
    required this.onToggle,
    required this.onClose,
    required this.onDownload,
  });

  String _fmt(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final bus = MediaPlayerBus.instance;
    final id = bus.currentId ?? '';
    final parts = id.split(':');
    final book = parts.length > 3
        ? BibleRepository.instance.meta?.book(parts[2])
        : null;
    final title = parts.length > 3
        ? '${book?.name ?? parts[2]} ${bibleChapterLabel(int.tryParse(parts[3]) ?? 0)}'
        : '';
    return Container(
      decoration: BoxDecoration(
        color: p.isDark ? const Color(0xFF151A2A) : Colors.white,
        boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 16)],
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: StreamBuilder<Duration>(
            stream: bus.positionStream,
            builder: (context, snap) {
              final pos = snap.data ?? Duration.zero;
              final dur = bus.duration ?? Duration.zero;
              final max = dur.inMilliseconds.toDouble();
              return Row(
                children: [
                  Icon(Icons.headphones_rounded, color: p.accent, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: p.text,
                          ),
                        ),
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 2,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 5,
                            ),
                            overlayShape: SliderComponentShape.noOverlay,
                            activeTrackColor: p.accent,
                            thumbColor: p.accent,
                            inactiveTrackColor: p.muted.withValues(alpha: 0.3),
                          ),
                          child: Slider(
                            min: 0,
                            max: max > 0 ? max : 1,
                            value: max > 0
                                ? pos.inMilliseconds.toDouble().clamp(0, max)
                                : 0,
                            onChanged: max > 0
                                ? (v) => bus.seek(
                                    Duration(milliseconds: v.round()),
                                  )
                                : null,
                          ),
                        ),
                        Text(
                          '${_fmt(pos)} / ${_fmt(dur)}',
                          style: TextStyle(fontSize: 11, color: p.muted),
                        ),
                      ],
                    ),
                  ),
                  StreamBuilder<PlayerState>(
                    stream: bus.playerStateStream,
                    builder: (context, s) {
                      final st = s.data ?? bus.playerState;
                      final playing =
                          st.playing &&
                          st.processingState != ProcessingState.completed;
                      return IconButton(
                        iconSize: 40,
                        icon: Icon(
                          playing
                              ? Icons.pause_circle_filled_rounded
                              : Icons.play_circle_fill_rounded,
                          color: p.accent,
                        ),
                        onPressed: onToggle,
                      );
                    },
                  ),
                  if (parts.length > 3)
                    IconButton(
                      tooltip: tr('bible_module.offline_audio_open'),
                      icon: Icon(
                        BibleAudioOffline.instance.downloadedChapters(
                                  parts[1],
                                  parts[2],
                                ) >
                                0
                            ? Icons.download_done_rounded
                            : Icons.download_for_offline_outlined,
                        color: p.muted,
                      ),
                      onPressed: () => onDownload(parts[1], parts[2]),
                    ),
                  IconButton(
                    tooltip: tr('bible_module.audio_close'),
                    icon: Icon(Icons.close_rounded, color: p.muted),
                    onPressed: onClose,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
