import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../widgets/home_v2/home_v2_tokens.dart';

/// Výberové tlačidlo v brandových farbách (namiesto Material chipov):
/// vybrané = plná primárna farba, inak karta s jemným okrajom.
class BiblePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final TextStyle? labelStyle;

  const BiblePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.labelStyle,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : HomeV2.textDark(context);
    return Material(
      color: selected ? HomeV2.primary : HomeV2.card(context),
      shape: StadiumBorder(
        side: BorderSide(
          color: selected
              ? HomeV2.primary
              : HomeV2.textMuted(context).withValues(alpha: 0.25),
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: fg),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: (labelStyle ?? const TextStyle(fontSize: 14)).copyWith(
                  color: fg,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
