import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../shared/app_spacing.dart';
import '../../widgets/home_v2/home_v2_tokens.dart';
import '../bible_models.dart';
import '../bible_reader_settings.dart';
import '../bible_repository.dart';
import '../bible_text.dart';
import '../widgets/bible_book_picker.dart';
import '../widgets/bible_hero.dart';
import 'bible_reader_screen.dart';

/// Hľadanie v stiahnutom preklade (bez diakritiky, všetky slová musia byť
/// vo verši). Výsledky zoskupené po knihách, text v písme čítačky.
class BibleSearchScreen extends StatefulWidget {
  const BibleSearchScreen({super.key});

  @override
  State<BibleSearchScreen> createState() => _BibleSearchScreenState();
}

class _BibleSearchScreenState extends State<BibleSearchScreen> {
  static const _limit = 300;
  final _repo = BibleRepository.instance;
  final _controller = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;
  List<BibleSearchHit>? _hits;
  bool _loading = false;
  bool _needsDownload = false;

  /// null = celé Písmo, false = SZ, true = NZ.
  bool? _scope;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _repo.addListener(_onRepo);
    // Písmo výsledkov podľa nastavenia čítačky (ak čítačka ešte nebola otvorená).
    BibleReaderSettings.instance.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _repo.removeListener(_onRepo);
    _debounce?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onRepo() {
    if (!mounted) return;
    // Preklad sa medzitým stiahol → zopakuj hľadanie.
    if (_needsDownload && _repo.isDownloaded(_repo.translation)) {
      _run();
    } else {
      setState(() {});
    }
  }

