import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../shared/app_spacing.dart';
import '../../widgets/home_v2/home_v2_tokens.dart';
import '../bible_models.dart';

String bibleChapterLabel(int c) => c == 0 ? tr('bible_module.prologue') : '$c';

/// Zoznam kníh (SZ / NZ) → mriežka kapitol. Používa sa na úvodnej obrazovke
/// Biblie aj v paneli „prejsť na…“ v čítačke.
class BibleBookPicker extends StatefulWidget {
  final BibleMeta meta;
  final String translation;
  final void Function(BibleBook book, int chapter) onPick;

  /// Otvorí rovno kapitoly tejto knihy (panel v čítačke).
  final String? initialBook;

  /// Obal zoznamu: true = vlastný ListView (panel), false = sliver-friendly
  /// Column (vnorené v scrolle úvodnej obrazovky).
  final bool scrollable;
  final ScrollController? controller;

  const BibleBookPicker({
    super.key,
    required this.meta,
    required this.translation,
    required this.onPick,
    this.initialBook,
    this.scrollable = false,
    this.controller,
  });

  @override
  State<BibleBookPicker> createState() => _BibleBookPickerState();
}

class _BibleBookPickerState extends State<BibleBookPicker> {
  late bool _nt;
  BibleBook? _open;

  @override
  void initState() {
    super.initState();
    final b = widget.initialBook != null
        ? widget.meta.book(widget.initialBook!)
        : null;
    _open = b;
    _nt = b?.isNewTestament ?? true;
  }

  @override
  Widget build(BuildContext context) {
    final open = _open;
    final children = <Widget>[
      if (open == null) ...[
        _testamentSwitch(context),
        const SizedBox(height: AppSpacing.md),
        for (final b in widget.meta.books)
          if (b.isNewTestament == _nt && b.hasTranslation(widget.translation))
            _bookTile(context, b),
      ] else
        ..._chapterGrid(context, open),
    ];
    if (widget.scrollable) {
      return ListView(
        controller: widget.controller,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        children: children,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }

  Widget _testamentSwitch(BuildContext context) {
    Widget seg(String label, bool nt) {
      final active = _nt == nt;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _nt = nt),
          child: AnimatedContainer(
            duration: HomeV2.anim,
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: active ? HomeV2.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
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
          seg(tr('bible_module.old_testament'), false),
          seg(tr('bible_module.new_testament'), true),
        ],
      ),
    );
  }

  Widget _bookTile(BuildContext context, BibleBook b) {
    final count = b.chaptersOf(widget.translation).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: HomeV2.card(context),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            final chapters = b.chaptersOf(widget.translation);
            // Jednokapitolové knihy (Abd, Flm, Júd…) → rovno text.
            if (chapters.length == 1) {
              widget.onPick(b, chapters.first);
            } else {
              setState(() => _open = b);
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: 14,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    b.name,
                    style: HomeV2.serifTitle(
                      context,
                      size: 18,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  '$count',
                  style: TextStyle(color: HomeV2.textMuted(context)),
                ),
                const SizedBox(width: 4),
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

  List<Widget> _chapterGrid(BuildContext context, BibleBook b) {
    final chapters = b.chaptersOf(widget.translation);
    return [
      Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            tooltip: tr('bible_module.books'),
            onPressed: () => setState(() {
              _nt = b.isNewTestament;
              _open = null;
            }),
          ),
          Expanded(
            child: Text(
              b.fullName,
              style: HomeV2.serifTitle(context, size: 20),
            ),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.md),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final c in chapters)
            SizedBox(
              width: c == 0 ? 96 : 52,
              height: 48,
              child: Material(
                color: HomeV2.card(context),
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => widget.onPick(b, c),
                  child: Center(
                    child: Text(
                      bibleChapterLabel(c),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: HomeV2.textDark(context),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ];
  }
}
