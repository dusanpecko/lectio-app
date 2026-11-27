import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/media_player_bus.dart';
import '../../shared/app_colors.dart';
import '../../shared/app_spacing.dart';
import '../../widgets/home_v2/home_v2_tokens.dart';
import '../potulky_models.dart';
import 'potulky_fullscreen_video.dart';

/// Potulky používajú tokeny appky ([HomeV2]); tu sú len akcenty navyše.
/// Zlatá LEN pre hebrejské písmená, tajnú vetu a odmeny; zelená pre nájdené.
class PotulkyColors {
  PotulkyColors._();
  static const gold = HomeV2.gold;
  static const goldDeep = Color(0xFF9A7224);
  static const success = Color(0xFF16A34A);

  /// Jemná plocha v karte (bublina Dominika, modlitba, fun-fact, otázka).
  static Color tint(BuildContext c) =>
      HomeV2.primary.withValues(alpha: HomeV2.isDark(c) ? 0.22 : 0.07);

  static Color successSoft(BuildContext c) =>
      success.withValues(alpha: HomeV2.isDark(c) ? 0.22 : 0.10);

  /// Zelená textu na tmavej karte svetlejšia, nech je čitateľná.
  static Color successText(BuildContext c) =>
      HomeV2.isDark(c) ? const Color(0xFF6EE7A0) : success;
}

TextStyle hebrewStyle({double size = 22, Color? color, FontWeight? weight}) =>
    GoogleFonts.notoSerifHebrew(
      fontSize: size,
      color: color,
      fontWeight: weight ?? FontWeight.w700,
      height: 1.1,
    );

/// Telo textu ako v lectio čítačke.
TextStyle potulkyBody(BuildContext c, {double size = 17}) =>
    TextStyle(fontSize: size, height: 1.6, color: HomeV2.textDark(c));

/// Karta jedného kroku dňa — jediná veľká karta na pozadí appky.
class PotulkyStepCard extends StatelessWidget {
  final Widget child;
  const PotulkyStepCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: HomeV2.card(context),
        borderRadius: BorderRadius.circular(HomeV2.radius),
        boxShadow: HomeV2.softShadow(context),
      ),
      child: child,
    );
  }
}

/// Podsekcia vnútri karty kroku — len jemný podklad, bez tieňa.
class PotulkySection extends StatelessWidget {
  final Widget child;
  final Color? color;
  const PotulkySection({super.key, required this.child, this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color ?? PotulkyColors.tint(context),
        borderRadius: BorderRadius.circular(HomeV2.radiusSm),
      ),
      child: child,
    );
  }
}

/// Hlavné tlačidlo appky (plná primary, StadiumBorder, biely text w700);
/// [outlined] = sekundárne v štýle pilulky (karta, jemný okraj).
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
    final onTap = onPressed == null
        ? null
        : () {
            HapticFeedback.lightImpact();
            onPressed!();
          };
    final fg = outlined ? HomeV2.textDark(context) : Colors.white;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(
            icon,
            size: 20,
            color: outlined ? HomeV2.iconAccent(context) : fg,
          ),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ),
      ],
    );
    return SizedBox(
      width: double.infinity,
      child: Material(
        color: outlined ? HomeV2.card(context) : HomeV2.primary,
        shape: StadiumBorder(
          side: outlined
              ? BorderSide(
                  color: HomeV2.textMuted(context).withValues(alpha: 0.25),
                )
              : BorderSide.none,
        ),
        elevation: outlined ? 0 : 3,
        shadowColor: HomeV2.primary.withValues(alpha: 0.35),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 20),
            child: Center(child: content),
          ),
        ),
      ),
    );
  }
}