  void _onChanged(String _) {
    setState(() {}); // tlačidlo vymazať
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _run);
  }

  void _searchFor(String q) {
    _controller.text = q;
    _controller.selection = TextSelection.collapsed(offset: q.length);
    _focus.unfocus();
    _run();
  }

  Future<void> _run() async {
    final q = _controller.text.trim();
    final seq = ++_seq;
    if (q.length < 2) {
      setState(() {
        _hits = null;
        _loading = false;
        _needsDownload = false;
      });
      return;
    }
    setState(() => _loading = true);
    final hits = await _repo.search(
      _repo.translation,
      q,
      limit: _limit,
      newTestament: _scope,
    );
    if (!mounted || seq != _seq) return;
    setState(() {
      _loading = false;
      _needsDownload = hits == null;
      _hits = hits;
    });
  }

  @override
  Widget build(BuildContext context) {
    final words = normalizeForSearch(
      _controller.text,
    ).split(RegExp(r'\s+')).where((w) => w.length >= 2).toList();
    return Scaffold(
      backgroundColor: HomeV2.background(context),
      body: Column(
        children: [
          BibleHero(
            title: tr('bible_module.search'),
            subtitle: Text(
              _repo.meta?.translation(_repo.translation)?.name ??
                  _repo.translation,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: HomeV2.textMuted(context),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: Column(
              children: [
                _searchField(context),
                const SizedBox(height: AppSpacing.md),
                _scopeSwitch(context),
              ],
            ),
          ),
          AnimatedOpacity(
            opacity: _loading ? 1 : 0,
            duration: const Duration(milliseconds: 150),
            child: const LinearProgressIndicator(minHeight: 2),
          ),
          Expanded(child: _body(context, words)),
        ],
      ),
    );
  }

  Widget _searchField(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: HomeV2.card(context),
        borderRadius: BorderRadius.circular(HomeV2.radiusSm),
        boxShadow: HomeV2.softShadowSm(context),
      ),
      child: TextField(
        controller: _controller,
        focusNode: _focus,
        autofocus: true,
        textInputAction: TextInputAction.search,
        onChanged: _onChanged,
        onSubmitted: (_) => _run(),
        style: TextStyle(fontSize: 15, color: HomeV2.textDark(context)),
        decoration: InputDecoration(
          hintText: tr('bible_module.search_hint'),
          hintStyle: TextStyle(color: HomeV2.textMuted(context)),
          filled: true,
          fillColor: Colors.transparent,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(HomeV2.radiusSm),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(HomeV2.radiusSm),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(HomeV2.radiusSm),
            borderSide: BorderSide(color: HomeV2.primary, width: 1.5),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 16,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            color: HomeV2.iconAccent(context),
          ),
          suffixIcon: _controller.text.isEmpty
              ? null
              : IconButton(
                  icon: Icon(
                    Icons.clear_rounded,
                    color: HomeV2.textMuted(context),
                  ),
                  onPressed: () {
                    _controller.clear();
                    _focus.requestFocus();
                    _run();
                  },
                ),
        ),
      ),
    );
  }

  Widget _scopeSwitch(BuildContext context) {
    Widget seg(String label, bool? value) {
      final active = _scope == value;
      return Expanded(
        child: GestureDetector(
          onTap: () {
            if (active) return;
            setState(() => _scope = value);
            _run();
          },
          child: AnimatedContainer(
            duration: HomeV2.anim,
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(
              color: active ? HomeV2.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(11),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: active ? Colors.white : HomeV2.textMuted(context),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: HomeV2.card(context),
        borderRadius: BorderRadius.circular(14),
        boxShadow: HomeV2.softShadowSm(context),
      ),
      child: Row(
        children: [
          seg(tr('bible_module.search_all'), null),
          seg(tr('bible_module.search_ot'), false),
          seg(tr('bible_module.search_nt'), true),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, List<String> words) {
    if (_needsDownload) {
      final dl = _repo.downloadOf(_repo.translation);
      final bytes =
          _repo.meta?.translation(_repo.translation)?.bundleBytes ?? 0;
      return _message(
        context,
        icon: Icons.download_for_offline_outlined,
        text: tr('bible_module.search_needs_download'),
        action: dl != null
            ? SizedBox(
                width: 200,
                child: LinearProgressIndicator(
                  value: dl.progress,
                  borderRadius: BorderRadius.circular(2),
                ),
              )
            : FilledButton.icon(
                icon: const Icon(Icons.download_rounded),
                label: Text(
                  tr(
                    'bible_module.download',
                    args: [(bytes / 1048576).toStringAsFixed(1)],
                  ),
                ),
                onPressed: () => _repo.download(_repo.translation),
              ),
      );
    }
    final hits = _hits;
    if (hits == null) return _intro(context);
    if (hits.isEmpty) {
      return _message(
        context,
        icon: Icons.search_off_rounded,
        text: tr('bible_module.search_empty'),
      );
    }

    // Zoskupenie po knihách (výsledky sú v kanonickom poradí).
    final meta = _repo.meta;
    final counts = <String, int>{};
    for (final h in hits) {
      counts[h.book] = (counts[h.book] ?? 0) + 1;
    }
    final items = <Object>[];
    String? lastBook;
    for (final h in hits) {
      if (h.book != lastBook) {
        lastBook = h.book;
        items.add(_BookHeader(h.book, counts[h.book]!));
      }
      items.add(h);
    }

    return ListView.builder(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      itemCount: items.length + 1,
      itemBuilder: (ctx, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: 2),
            child: Text(
              hits.length >= _limit
                  ? tr('bible_module.search_limit', args: ['$_limit'])
                  : tr('bible_module.search_count', args: ['${hits.length}']),
              style: TextStyle(fontSize: 12, color: HomeV2.textMuted(ctx)),
            ),
          );
        }
        final item = items[i - 1];
        if (item is _BookHeader) {
          return Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.lg,
              bottom: AppSpacing.sm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    (meta?.book(item.book)?.name ?? item.book).toUpperCase(),
                    style: TextStyle(
                      fontSize: 12,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w700,
                      color: HomeV2.iconAccent(ctx),
                    ),
                  ),
                ),
                Text(
                  '${item.count}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: HomeV2.textMuted(ctx),
                  ),
                ),
              ],
            ),
          );
        }
        final h = item as BibleSearchHit;
        final name = meta?.book(h.book)?.name ?? h.book;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: HomeV2.card(ctx),
            borderRadius: BorderRadius.circular(HomeV2.radiusSm),
            child: InkWell(
              borderRadius: BorderRadius.circular(HomeV2.radiusSm),
              onTap: () => Navigator.push(
                ctx,
                MaterialPageRoute(
                  builder: (_) => BibleReaderScreen(
                    book: h.book,
                    chapter: h.chapter,
                    highlight: {h.verse},
                  ),
                  settings: const RouteSettings(name: '/bible/reader'),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$name ${bibleChapterLabel(h.chapter)}, ${h.verse}',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                              color: HomeV2.iconAccent(ctx),
                            ),
                          ),
                          const SizedBox(height: 4),
                          _Highlighted(text: h.text, words: words),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 4, top: 2),
                      child: Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: HomeV2.textMuted(ctx).withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Úvod pred hľadaním: vysvetlenie + tipy na ťuknutie.
  Widget _intro(BuildContext context) {
    final tips = tr(
      'bible_module.search_suggestions',
    ).split('|').where((t) => t.trim().isNotEmpty);
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: HomeV2.primary.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.auto_stories_rounded,
              size: 30,
              color: HomeV2.iconAccent(context),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          _controller.text.trim().length == 1
              ? tr('bible_module.search_short')
              : tr('bible_module.search_intro'),
          textAlign: TextAlign.center,
          style: TextStyle(color: HomeV2.textMuted(context), height: 1.5),
        ),
        const SizedBox(height: AppSpacing.xl),
        Text(
          tr('bible_module.search_try').toUpperCase(),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            letterSpacing: 1.4,
            fontWeight: FontWeight.w700,
            color: HomeV2.textMuted(context),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in tips)
              ActionChip(
                label: Text(
                  t,
                  style: GoogleFonts.cormorantGaramond(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    fontStyle: FontStyle.italic,
                    color: HomeV2.textDark(context),
                  ),
                ),
                backgroundColor: HomeV2.card(context),
                side: BorderSide(color: HomeV2.primary.withValues(alpha: 0.15)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                onPressed: () => _searchFor(t),
              ),
          ],
        ),
      ],
    );
  }

  Widget _message(
    BuildContext context, {
    required IconData icon,
    required String text,
    Widget? action,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: HomeV2.textMuted(context)),
            const SizedBox(height: AppSpacing.md),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(color: HomeV2.textMuted(context), height: 1.5),
            ),
            if (action != null) ...[
              const SizedBox(height: AppSpacing.lg),
              action,
            ],
          ],
        ),
      ),
    );
  }
}

