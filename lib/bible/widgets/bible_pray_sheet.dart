import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../shared/app_spacing.dart';
import '../../widgets/home_v2/home_v2_tokens.dart';

/// „Modliť sa s týmto textom“ — pevná kostra lectio divina (bez AI).
/// Texty krokov sú v prekladoch `bible_module.pray_steps.*`.
Future<void> showBiblePraySheet(
  BuildContext context, {
  required String text,
  required String reference,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: HomeV2.card(context),
    shape: RoundedRectangleBorder(borderRadius: AppRadius.bottomSheet),
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (ctx, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.lg,
          AppSpacing.xl,
          AppSpacing.xxl,
        ),
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: AppSpacing.lg),
              decoration: BoxDecoration(
                color: HomeV2.textMuted(ctx).withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Text(
            tr('bible_module.pray_title'),
            style: HomeV2.serifTitle(ctx, size: 22),
          ),
          const SizedBox(height: AppSpacing.lg),
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: HomeV2.gold.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(HomeV2.radiusSm),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text,
                  style: HomeV2.serifQuote(
                    ctx,
                    size: 20,
                    color: HomeV2.textDark(ctx),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  reference,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: HomeV2.iconAccent(ctx),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          for (var i = 1; i <= 6; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.lg),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: HomeV2.primary.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '$i',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: HomeV2.iconAccent(ctx),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('bible_module.pray_steps.s${i}_title'),
                          style: HomeV2.serifTitle(
                            ctx,
                            size: 17,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          tr('bible_module.pray_steps.s${i}_text'),
                          style: TextStyle(
                            height: 1.5,
                            color: HomeV2.textMuted(ctx),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}
