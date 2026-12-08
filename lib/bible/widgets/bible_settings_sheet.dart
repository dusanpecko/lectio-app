import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../shared/app_spacing.dart';
import '../../widgets/home_v2/home_v2_tokens.dart';
import '../bible_reader_settings.dart';
import 'bible_pill.dart';

/// Nastavenia Biblie — veľkosť písma, písmo, farby čítačky.
/// Zdieľa čítačka (Aa) aj úvod Biblie (ozubené koliesko, Dušan 8. 12.).
/// [top] / [bottom] — riadky navyše (úvod: preklad; čítačka: audio offline).
Future<void> showBibleSettingsSheet(
  BuildContext context, {
  required String title,
  List<Widget> Function(BuildContext ctx)? top,
  List<Widget> Function(BuildContext ctx)? bottom,
}) {
  final settings = BibleReaderSettings.instance;
  settings.load();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: HomeV2.card(context),
    shape: RoundedRectangleBorder(borderRadius: AppRadius.bottomSheet),
    builder: (ctx) => ListenableBuilder(
      listenable: settings,
      builder: (ctx, _) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: HomeV2.serifTitle(ctx, size: 20)),
              const SizedBox(height: AppSpacing.lg),
              if (top != null) ...top(ctx),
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
                      value: settings.fontSize,
                      onChanged: settings.setFontSize,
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
                    selected: !settings.serif,
                    onTap: () => settings.setSerif(false),
                  ),
                  BiblePill(
                    label: tr('bible_module.font_serif'),
                    labelStyle: GoogleFonts.cormorantGaramond(fontSize: 17),
                    selected: settings.serif,
                    onTap: () => settings.setSerif(true),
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
                      selected: settings.theme == t,
                      onTap: () => settings.setTheme(t),
                    ),
                ],
              ),
              if (bottom != null) ...bottom(ctx),
            ],
          ),
        ),
      ),
    ),
  );
}