class _BookHeader {
  final String book;
  final int count;
  const _BookHeader(this.book, this.count);
}

/// Zvýraznenie nájdených slov (porovnanie po normalizácii — dĺžka textu sa
/// normalizáciou nemení, takže indexy sedia). Písmo ako v čítačke.
class _Highlighted extends StatelessWidget {
  final String text;
  final List<String> words;
  const _Highlighted({required this.text, required this.words});

  @override
  Widget build(BuildContext context) {
    final norm = normalizeForSearch(text);
    final marks = List<bool>.filled(text.length, false);
    for (final w in words) {
      var from = 0;
      while (true) {
        final i = norm.indexOf(w, from);
        if (i < 0) break;
        for (var k = i; k < i + w.length && k < marks.length; k++) {
          marks[k] = true;
        }
        from = i + w.length;
      }
    }
    final spans = <TextSpan>[];
    var start = 0;
    for (var i = 1; i <= text.length; i++) {
      if (i == text.length || marks[i] != marks[start]) {
        spans.add(
          TextSpan(
            text: text.substring(start, i),
            style: marks[start]
                ? TextStyle(
                    fontWeight: FontWeight.w700,
                    backgroundColor: HomeV2.gold.withValues(alpha: 0.28),
                  )
                : null,
          ),
        );
        start = i;
      }
    }
    return Text.rich(
      TextSpan(children: spans),
      // Rovnaké písmo ako čítačka (Písmo: Ako v aplikácii / Knižné).
      style: BibleReaderSettings.instance.serif
          ? GoogleFonts.cormorantGaramond(
              fontSize: 18,
              height: 1.4,
              fontWeight: FontWeight.w500,
              color: HomeV2.textDark(context),
            )
          : TextStyle(
              fontSize: 15.5,
              height: 1.5,
              color: HomeV2.textDark(context),
            ),
    );
  }
}
