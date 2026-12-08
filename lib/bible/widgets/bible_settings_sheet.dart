import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../shared/app_spacing.dart';
import '../../widgets/home_v2/home_v2_tokens.dart';
import '../bible_reader_settings.dart';

/// Nastavenia Biblie — veľkosť a druh písma (farby = téma appky).
/// Zdieľa čítačka (Aa) aj úvod Biblie (ozubené koliesko, Dušan 8. 12.).
/// Okno má farby čítačky podľa témy appky (svetlá/sépia/tmavá).
/// [top] / [bottom] — riadky navyše (úvod: preklad; čítačka: audio offline);
/// dostanú aktuálnu paletu, aby ladili s oknom.
Future<void> showBibleSettingsSheet(
  BuildContext context, {
  required String title,
  List<Widget> Function(BuildContext ctx, BiblePalette p)? top,
  List<Widget> Function(BuildContext ctx, BiblePalette p)? bottom,
}) {
  final settings = BibleReaderSettings.instance;
  settings.load();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => ListenableBuilder(
      listenable: settings,
      builder: (ctx, _) {
        final p = settings.palette(ctx);
        return AnimatedContainer(
          duration: HomeV2.anim,
          decoration: BoxDecoration(
            color: p.background,
            borderRadius: AppRadius.bottomSheet,
          ),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: DefaultTextStyle.merge(
                style: TextStyle(color: p.text),
                child: IconTheme.merge(
                  data: IconThemeData(color: p.text),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: HomeV2.serifTitle(
                          ctx,
                          size: 20,
                        ).copyWith(color: p.text),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      if (top != null) ...top(ctx, p),
                      Text(tr('bible_module.font_size')),
                      SliderTheme(
                        data: SliderTheme.of(ctx).copyWith(
                          activeTrackColor: p.accent,
                          thumbColor: p.accent,
                          inactiveTrackColor: p.muted.withValues(alpha: 0.25),
                          activeTickMarkColor: p.background.withValues(
                            alpha: 0.6,
                          ),
                          inactiveTickMarkColor: p.muted.withValues(alpha: 0.5),
                        ),
                        child: Row(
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
                                value: settings.fontSize,
                                onChanged: settings.setFontSize,
                              ),
                            ),
                            const Icon(Icons.text_increase_rounded, size: 22),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(tr('bible_module.font')),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          Expanded(
                            child: _Choice(
                              p: p,
                              selected: !settings.serif,
                              onTap: () => settings.setSerif(false),
                              child: Text(
                                tr('bible_module.font_app'),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: p.text,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: _Choice(
                              p: p,
                              selected: settings.serif,
                              onTap: () => settings.setSerif(true),
                              child: Text(
                                tr('bible_module.font_serif'),
                                style: GoogleFonts.cormorantGaramond(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: p.text,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (bottom != null) ...bottom(ctx, p),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// Voľba v okne — rámik v akcentovej farbe režimu, keď je vybraná.
class _Choice extends StatelessWidget {
  final BiblePalette p;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  const _Choice({
    required this.p,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(14);
    return Material(
      color: selected ? p.accent.withValues(alpha: 0.12) : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: r,
        side: BorderSide(
          color: selected ? p.accent : p.muted.withValues(alpha: 0.3),
          width: selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: r,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Center(child: child),
        ),
      ),
    );
  }
}
