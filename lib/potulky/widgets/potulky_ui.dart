import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/media_player_bus.dart';
import '../../shared/app_spacing.dart';
import '../../widgets/home_v2/home_v2_tokens.dart';
import '../potulky_models.dart';
import 'potulky_fullscreen_video.dart';

/// Farby Potuliek (brand lectio.one + detská séria: navy, gold, cream).
class PotulkyColors {
  PotulkyColors._();
  static const primary = Color(0xFF4A5085);
  static const primaryDark = Color(0xFF40467B);
  static const gold = Color(0xFFD4A853);
  static const goldDeep = Color(0xFF9A7224);
  static const cream = Color(0xFFE8DCC8);
  static const navy = Color(0xFF0A0E1A);
  static const night = Color(0xFF181225);
  static const nightCard = Color(0xFF241A35);
  static const success = Color(0xFF16A34A);

  /// Pozadie celej ukážky — vždy nočné (hviezdy nad Abrahámom), v oboch režimoch.
  static const backgroundGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [navy, night, nightCard],
    stops: [0, 0.6, 1],
  );

  static Color card(BuildContext c) =>
      HomeV2.isDark(c) ? const Color(0xFF2C2142) : Colors.white;
  static Color text(BuildContext c) =>
      HomeV2.isDark(c) ? const Color(0xFFF1ECE2) : const Color(0xFF1E1B2E);
  static Color muted(BuildContext c) =>
      HomeV2.isDark(c) ? const Color(0xFFBDB3A3) : const Color(0xFF5F5C72);

  /// Pergamenová plocha (modlitba, fun-fact, bublina Dominika).
  static Color parchment(BuildContext c) =>
      HomeV2.isDark(c) ? const Color(0xFF3A2E4F) : const Color(0xFFF6F1E7);
  static Color soft(BuildContext c) =>
      HomeV2.isDark(c) ? const Color(0xFF33284A) : const Color(0xFFEEF0FA);
  static Color successSoft(BuildContext c) =>
      HomeV2.isDark(c) ? const Color(0xFF1C3A2A) : const Color(0xFFECFDF3);
  static Color accent(BuildContext c) =>
      HomeV2.isDark(c) ? const Color(0xFFB7BCE8) : primary;
}

TextStyle hebrewStyle({double size = 22, Color? color, FontWeight? weight}) =>
    GoogleFonts.notoSerifHebrew(
      fontSize: size,
      color: color,
      fontWeight: weight ?? FontWeight.w700,
      height: 1.1,
    );

class PotulkyCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const PotulkyCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: PotulkyColors.card(context),
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }
}

class PotulkyButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool outlined;
  const PotulkyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.outlined = false,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
        ),
      ],
    );
    final onTap = enabled
        ? () {
            HapticFeedback.lightImpact();
            onPressed!();
          }
        : null;
    if (outlined) {
      return SizedBox(
        width: double.infinity,
        child: OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            foregroundColor: PotulkyColors.accent(context),
            side: BorderSide(color: PotulkyColors.accent(context), width: 2),
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
          child: child,
        ),
      );
    }
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Material(
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [PotulkyColors.primary, PotulkyColors.primaryDark],
            ),
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: Colors.white),
                child: IconTheme.merge(
                  data: const IconThemeData(color: Colors.white),
                  child: Center(child: child),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Avatar sprievodcu Dominika (kým nie je ilustrácia, zlatý kruh s „D“).
class DominikAvatar extends StatelessWidget {
  final double size;
  const DominikAvatar({super.key, this.size = 52});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          colors: [PotulkyColors.gold, Color(0xFFB98A35)],
        ),
        boxShadow: size > 60
            ? [
                BoxShadow(
                  color: PotulkyColors.gold.withValues(alpha: 0.35),
                  blurRadius: 30,
                ),
              ]
            : null,
      ),
      child: Text(
        'D',
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.42,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Sprievodca Dominik — bublina s textom (funguje aj bez zvuku).
class DominikBubble extends StatelessWidget {
  final String text;
  final Widget? trailing;
  final bool showAvatar;
  const DominikBubble({
    super.key,
    required this.text,
    this.trailing,
    this.showAvatar = true,
  });

  @override
  Widget build(BuildContext context) {
    final bubble = Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: PotulkyColors.parchment(context),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(4),
          topRight: Radius.circular(18),
          bottomLeft: Radius.circular(18),
          bottomRight: Radius.circular(18),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Dominik',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: PotulkyColors.accent(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 17,
              height: 1.5,
              color: PotulkyColors.text(context),
            ),
          ),
          if (trailing != null) ...[const SizedBox(height: 8), trailing!],
        ],
      ),
    );
    if (!showAvatar) return bubble;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const DominikAvatar(),
        const SizedBox(width: 12),
        Expanded(child: bubble),
      ],
    );
  }
}

/// Náhľad videa 16:9 — ťuknutie otvorí prehrávanie na celú obrazovku.
/// Bez URL pekný zástupný blok „Video pripravujeme“.
class PotulkyVideoSlot extends StatelessWidget {
  final String? url;
  final String label;
  final String? posterUrl;
  const PotulkyVideoSlot({
    super.key,
    required this.url,
    required this.label,
    this.posterUrl,
  });

