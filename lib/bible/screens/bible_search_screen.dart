import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../shared/app_spacing.dart';
import '../../widgets/home_v2/home_v2_tokens.dart';
import '../bible_models.dart';
import '../bible_repository.dart';
import '../bible_text.dart';
import '../widgets/bible_book_picker.dart';
import 'bible_reader_screen.dart';

/// Hľadanie v stiahnutom preklade (bez diakritiky, všetky slová).
class BibleSearchScreen extends StatefulWidget {
  const BibleSearchScreen({super.key});

  @override
  State<BibleSearchScreen> createState() => _BibleSearchScreenState();
}

class _BibleSearchScreenState extends State<BibleSearchScreen> {
  static const _limit = 300;
  final _repo = BibleRepository.instance;
  final _controller = TextEditingController();
  Timer? _debounce;
  List<BibleSearchHit>? _hits;
  bool _loading = false;
  bool _needsDownload = false;
  bool _ntOnly = false;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _repo.addListener(_onRepo);
  }

  @override
  void dispose() {
    _repo.removeListener(_onRepo);
    _debounce?.cancel();
    _controller.dispose();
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
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _run);
  }

  Future<void> _run() async {
    final q = _controller.text.trim();
    final seq = ++_seq;
    if (q.length < 2) {
      setState(() {
        _hits = null;
        _loading = false;
      });
      return;
    }
    setState(() => _loading = true);
    final hits = await _repo.search(
      _repo.translation,
      q,
      limit: _limit,
      newTestamentOnly: _ntOnly,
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
    final hits = _hits;
    return Scaffold(
      backgroundColor: HomeV2.background(context),
      appBar: AppBar(
        backgroundColor: HomeV2.background(context),
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        title: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: _onChanged,
          onSubmitted: (_) => _run(),
          decoration: InputDecoration(
            hintText: tr('bible_module.search_hint'),
            border: InputBorder.none,
          ),
        ),
        actions: [
          if (_controller.text.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.close_rounded),
              onPressed: () {
                _controller.clear();
                _run();
              },
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Row(
              children: [
                FilterChip(
                  label: Text(tr('bible_module.search_nt_only')),
                  selected: _ntOnly,
                  onSelected: (v) {
                    setState(() => _ntOnly = v);
                    _run();
                  },
                ),
                const Spacer(),
                Text(
                  _repo.translation,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: HomeV2.iconAccent(context),
                  ),
                ),
              ],
            ),
          ),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          Expanded(child: _body(context, hits, words)),
        ],
      ),
    );
  }

  Widget _body(
    BuildContext context,
    List<BibleSearchHit>? hits,
    List<String> words,
  ) {
    if (_needsDownload) {
      final dl = _repo.downloadOf(_repo.translation);
      return _message(
        context,
        tr('bible_module.search_needs_download'),
        action: dl != null
            ? LinearProgressIndicator(value: dl.progress)
            : FilledButton.icon(
                icon: const Icon(Icons.download_rounded),
                label: Text(
                  tr(
                    'bible_module.download',
                    args: [
                      ((_repo.meta
                                      ?.translation(_repo.translation)
                                      ?.bundleBytes ??
                                  0) /
                              1048576)
                          .toStringAsFixed(1),
                    ],
                  ),
                ),
                onPressed: () => _repo.download(_repo.translation),
              ),
      );
    }
    if (hits == null) {
      return _message(context, tr('bible_module.search_intro'));
    }
    if (hits.isEmpty) {
      return _message(context, tr('bible_module.search_empty'));
    }
    final meta = _repo.meta;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      itemCount: hits.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (ctx, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              hits.length >= _limit
                  ? tr('bible_module.search_limit', args: ['$_limit'])
                  : tr('bible_module.search_count', args: ['${hits.length}']),
              style: TextStyle(fontSize: 12, color: HomeV2.textMuted(ctx)),
            ),
          );
        }
        final h = hits[i - 1];
        final name = meta?.book(h.book)?.name ?? h.book;
        return Material(
          color: HomeV2.card(ctx),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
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
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$name ${bibleChapterLabel(h.chapter)}, ${h.verse}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: HomeV2.iconAccent(ctx),
                    ),
                  ),
                  const SizedBox(height: 4),
                  _Highlighted(text: h.text, words: words),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _message(BuildContext context, String text, {Widget? action}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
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

/// Zvýraznenie nájdených slov (porovnanie po normalizácii — dĺžka textu sa
/// normalizáciou nemení, takže indexy sedia).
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
                    backgroundColor: HomeV2.gold.withValues(alpha: 0.25),
                  )
                : null,
          ),
        );
        start = i;
      }
    }
    return Text.rich(
      TextSpan(children: spans),
      style: TextStyle(height: 1.45, color: HomeV2.textDark(context)),
    );
  }
}
