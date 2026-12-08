import '../../services/media_player_bus.dart';
import '../bible_audio_queue.dart';
import '../widgets/bible_now_playing_card.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../shared/app_spacing.dart';
import '../../widgets/home_v2/home_v2_tokens.dart';
import '../bible_models.dart';
import '../bible_repository.dart';
import '../bible_text.dart';
import '../widgets/bible_book_picker.dart';
import '../widgets/bible_hero.dart';
import '../widgets/bible_settings_sheet.dart';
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
              // Výber prekladu (Dušan 8. 12.: nie ako karta nad knihami,
              // ale ozubené koliesko v hlavičke).
              BibleHeroAction(
                icon: Icons.settings_outlined,
                tooltip: tr('settings'),
                onTap: meta == null ? null : () => _openSettings(meta),
              ),
            ],
            subtitle: meta == null ? null : _translationSubtitle(context, meta),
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
    // Pokračovať — jedna karta, v nej naposledy čítané/počúvané knihy
    // (najviac 5, Dušan 8. 12.: dve karty pod sebou boli škaredé).
    final recent = _repo.recentPlaces
        .where((p) => meta.book(p.book) != null)
        .toList();
    if (recent.isNotEmpty) {
      out.add(
        _ContinueCard(
          rows: [
            for (final p in recent)
              (
                place: p,
                title:
                    '${meta.book(p.book)!.name} ${bibleChapterLabel(p.chapter)}',
                pausedAt: _pausedAt(p),
              ),
          ],
          onOpen: (p) => _open(p.book, p.chapter),
          onRemove: _repo.removeRecent,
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
    return out;
  }

  /// Čas, kde sa počúvanie kapitoly zastavilo (null = nepočúvaná / od začiatku).
  Duration? _pausedAt(BiblePlace p) => BibleAudioQueue.instance
      .resumePositionFor(bibleAudioId(p.translation, p.book, p.chapter));

  /// Ozubené koliesko: preklad + zobrazenie (písmo, farby) na jednom mieste.
  void _openSettings(BibleMeta meta) {
    showBibleSettingsSheet(
      context,
      title: tr('settings'),
      top: (ctx, p) => [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.translate_rounded, color: p.accent),
          title: Text(
            tr('bible_module.translation'),
            style: TextStyle(color: p.text),
          ),
          subtitle: Text(
            meta.translation(_repo.translation)?.name ?? _repo.translation,
            style: TextStyle(color: p.muted),
          ),
          trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
          onTap: () {
            Navigator.pop(ctx);
            showBibleTranslationSheet(context);
          },
        ),
        const SizedBox(height: AppSpacing.md),
      ],
    );
  }

  /// Názov prekladu pod nadpisom — ťuknutím sa otvorí výber prekladu.
  Widget _translationSubtitle(BuildContext context, BibleMeta meta) {
    final t = meta.translation(_repo.translation);
    final muted = HomeV2.textMuted(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => showBibleTranslationSheet(context),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              t?.name ?? _repo.translation,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, color: muted),
            ),
          ),
          if (_repo.isDownloaded(_repo.translation)) ...[
            const SizedBox(width: 6),
            Icon(
              Icons.offline_pin_rounded,
              size: 16,
              color: HomeV2.iconAccent(context),
            ),
          ],
        ],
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

String _mmss(Duration d) =>
    '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

typedef _ContinueRow = ({BiblePlace place, String title, Duration? pausedAt});

/// „Pokračovať v čítaní“ — jedna karta, riadok na knihu (najnovšia hore,
/// výraznejšia). Riadok potiahnutím do strany odstránite.
/// Zbalená (predvolene) ukazuje len hlavičku; ťuknutím sa rozbalí zoznam
/// (Dušan 8. 12.: „celé by som to schoval“). Stav sa pamätá.
class _ContinueCard extends StatefulWidget {
  final List<_ContinueRow> rows;
  final void Function(BiblePlace) onOpen;
  final void Function(BiblePlace) onRemove;
  const _ContinueCard({
    required this.rows,
    required this.onOpen,
    required this.onRemove,
  });

  @override
  State<_ContinueCard> createState() => _ContinueCardState();
}

class _ContinueCardState extends State<_ContinueCard> {
  static const _kExpanded = 'bible.recent_expanded';
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      final v = p.getBool(_kExpanded) ?? false;
      if (mounted && v != _expanded) setState(() => _expanded = v);
    });
  }

  void _toggle() {
    setState(() => _expanded = !_expanded);
    SharedPreferences.getInstance().then(
      (p) => p.setBool(_kExpanded, _expanded),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.rows;
    final accent = HomeV2.iconAccent(context);
    final muted = HomeV2.textMuted(context);
    final visible = _expanded ? rows.length : 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Material(
        color: HomeV2.card(context),
        borderRadius: BorderRadius.circular(HomeV2.radiusSm),
        clipBehavior: Clip.antiAlias,
        child: AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: _toggle,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md,
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.history_rounded, size: 22, color: accent),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Text(
                          tr('bible_module.continue'),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: HomeV2.textDark(context),
                          ),
                        ),
                      ),
                      Text(
                        '${rows.length}',
                        style: TextStyle(fontSize: 13, color: muted),
                      ),
                      const SizedBox(width: 4),
                      AnimatedRotation(
                        turns: _expanded ? 0.5 : 0,
                        duration: const Duration(milliseconds: 220),
                        child: Icon(
                          Icons.expand_more_rounded,
                          size: 22,
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              for (var i = 0; i < visible; i++) ...[
                if (i <= 1)
                  Divider(
                    height: 1,
                    indent: AppSpacing.lg,
                    endIndent: AppSpacing.lg,
                    color: muted.withValues(alpha: 0.2),
                  ),
                Dismissible(
                  key: ValueKey('recent_${rows[i].place.book}'),
                  onDismissed: (_) => widget.onRemove(rows[i].place),
                  background: Container(color: accent.withValues(alpha: 0.08)),
                  child: _row(context, rows[i], first: i == 0, accent: accent),
                ),
              ],
              if (visible > 0) const SizedBox(height: AppSpacing.xs),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(
    BuildContext context,
    _ContinueRow r, {
    required bool first,
    required Color accent,
  }) {
    final box = first ? 42.0 : 32.0;
    return InkWell(
      onTap: () => widget.onOpen(r.place),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          first ? AppSpacing.sm : 10,
          AppSpacing.md,
          first ? AppSpacing.md : 10,
        ),
        child: Row(
          children: [
            Container(
              width: box,
              height: box,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(first ? 12 : 9),
              ),
              child: Icon(
                r.pausedAt != null
                    ? Icons.headphones_rounded
                    : Icons.auto_stories_rounded,
                color: accent,
                size: first ? 24 : 18,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                r.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: first
                    ? HomeV2.serifTitle(
                        context,
                        size: 18,
                        weight: FontWeight.w600,
                      )
                    : TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: HomeV2.textDark(context),
                      ),
              ),
            ),
            if (r.pausedAt != null)
              Padding(
                padding: const EdgeInsets.only(left: AppSpacing.sm),
                child: Text(
                  _mmss(r.pausedAt!),
                  style: TextStyle(
                    fontSize: 13,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: HomeV2.textMuted(context),
                  ),
                ),
              ),
            Icon(Icons.chevron_right_rounded, color: HomeV2.textMuted(context)),
          ],
        ),
      ),
    );
  }
}