  @override
  Widget build(BuildContext context) {
    final ready = url != null;
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Material(
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        color: PotulkyColors.primaryDark,
        child: InkWell(
          onTap: ready
              ? () => openPotulkyVideo(context, url: url!, title: label)
              : null,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (posterUrl != null)
                Image.network(
                  posterUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                )
              else
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        PotulkyColors.primaryDark,
                        PotulkyColors.nightCard,
                      ],
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: ready
                              ? Colors.white.withValues(alpha: 0.92)
                              : PotulkyColors.gold.withValues(alpha: 0.2),
                        ),
                        child: Icon(
                          Icons.play_arrow_rounded,
                          color: ready
                              ? PotulkyColors.primary
                              : PotulkyColors.gold,
                          size: 34,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          shadows: [
                            Shadow(color: Colors.black54, blurRadius: 6),
                          ],
                        ),
                      ),
                      if (!ready) ...[
                        const SizedBox(height: 4),
                        Text(
                          tr('potulky.video_soon'),
                          style: const TextStyle(
                            color: PotulkyColors.cream,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dvojstĺpcové rozloženie na ležato. Každý stĺpec sa posúva samostatne
/// a krátky obsah je zvislo vycentrovaný. Pri úzkej ploche (napr. iPad
/// v rozdelenej obrazovke) jeden posúvateľný stĺpec.
class TwoPane extends StatelessWidget {
  final Widget left;
  final Widget right;
  final int leftFlex;
  final int rightFlex;
  final double gap;
  const TwoPane({
    super.key,
    required this.left,
    required this.right,
    this.leftFlex = 1,
    this.rightFlex = 1,
    this.gap = AppSpacing.lg,
  });

  static const double minTwoPaneWidth = 560;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (ctx, box) {
        if (box.maxWidth < minTwoPaneWidth) {
          return SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                left,
                SizedBox(height: gap),
                right,
              ],
            ),
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: leftFlex,
              child: ScrollCentered(child: left),
            ),
            SizedBox(width: gap),
            Expanded(
              flex: rightFlex,
              child: ScrollCentered(child: right),
            ),
          ],
        );
      },
    );
  }
}

/// Posúvateľný stĺpec; ak sa obsah zmestí, je zvislo v strede.
class ScrollCentered extends StatelessWidget {
  final Widget child;
  const ScrollCentered({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (ctx, box) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (box.maxHeight - AppSpacing.md).clamp(
              0,
              double.infinity,
            ),
          ),
          child: Center(child: child),
        ),
      ),
    );
  }
}

/// Tlačidlo Vypočuť / Pozastaviť cez spoločný prehrávač (nehrá súčasne s lectio).
class PotulkyAudioButton extends StatefulWidget {
  final String id;
  final String url;
  final String title;
  final bool autoplay;
  const PotulkyAudioButton({
    super.key,
    required this.id,
    required this.url,
    required this.title,
    this.autoplay = false,
  });

  @override
  State<PotulkyAudioButton> createState() => _PotulkyAudioButtonState();
}

class _PotulkyAudioButtonState extends State<PotulkyAudioButton> {
  final _bus = MediaPlayerBus.instance;

  @override
  void initState() {
    super.initState();
    _bus.addListener(_changed);
    if (widget.autoplay) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _play());
    }
  }

  @override
  void dispose() {
    _bus.removeListener(_changed);
    if (_bus.isCurrent(widget.id) && _bus.isPlaying) _bus.stop();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _play() => _bus.toggle(
    id: widget.id,
    url: widget.url,
    title: widget.title,
    contentType: 'potulky',
    contentId: widget.id,
    language: 'sk',
  );

  @override
  Widget build(BuildContext context) {
    final playing = _bus.isCurrent(widget.id) && _bus.isPlaying;
    return TextButton.icon(
      style: TextButton.styleFrom(
        foregroundColor: PotulkyColors.accent(context),
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
      ),
      onPressed: _play,
      icon: Icon(
        playing ? Icons.pause_circle_rounded : Icons.play_circle_rounded,
        size: 26,
      ),
      label: Text(
        playing ? tr('potulky.pause') : tr('potulky.listen'),
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Pásik tajnej vety — 27 políčok, odhalené písmená zlatom (hebrejčina sprava).
class VerseStrip extends StatelessWidget {
  final PotulkyDay day;
  final Set<int> revealed;
  final int? flash;
  const VerseStrip({
    super.key,
    required this.day,
    required this.revealed,
    this.flash,
  });

  @override
  Widget build(BuildContext context) {
    final letters = day.verseLetters;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                tr('potulky.secret_verse'),
                style: const TextStyle(
                  color: PotulkyColors.cream,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Text(
                '${revealed.length}/${day.charCount}',
                style: const TextStyle(
                  color: PotulkyColors.cream,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Directionality(
            textDirection: TextDirection.rtl,
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 4,
              runSpacing: 4,
              children: [
                for (var i = 0; i < letters.length; i++)
                  _cell(letters[i], i + 1),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _cell(String ch, int pos) {
    final on = revealed.contains(pos);
    final isFlash = flash == pos;
    return AnimatedScale(
      scale: isFlash ? 1.25 : 1,
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutBack,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 600),
        width: 28,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? PotulkyColors.gold : Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(7),
          boxShadow: isFlash
              ? [
                  BoxShadow(
                    color: PotulkyColors.gold.withValues(alpha: 0.8),
                    blurRadius: 16,
                  ),
                ]
              : null,
        ),
        child: on
            ? Text(ch, style: hebrewStyle(size: 19, color: Colors.white))
            : Text(
                '·',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.3)),
              ),
      ),
    );
  }
}

/// Zamknutý zajtrajšok (anti-doomscrolling: viac sa dnes nedá).
class LockedNextCard extends StatelessWidget {
  final String title;
  const LockedNextCard({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      ),
      child: Row(
        children: [
          const Icon(Icons.lock_rounded, color: PotulkyColors.cream),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  tr('potulky.opens_midnight'),
                  style: const TextStyle(
                    color: PotulkyColors.cream,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  final String text;
  final Color? color;
  const SectionLabel(this.text, {super.key, this.color});

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w800,
      letterSpacing: 1.4,
      color: color ?? PotulkyColors.accent(context),
    ),
  );
}