/// Avatar sprievodcu Dominika (kým nie je ilustrácia, kruh s „D“).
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
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primaryLight, HomeV2.primary],
        ),
        boxShadow: size > 60 ? HomeV2.softShadow(context) : null,
      ),
      child: Text(
        'D',
        textScaler: TextScaler.noScaling,
        style: GoogleFonts.playfairDisplay(
          color: Colors.white,
          fontSize: size * 0.44,
          fontWeight: FontWeight.w700,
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
        color: PotulkyColors.tint(context),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(4),
          topRight: Radius.circular(HomeV2.radiusSm),
          bottomLeft: Radius.circular(HomeV2.radiusSm),
          bottomRight: Radius.circular(HomeV2.radiusSm),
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
              color: HomeV2.iconAccent(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(text, style: potulkyBody(context)),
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
/// Bez URL zástupný blok „Video pripravujeme“.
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
        borderRadius: BorderRadius.circular(HomeV2.radiusSm),
        clipBehavior: Clip.antiAlias,
        color: AppColors.primaryDark,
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
                      colors: [AppColors.primaryLight, AppColors.primaryDark],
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
                          color: Colors.white.withValues(
                            alpha: ready ? 0.92 : 0.22,
                          ),
                        ),
                        child: Icon(
                          Icons.play_arrow_rounded,
                          color: ready ? HomeV2.primary : Colors.white,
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
                            Shadow(color: Colors.black38, blurRadius: 6),
                          ],
                        ),
                      ),
                      if (!ready) ...[
                        const SizedBox(height: 4),
                        Text(
                          tr('potulky.video_soon'),
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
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
        foregroundColor: HomeV2.iconAccent(context),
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
/// Písmená predošlých dní (pred dnešným) sú v ukážke rozmazané — dieťa ich
/// „už má“, ale v ukážke ich ešte nevidí ostro.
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
    final muted = HomeV2.textMuted(context);
    final earlier = day.letter.position - 1;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      // Vnútri karty kroku len jemný podklad (žiadna karta v karte).
      decoration: BoxDecoration(
        color: PotulkyColors.tint(context),
        borderRadius: BorderRadius.circular(HomeV2.radiusSm),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_rounded, size: 15, color: HomeV2.gold),
              const SizedBox(width: 6),
              Text(
                tr('potulky.secret_verse'),
                style: TextStyle(
                  color: muted,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                '${earlier + revealed.length}/${day.charCount}',
                style: TextStyle(
                  color: muted,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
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
                  _cell(context, letters[i], i + 1),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _cell(BuildContext context, String ch, int pos) {
    if (pos < day.letter.position && !revealed.contains(pos)) {
      return _blurredCell(ch);
    }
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
          color: on ? PotulkyColors.gold : HomeV2.card(context),
          borderRadius: BorderRadius.circular(8),
          boxShadow: isFlash
              ? [
                  BoxShadow(
                    color: PotulkyColors.gold.withValues(alpha: 0.7),
                    blurRadius: 16,
                  ),
                ]
              : null,
        ),
        child: on
            ? Text(
                ch,
                textScaler: TextScaler.noScaling,
                style: hebrewStyle(size: 19, color: Colors.white),
              )
            : Text(
                '·',
                style: TextStyle(
                  color: HomeV2.textMuted(context).withValues(alpha: 0.5),
                ),
              ),
      ),
    );
  }

  /// Písmeno predošlého dňa — zlaté, ale rozmazané (ukážka).
  Widget _blurredCell(String ch) {
    return Container(
      width: 28,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: PotulkyColors.gold.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(8),
      ),
      child: ImageFiltered(
        imageFilter: ui.ImageFilter.blur(sigmaX: 4, sigmaY: 4),
        child: Text(
          ch,
          textScaler: TextScaler.noScaling,
          style: hebrewStyle(size: 19, color: Colors.white),
        ),
      ),
    );
  }
}

/// Malá tajná veta do hornej lišty — 27 políčok podľa šírky, bez nadpisu.
/// Predošlé dni rozmazané, dnešné písmeno zlaté po získaní.
class MiniVerseStrip extends StatelessWidget {
  final PotulkyDay day;
  final Set<int> revealed;
  const MiniVerseStrip({super.key, required this.day, required this.revealed});

  @override
  Widget build(BuildContext context) {
    final letters = day.verseLetters;
    return LayoutBuilder(
      builder: (context, box) {
        const gap = 2.0;
        final n = letters.length;
        final w = ((box.maxWidth - gap * (n - 1)) / n).clamp(8.0, 18.0);
        final h = w * 1.3;
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < n; i++) ...[
                if (i > 0) const SizedBox(width: gap),
                _cell(context, letters[i], i + 1, w, h),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _cell(BuildContext context, String ch, int pos, double w, double h) {
    final on = revealed.contains(pos);
    final earlier = pos < day.letter.position && !on;
    final letter = Text(
      ch,
      textScaler: TextScaler.noScaling,
      style: hebrewStyle(size: w * 0.78, color: Colors.white),
    );
    return AnimatedContainer(
      duration: const Duration(milliseconds: 500),
      width: w,
      height: h,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: on
            ? PotulkyColors.gold
            : earlier
            ? PotulkyColors.gold.withValues(alpha: 0.35)
            : PotulkyColors.tint(context),
        borderRadius: BorderRadius.circular(w * 0.25),
      ),
      child: on
          ? letter
          : earlier
          ? ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: 3, sigmaY: 3),
              child: letter,
            )
          : null,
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
        color: PotulkyColors.tint(context),
        borderRadius: BorderRadius.circular(HomeV2.radiusSm),
      ),
      child: Row(
        children: [
          Icon(Icons.lock_rounded, color: HomeV2.textMuted(context)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: HomeV2.textDark(context),
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  tr('potulky.opens_midnight'),
                  style: TextStyle(
                    color: HomeV2.textMuted(context),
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
      color: color ?? HomeV2.iconAccent(context),
    ),
  );
}
