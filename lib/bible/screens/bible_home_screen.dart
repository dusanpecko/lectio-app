import '../../services/media_player_bus.dart';
import '../bible_audio_queue.dart';
import '../widgets/bible_now_playing_card.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../shared/app_spacing.dart';
import '../../widgets/home_v2/home_v2_tokens.dart';
import '../bible_models.dart';
import '../bible_repository.dart';
import '../bible_text.dart';
import '../widgets/bible_book_picker.dart';
import '../widgets/bible_hero.dart';
import '../widgets/bible_translation_sheet.dart';
import 'bible_bookmarks_screen.dart';
import 'bible_reader_screen.dart';
import 'bible_search_screen.dart';

/// Úvod Biblie (záložka v spodnom menu + dlaždica na home, len SK).
class BibleHomeScreen extends StatefulWidget {
  const BibleHomeScreen({super.key});

  @override
  State<BibleHomeScreen> createState() => _BibleHomeScreenState();
}

class _BibleHomeScreenState extends State<BibleHomeScreen> {
  final _repo = BibleRepository.instance;
  bool _metaFailed = false;

  @override
  void initState() {
    super.initState();
    _repo.addListener(_onRepo);
    BibleAudioQueue.instance.addListener(_onRepo); // čas pauzy v „Naposledy“
    _start();
  }

  Future<void> _start() async {
    await _repo.init();
    if (!mounted) return;
    setState(() => _metaFailed = _repo.meta == null);
    if (_repo.meta != null) await _repo.ensureDefaultDownloaded();
  }

  Future<void> _retry() async {
    setState(() => _metaFailed = false);
    final ok = await _repo.refreshMeta();
    if (!mounted) return;
    setState(() => _metaFailed = !ok);
    if (ok) await _repo.ensureDefaultDownloaded();
  }

  @override
  void dispose() {
    _repo.removeListener(_onRepo);
    BibleAudioQueue.instance.removeListener(_onRepo);
    super.dispose();
  }

  void _onRepo() {
    if (mounted) setState(() {});
  }

