import 'dart:ui';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../shared/app_colors.dart';
import '../../shared/app_spacing.dart';
import 'home_v2_tokens.dart';

/// Položka glass bottom navigácie.
class GlassNavItem {
  final IconData icon;
  final String labelKey;
  const GlassNavItem({required this.icon, required this.labelKey});
}

/// Plávajúci „glassmorphism" bottom navigation bar (blur + pološíbiele pozadie).
/// Položky: Lectio · Poznámky/Biblia · Modlitby · Na úvod · Viac.
class GlassBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  /// Položky menu — default [items]; SK mutácia má namiesto Poznámok Bibliu.
  final List<GlassNavItem> navItems;

  /// Voliteľný obal okolo položky menu (podľa indexu) — používa sa pre coach
  /// marks (showcase). Ak je null, položka sa vykreslí bez obalu.
  final Widget Function(int index, Widget child)? wrapItem;

  const GlassBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.wrapItem,
    this.navItems = items,
  });

  /// SK (11.3): Biblia nahrádza Poznámky — tie sú v menu „Viac“.
  static const List<GlassNavItem> itemsWithBible = [
    GlassNavItem(icon: Icons.menu_book_rounded, labelKey: 'nav_lectio'),
    GlassNavItem(icon: Icons.auto_stories_rounded, labelKey: 'nav_bible'),
    GlassNavItem(
      icon: Icons.volunteer_activism_rounded,
      labelKey: 'nav_prayers',
    ),
    GlassNavItem(icon: Icons.article_rounded, labelKey: 'nav_intro'),
    GlassNavItem(icon: Icons.grid_view_rounded, labelKey: 'nav_more'),
  ];

  static const List<GlassNavItem> items = [
    GlassNavItem(icon: Icons.menu_book_rounded, labelKey: 'nav_lectio'),
    GlassNavItem(icon: Icons.edit_note_rounded, labelKey: 'notes_title'),
    GlassNavItem(
      icon: Icons.volunteer_activism_rounded,
      labelKey: 'nav_prayers',
    ),
    GlassNavItem(icon: Icons.article_rounded, labelKey: 'nav_intro'),
    GlassNavItem(icon: Icons.grid_view_rounded, labelKey: 'nav_more'),
  ];

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewPadding.bottom;
    final isDark = AppColors.isDark(context);

    // Nav bar je kompaktný — globálne škálovanie písma tu NEaplikujeme, inak
    // sa labely (napr. „Viac") nezmestia. Necháme fixnú veľkosť.
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.lg,
          right: AppSpacing.lg,
          bottom: bottomInset > 0 ? bottomInset : AppSpacing.md,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
            child: Container(
              decoration: BoxDecoration(
                color: HomeV2.card(
                  context,
                ).withValues(alpha: isDark ? 0.42 : 0.58),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: Colors.white.withValues(alpha: isDark ? 0.10 : 0.45),
                ),
                boxShadow: HomeV2.softShadow(context),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xs,
                vertical: AppSpacing.sm,
              ),
              // Každá položka dostane rovnaký diel šírky (audit F11: na 320 px
              // päť položiek s pevným paddingom pretieklo o ~120 px).
              child: Row(
                children: List.generate(navItems.length, (index) {
                  final Widget button = _NavButton(
                    item: navItems[index],
                    isActive: index == currentIndex,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onTap(index);
                    },
                  );
                  return Expanded(
                    child: wrapItem?.call(index, button) ?? button,
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  final GlassNavItem item;
  final bool isActive;
  final VoidCallback onTap;

  const _NavButton({
    required this.item,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = HomeV2.primary;
    final inactiveColor = HomeV2.textMuted(context);

    return Semantics(
      button: true,
      selected: isActive,
      label: tr(item.labelKey),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Podklad aktívnej ikony: 16 px po stranách, na úzkom displeji menej.
          final pill = constraints.maxWidth.isFinite
              ? ((constraints.maxWidth - 24 - 8) / 2).clamp(2.0, AppSpacing.lg)
              : AppSpacing.lg;
          return InkWell(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xs,
                vertical: 4,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedContainer(
                    duration: HomeV2.anim,
                    curve: HomeV2.curve,
                    padding: EdgeInsets.symmetric(
                      horizontal: pill,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isActive
                          ? activeColor.withValues(alpha: 0.14)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      item.icon,
                      size: 24,
                      color: isActive ? activeColor : inactiveColor,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    tr(item.labelKey),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                      color: isActive ? activeColor : inactiveColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
