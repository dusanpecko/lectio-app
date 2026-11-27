import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../shared/app_spacing.dart';
import '../../widgets/home_v2/home_v2_tokens.dart';

/// Hlavička obrazoviek Biblie v štýle ostatných kariet (Poznámky, Úmysly):
/// okrúhle tlačidlá hore, veľký pätkový nadpis vľavo, jemný prechod farby.
class BibleHero extends StatelessWidget {
  final String title;
  final List<BibleHeroAction> actions;
  final Widget? subtitle;

  const BibleHero({
    super.key,
    required this.title,
    this.actions = const [],
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    final canPop = Navigator.canPop(context);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        topPad + AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            HomeV2.primary.withValues(
              alpha: HomeV2.isDark(context) ? 0.32 : 0.14,
            ),
            HomeV2.background(context),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Výška riadku tlačidiel aj bez tlačidiel (záložka v spodnom menu),
          // aby nadpis neskákal.
          SizedBox(
            height: 44,
            child: Row(
              children: [
                if (canPop)
                  BibleCircleButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).backButtonTooltip,
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                const Spacer(),
                for (var i = 0; i < actions.length; i++) ...[
                  if (i > 0) const SizedBox(width: AppSpacing.sm),
                  BibleCircleButton(
                    icon: actions[i].icon,
                    tooltip: actions[i].tooltip,
                    onTap: actions[i].onTap,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(title, style: HomeV2.serifTitle(context, size: 30, height: 1.1)),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpacing.xs),
            subtitle!,
          ],
        ],
      ),
    );
  }
}

class BibleHeroAction {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  const BibleHeroAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });
}

class BibleCircleButton extends StatelessWidget {
  final IconData icon;
  final String? tooltip;
  final VoidCallback? onTap;
  const BibleCircleButton({
    super.key,
    required this.icon,
    this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: HomeV2.card(context).withValues(alpha: 0.92),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.lightImpact();
                onTap!();
              },
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(
            icon,
            color: onTap == null
                ? HomeV2.textMuted(context).withValues(alpha: 0.5)
                : HomeV2.primary,
            size: 22,
          ),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}