  void _open(String book, int chapter, {Set<int> highlight = const {}}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BibleReaderScreen(
          book: book,
          chapter: chapter,
          highlight: highlight,
        ),
        settings: const RouteSettings(name: '/bible/reader'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final meta = _repo.meta;
    return Scaffold(
      backgroundColor: HomeV2.background(context),
      body: Column(
        children: [
          BibleHero(
            title: tr('bible_module.title'),
            actions: [
              BibleHeroAction(
                icon: Icons.search_rounded,
                tooltip: tr('bible_module.search'),
                onTap: meta == null
                    ? null
                    : () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const BibleSearchScreen(),
                          settings: const RouteSettings(name: '/bible/search'),
                        ),
                      ),
              ),
              BibleHeroAction(
                icon: Icons.bookmarks_outlined,
                tooltip: tr('bible_module.bookmarks'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const BibleBookmarksScreen(),
                    settings: const RouteSettings(name: '/bible/bookmarks'),
                  ),
                ),
              ),
            ],
          ),
          Expanded(
            child: meta == null
                ? _emptyState(context)
                : ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      0,
                      AppSpacing.lg,
                      AppSpacing.xxl,
                    ),
                    children: [
                      ..._shortcuts(context, meta),
                      ..._recent(context, meta),
                      _translationRow(context, meta),
                      _offlineBanner(context),
                      const SizedBox(height: AppSpacing.lg),
                      BibleBookPicker(
                        // Pri zmene prekladu sa zoznam kapitol prepočíta.
                        key: ValueKey(_repo.translation),
                        meta: meta,
                        translation: _repo.translation,
                        onPick: (b, c) => _open(b.code, c),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      Text(
                        meta.translation(_repo.translation)?.attribution ?? '',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: HomeV2.textMuted(context),
                        ),
                      ),
                    ],
                  ),
          ),
          // Hrá kapitola Biblie → prehrávač dole (aj keď čítačka už je zavretá).
          ListenableBuilder(
            listenable: Listenable.merge([
              MediaPlayerBus.instance,
              BibleAudioQueue.instance,
            ]),
            builder: (context, _) => isBibleAudioActive(MediaPlayerBus.instance)
                ? const SafeArea(
                    top: false,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.sm,
                        AppSpacing.lg,
                        AppSpacing.sm,
                      ),
                      child: BibleNowPlayingCard(),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(BuildContext context) {
    if (!_metaFailed) {
      return const Center(child: CircularProgressIndicator());
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.wifi_off_rounded,
              size: 40,
              color: HomeV2.textMuted(context),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(tr('bible_module.meta_error'), textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              onPressed: _retry,
              child: Text(tr('bible_module.retry')),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _shortcuts(BuildContext context, BibleMeta meta) {
    final out = <Widget>[];
    final last = _repo.lastPlace;
    final lastBook = last != null ? meta.book(last.book) : null;
    if (last != null && lastBook != null) {
      out.add(
        _ShortcutCard(
          icon: Icons.auto_stories_rounded,
          label: _pausedLabel(tr('bible_module.continue'), last),
          title: '${lastBook.name} ${bibleChapterLabel(last.chapter)}',
          onTap: () => _open(last.book, last.chapter),
          onDismiss: _repo.clearLastPlace,
        ),
      );
    }
    final ref = _repo.showTodayLectio
        ? BibleRef.parse(_repo.todayLectioRef)
        : null;
    final refBook = ref != null ? meta.book(ref.book) : null;
    if (ref != null && refBook != null) {
      out.add(
        _ShortcutCard(
          icon: Icons.wb_twilight_rounded,
          label: tr('bible_module.today_lectio'),
          title: _repo.todayLectioRef!.trim(),
          gold: true,
          onTap: () => _open(refBook.code, ref.chapter, highlight: ref.verses),
          onDismiss: _repo.dismissTodayLectio,
        ),
      );
    }
    if (out.isNotEmpty) out.add(const SizedBox(height: AppSpacing.md));
    return out;
  }

  /// Čas, kde sa počúvanie kapitoly zastavilo (null = nepočúvaná / od začiatku).
  Duration? _pausedAt(BiblePlace p) => BibleAudioQueue.instance
      .resumePositionFor(bibleAudioId(p.translation, p.book, p.chapter));

  String _pausedLabel(String label, BiblePlace p) {
    final at = _pausedAt(p);
    return at == null
        ? label
        : '$label · ${tr('bible_module.paused_at', args: [_mmss(at)])}';
  }

  static String _mmss(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  /// Naposledy čítané a počúvané (8. 12. 2026) — jedna položka na knihu,
  /// najviac 5; prvá je karta „Pokračovať“ hore, tu ostatné.
  List<Widget> _recent(BuildContext context, BibleMeta meta) {
    final rest = _repo.recentPlaces
        .skip(1)
        .where((p) => meta.book(p.book) != null)
        .toList();
    if (rest.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Text(
          tr('bible_module.recent'),
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: HomeV2.textDark(context),
          ),
        ),
      ),
      for (final p in rest)
        _ShortcutCard(
          icon: _pausedAt(p) != null
              ? Icons.headphones_rounded
              : Icons.auto_stories_rounded,
          label: _pausedLabel(tr('bible_module.continue'), p),
          title: '${meta.book(p.book)!.name} ${bibleChapterLabel(p.chapter)}',
          onTap: () => _open(p.book, p.chapter),
          onDismiss: () => _repo.removeRecent(p),
        ),
      const SizedBox(height: AppSpacing.md),
    ];
  }

  Widget _translationRow(BuildContext context, BibleMeta meta) {
    final t = meta.translation(_repo.translation);
    return Material(
      color: HomeV2.card(context),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => showBibleTranslationSheet(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: 12,
          ),
          child: Row(
            children: [
              Icon(Icons.translate_rounded, color: HomeV2.iconAccent(context)),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('bible_module.translation'),
                      style: TextStyle(
                        fontSize: 12,
                        color: HomeV2.textMuted(context),
                      ),
                    ),
                    Text(
                      t?.name ?? _repo.translation,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: HomeV2.textDark(context),
                      ),
                    ),
                  ],
                ),
              ),
              if (_repo.isDownloaded(_repo.translation))
                Icon(
                  Icons.offline_pin_rounded,
                  size: 20,
                  color: HomeV2.iconAccent(context),
                ),
              Icon(Icons.expand_more_rounded, color: HomeV2.textMuted(context)),
            ],
          ),
        ),
      ),
    );
  }

  /// Prvé stiahnutie SSV — nech človek vie, prečo chvíľu čaká na hľadanie.
  Widget _offlineBanner(BuildContext context) {
    final d = _repo.downloadOf(BibleRepository.defaultTranslation);
    if (d == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('bible_module.preparing_offline'),
            style: TextStyle(fontSize: 12, color: HomeV2.textMuted(context)),
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: d.progress,
            minHeight: 3,
            borderRadius: BorderRadius.circular(2),
          ),
        ],
      ),
    );
  }
}

class _ShortcutCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String title;
  final bool gold;
  final VoidCallback onTap;

  /// Voliteľné „X“ — skryje kartu.
  final VoidCallback? onDismiss;

  const _ShortcutCard({
    required this.icon,
    required this.label,
    required this.title,
    required this.onTap,
    this.gold = false,
    this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final accent = gold ? HomeV2.gold : HomeV2.iconAccent(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Material(
        color: HomeV2.card(context),
        borderRadius: BorderRadius.circular(HomeV2.radiusSm),
        child: InkWell(
          borderRadius: BorderRadius.circular(HomeV2.radiusSm),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: accent),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 12,
                          color: HomeV2.textMuted(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        title,
                        style: HomeV2.serifTitle(
                          context,
                          size: 18,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onDismiss != null)
                  IconButton(
                    tooltip: tr('bible_module.dismiss'),
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: HomeV2.textMuted(context),
                    ),
                    onPressed: onDismiss,
                  )
                else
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
