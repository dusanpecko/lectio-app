import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../shared/app_spacing.dart';
import '../../widgets/home_v2/home_v2_tokens.dart';
import '../bible_bookmarks.dart';
import '../bible_models.dart';
import '../bible_repository.dart';
import '../widgets/bible_hero.dart';
import 'bible_reader_screen.dart';

class BibleBookmarksScreen extends StatefulWidget {
  const BibleBookmarksScreen({super.key});

  @override
  State<BibleBookmarksScreen> createState() => _BibleBookmarksScreenState();
}

class _BibleBookmarksScreenState extends State<BibleBookmarksScreen> {
  final _bm = BibleBookmarks.instance;

  @override
  void initState() {
    super.initState();
    _bm.addListener(_changed);
    _bm.load().then((_) => _bm.sync());
  }

  @override
  void dispose() {
    _bm.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final items = _bm.items;
    final meta = BibleRepository.instance.meta;
    return Scaffold(
      backgroundColor: HomeV2.background(context),
      body: Column(
        children: [
          BibleHero(title: tr('bible_module.bookmarks')),
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Text(
                        tr('bible_module.bookmarks_empty'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: HomeV2.textMuted(context),
                          height: 1.5,
                        ),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      0,
                      AppSpacing.lg,
                      AppSpacing.xxl,
                    ),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (ctx, i) {
                      final b = items[i];
                      final name = meta?.book(b.book)?.name ?? b.book;
                      return Dismissible(
                        key: ValueKey(b.key),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: AppSpacing.lg),
                          decoration: BoxDecoration(
                            color: Colors.red.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.delete_outline,
                            color: Colors.red,
                          ),
                        ),
                        onDismissed: (_) => _bm.remove(b),
                        child: Material(
                          color: HomeV2.card(ctx),
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => Navigator.push(
                              ctx,
                              MaterialPageRoute(
                                builder: (_) => BibleReaderScreen(
                                  book: b.book,
                                  chapter: b.chapter,
                                  translation: b.translation,
                                  highlight: b.verses.toSet(),
                                ),
                                settings: const RouteSettings(
                                  name: '/bible/reader',
                                ),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.bookmark_rounded,
                                        size: 16,
                                        color: HomeV2.gold,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          formatBibleRef(
                                            name,
                                            b.chapter,
                                            b.verses,
                                          ),
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: HomeV2.iconAccent(ctx),
                                          ),
                                        ),
                                      ),
                                      Text(
                                        b.translation,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: HomeV2.textMuted(ctx),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    b.text,
                                    maxLines: 4,
                                    overflow: TextOverflow.ellipsis,
                                    style: HomeV2.serifQuote(
                                      ctx,
                                      size: 17,
                                      color: HomeV2.textDark(ctx),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
