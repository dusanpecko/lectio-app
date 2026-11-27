import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../bible/widgets/bible_hero.dart';
import '../../screens/donation_screen.dart';
import '../../shared/app_spacing.dart';
import '../../widgets/home_v2/home_v2_tokens.dart';
import '../potulky_models.dart';
import '../potulky_service.dart';
import '../widgets/potulky_ui.dart';
import '../widgets/wordsearch_game.dart';

/// Potulky s Bibliou — ukážkový deň (Abrahám), 8 krokov ako na webe
/// `/potulky-bibliou/ukazka`: domov → uvítanie → hra → odomknutie → video →
/// písmeno → reflexia → splnené. Len SK, obsah z `/api/public/potulky/demo`.
class PotulkyDemoScreen extends StatefulWidget {
  const PotulkyDemoScreen({super.key});

  @override
  State<PotulkyDemoScreen> createState() => _PotulkyDemoScreenState();
}

enum _Step { home, welcome, game, unlock, video, letter, reflection, done }

class _PotulkyDemoScreenState extends State<PotulkyDemoScreen> {
  final _service = PotulkyService.instance;
  final _scroll = ScrollController();
  PotulkyDay? _day;
  bool _loading = true;
  bool _completedBefore = false;
  _Step _step = _Step.home;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final cached = await _service.cachedDemo();
    final done = await _service.isCompleted();
    if (!mounted) return;
    setState(() {
      _completedBefore = done;
      if (cached != null) {
        _day = cached;
        _loading = false;
      }
    });
    final fresh = await _service.loadDemo();
    if (!mounted) return;
    setState(() {
      _day = fresh ?? _day;
      _loading = false;
    });
  }

  void _go(_Step s) {
    setState(() => _step = s);
    if (_scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
    if (s == _Step.done) {
      _service.markCompleted();
      _completedBefore = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final day = _day;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: PotulkyColors.navy,
        body: Container(
          decoration: const BoxDecoration(
            gradient: PotulkyColors.backgroundGradient,
          ),
          child: day == null
              ? _emptyState()
              : SafeArea(
                  bottom: false,
                  child: Column(
                    children: [
                      _topBar(day),
                      Expanded(
                        child: SingleChildScrollView(
                          controller: _scroll,
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            AppSpacing.sm,
                            AppSpacing.lg,
                            AppSpacing.xxl,
                          ),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 280),
                            switchInCurve: Curves.easeOutCubic,
                            transitionBuilder: (child, anim) => FadeTransition(
                              opacity: anim,
                              child: SlideTransition(
                                position: Tween(
                                  begin: const Offset(0, 0.03),
                                  end: Offset.zero,
                                ).animate(anim),
                                child: child,
                              ),
                            ),
                            child: KeyedSubtree(
                              key: ValueKey(_step),
                              child: _stepView(day),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _emptyState() {
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Align(
              alignment: Alignment.centerLeft,
              child: BibleCircleButton(
                icon: Icons.arrow_back_rounded,
                onTap: () => Navigator.of(context).maybePop(),
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: _loading
                  ? const CircularProgressIndicator(color: PotulkyColors.gold)
                  : Padding(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.wifi_off_rounded,
                            color: PotulkyColors.cream,
                            size: 40,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            tr('potulky.load_error'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          PotulkyButton(
                            label: tr('potulky.retry'),
                            onPressed: () {
                              setState(() => _loading = true);
                              _load();
                            },
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _topBar(PotulkyDay day) {
    final progress = _step.index / (_Step.values.length - 1);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Column(
        children: [
          Row(
            children: [
              BibleCircleButton(
                icon: _step == _Step.home
                    ? Icons.arrow_back_rounded
                    : Icons.close_rounded,
                tooltip: tr('potulky.close'),
                onTap: () => Navigator.of(context).maybePop(),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('potulky.demo_label').toUpperCase(),
                      style: const TextStyle(
                        color: PotulkyColors.cream,
                        fontSize: 11,
                        letterSpacing: 1.6,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tr(
                        'potulky.day_of',
                        args: ['${day.dayNumber}', '${day.charCount}'],
                      ),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: progress),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutCubic,
              builder: (_, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 5,
                backgroundColor: Colors.white.withValues(alpha: 0.10),
                valueColor: const AlwaysStoppedAnimation(PotulkyColors.gold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepView(PotulkyDay day) {
    switch (_step) {
      case _Step.home:
        return _HomeStep(
          day: day,
          completedBefore: _completedBefore,
          onStart: () => _go(_Step.welcome),
        );
      case _Step.welcome:
        return _WelcomeStep(day: day, onNext: () => _go(_Step.game));
      case _Step.game:
        return WordsearchGame(
          config: day.activity,
          onSolved: () => _go(_Step.unlock),
        );
      case _Step.unlock:
        return _UnlockStep(
          text: day.unlockText,
          onDone: () {
            if (mounted && _step == _Step.unlock) _go(_Step.video);
          },
        );
      case _Step.video:
        return _VideoStep(day: day, onNext: () => _go(_Step.letter));
      case _Step.letter:
        return _LetterStep(day: day, onNext: () => _go(_Step.reflection));
      case _Step.reflection:
        return _ReflectionStep(day: day, onNext: () => _go(_Step.done));
      case _Step.done:
        return _DoneStep(day: day, onClose: () => Navigator.of(context).pop());
    }
  }
}

/* ───────────────────────── 1 · domov ───────────────────────── */

class _HomeStep extends StatelessWidget {
  final PotulkyDay day;
  final bool completedBefore;
  final VoidCallback onStart;
  const _HomeStep({
    required this.day,
    required this.completedBefore,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.sm),
        Text(
          tr('potulky.title'),
          textAlign: TextAlign.center,
          style: HomeV2.serifTitle(context, size: 32, color: Colors.white),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          tr('potulky.intro'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: PotulkyColors.cream,
            fontSize: 15,
            height: 1.45,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        VerseStrip(
          day: day,
          revealed: completedBefore ? {day.letter.position} : const {},
        ),
        const SizedBox(height: AppSpacing.lg),
        PotulkyCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SectionLabel(tr('potulky.day_n', args: ['${day.dayNumber}'])),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: completedBefore
                          ? PotulkyColors.success
                          : PotulkyColors.gold,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      completedBefore
                          ? tr('potulky.badge_done')
                          : tr('potulky.badge_new'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                day.name,
                style: HomeV2.serifTitle(
                  context,
                  size: 30,
                  color: PotulkyColors.text(context),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${day.theme} · ${day.bibleRef}',
                style: TextStyle(
                  fontSize: 15,
                  color: PotulkyColors.muted(context),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              PotulkyButton(
                label: completedBefore
                    ? tr('potulky.start_again')
                    : tr('potulky.start'),
                icon: completedBefore
                    ? Icons.replay_rounded
                    : Icons.play_arrow_rounded,
                onPressed: onStart,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        LockedNextCard(
          title: tr(
            'potulky.next_day',
            args: ['${day.nextDayNumber}', day.nextName],
          ),
        ),
      ],
    );
  }
}

/* ───────────────────────── 2 · uvítanie ───────────────────────── */

class _WelcomeStep extends StatelessWidget {
  final PotulkyDay day;
  final VoidCallback onNext;
  const _WelcomeStep({required this.day, required this.onNext});

  @override
  Widget build(BuildContext context) {
    return PotulkyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DominikBubble(
            text: day.welcomeText,
            trailing: day.welcomeAudioUrl == null
                ? null
                : PotulkyAudioButton(
                    id: 'potulky-demo-welcome',
                    url: day.welcomeAudioUrl!,
                    title: 'Dominik · ${day.name}',
                    autoplay: true,
                  ),
          ),
          const SizedBox(height: AppSpacing.lg),
          PotulkyButton(
            label: tr('potulky.start_activity'),
            icon: Icons.extension_rounded,
            onPressed: onNext,
          ),
        ],
      ),
    );
  }
}

/* ───────────────────────── 4 · odomknutie ───────────────────────── */

class _UnlockStep extends StatefulWidget {
  final String text;
  final VoidCallback onDone;
  const _UnlockStep({required this.text, required this.onDone});

  @override
  State<_UnlockStep> createState() => _UnlockStepState();
}

class _UnlockStepState extends State<_UnlockStep>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();
  Timer? _t;

  @override
  void initState() {
    super.initState();
    HapticFeedback.heavyImpact();
    _t = Timer(const Duration(milliseconds: 3200), widget.onDone);
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onDone,
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.6,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 150,
              height: 150,
              child: AnimatedBuilder(
                animation: _c,
                builder: (_, _) => Stack(
                  alignment: Alignment.center,
                  children: [
                    Transform.scale(
                      scale: 1 + _c.value * 0.6,
                      child: Opacity(
                        opacity: (1 - _c.value) * 0.5,
                        child: Container(
                          width: 128,
                          height: 128,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: PotulkyColors.gold,
                          ),
                        ),
                      ),
                    ),
                    Container(
                      width: 128,
                      height: 128,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [Color(0xFFFFF6DC), PotulkyColors.gold],
                          stops: [0, 0.75],
                        ),
                      ),
                      child: const Icon(
                        Icons.auto_awesome_rounded,
                        color: Colors.white,
                        size: 52,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text(
              widget.text,
              textAlign: TextAlign.center,
              style: HomeV2.serifTitle(
                context,
                size: 26,
                color: PotulkyColors.gold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/* ───────────────────────── 5 · video ───────────────────────── */

class _VideoStep extends StatelessWidget {
  final PotulkyDay day;
  final VoidCallback onNext;
  const _VideoStep({required this.day, required this.onNext});

  @override
  Widget build(BuildContext context) {
    return PotulkyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PotulkyVideoSlot(
            url: day.videoUrl,
            label: '${day.name} · ${day.bibleRef}',
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            day.videoCaption,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: PotulkyColors.muted(context)),
          ),
          const SizedBox(height: AppSpacing.md),
          // Ukážka: bez 95 % zámku (plná séria bude mať férové odomknutie).
          PotulkyButton(label: tr('potulky.continue'), onPressed: onNext),
        ],
      ),
    );
  }
}

/* ───────────────────────── 6 · písmeno ───────────────────────── */

class _LetterStep extends StatefulWidget {
  final PotulkyDay day;
  final VoidCallback onNext;
  const _LetterStep({required this.day, required this.onNext});

  @override
  State<_LetterStep> createState() => _LetterStepState();
}

class _LetterStepState extends State<_LetterStep> {
  bool _added = false;
  Timer? _t;

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _add() {
    HapticFeedback.mediumImpact();
    setState(() => _added = true);
    _t = Timer(const Duration(milliseconds: 1700), widget.onNext);
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.day.letter;
    return Column(
      children: [
        PotulkyCard(
          child: Column(
            children: [
              SectionLabel(tr('potulky.new_letter'), color: PotulkyColors.gold),
              const SizedBox(height: AppSpacing.md),
              AnimatedSlide(
                offset: _added ? const Offset(0, -0.8) : Offset.zero,
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeInCubic,
                child: AnimatedScale(
                  scale: _added ? 0.4 : 1,
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.easeInCubic,
                  child: AnimatedOpacity(
                    opacity: _added ? 0 : 1,
                    duration: const Duration(milliseconds: 700),
                    child: Container(
                      width: 148,
                      height: 148,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFFFF6DC), PotulkyColors.cream],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: PotulkyColors.gold.withValues(alpha: 0.45),
                            blurRadius: 36,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Text(
                        l.char,
                        style: hebrewStyle(
                          size: 92,
                          color: PotulkyColors.goldDeep,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: l.name,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: PotulkyColors.text(context),
                      ),
                    ),
                    TextSpan(
                      text: '  · „${l.sound}“',
                      style: TextStyle(
                        fontSize: 20,
                        color: PotulkyColors.muted(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l.positionText,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  color: PotulkyColors.text(context),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: PotulkyColors.parchment(context),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  l.funfact,
                  style: TextStyle(
                    fontSize: 14.5,
                    height: 1.5,
                    color: PotulkyColors.text(context),
                  ),
                ),
              ),
              if (!_added) ...[
                const SizedBox(height: AppSpacing.lg),
                PotulkyButton(
                  label: tr('potulky.add_to_verse'),
                  icon: Icons.add_rounded,
                  onPressed: _add,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        VerseStrip(
          day: widget.day,
          revealed: _added ? {l.position} : const {},
          flash: _added ? l.position : null,
        ),
      ],
    );
  }
}

/* ───────────────────────── 7 · reflexia ───────────────────────── */

class _ReflectionStep extends StatefulWidget {
  final PotulkyDay day;
  final VoidCallback onNext;
  const _ReflectionStep({required this.day, required this.onNext});

  @override
  State<_ReflectionStep> createState() => _ReflectionStepState();
}

class _ReflectionStepState extends State<_ReflectionStep> {
  bool _parentOpen = false;

  Widget _title(BuildContext context, int n, String text) => Row(
    children: [
      Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: PotulkyColors.primary,
        ),
        child: Text(
          '$n',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(child: SectionLabel(text)),
    ],
  );

  Widget _box(
    BuildContext context, {
    required String label,
    required String text,
    required Color bg,
    required Color fg,
    required IconData icon,
  }) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: 6),
            SectionLabel(label, color: fg),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          text,
          style: TextStyle(
            fontSize: 16,
            height: 1.5,
            color: PotulkyColors.text(context),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final d = widget.day;
    final body = TextStyle(
      fontSize: 17,
      height: 1.6,
      color: PotulkyColors.text(context),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PotulkyCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _title(context, 1, d.catechesis.title),
              const SizedBox(height: AppSpacing.md),
              PotulkyVideoSlot(
                url: d.catechesis.videoUrl,
                label: d.catechesis.videoLabel,
              ),
              const SizedBox(height: AppSpacing.md),
              for (final p in d.catechesisText.split(RegExp(r'\n\n+')))
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(p, style: body),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        PotulkyCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _title(context, 2, d.oratio.title),
              const SizedBox(height: AppSpacing.md),
              PotulkyVideoSlot(
                url: d.oratio.videoUrl,
                label: d.oratio.videoLabel,
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: PotulkyColors.parchment(context),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      d.fixedPrayer,
                      style: HomeV2.serifQuote(
                        context,
                        size: 21,
                        color: PotulkyColors.text(context),
                      ),
                    ),
                    if (d.oratioAudioUrl != null) ...[
                      const SizedBox(height: 8),
                      PotulkyAudioButton(
                        id: 'potulky-demo-oratio',
                        url: d.oratioAudioUrl!,
                        title: '${d.oratio.title} · ${d.name}',
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 20,
                    color: PotulkyColors.accent(context),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(d.openPrompt, style: body)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        PotulkyCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _title(context, 3, d.actio.title),
              const SizedBox(height: AppSpacing.md),
              PotulkyVideoSlot(
                url: d.actio.videoUrl,
                label: d.actio.videoLabel,
              ),
              const SizedBox(height: AppSpacing.md),
              _box(
                context,
                label: tr('potulky.question'),
                text: d.actioQuestion,
                bg: PotulkyColors.soft(context),
                fg: PotulkyColors.accent(context),
                icon: Icons.forum_rounded,
              ),
              const SizedBox(height: 10),
              _box(
                context,
                label: tr('potulky.deed'),
                text: d.actioDeed,
                bg: PotulkyColors.successSoft(context),
                fg: PotulkyColors.success,
                icon: Icons.volunteer_activism_rounded,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _parentLectio(d),
        const SizedBox(height: AppSpacing.lg),
        PotulkyButton(
          label: tr('potulky.done_button'),
          icon: Icons.check_rounded,
          onPressed: widget.onNext,
        ),
      ],
    );
  }

  Widget _parentLectio(PotulkyDay d) {
    TextSpan line(String k, String v) => TextSpan(
      children: [
        TextSpan(
          text: '$k: ',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        TextSpan(text: '$v\n\n'),
      ],
    );
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => setState(() => _parentOpen = !_parentOpen),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  const Icon(
                    Icons.family_restroom_rounded,
                    color: PotulkyColors.cream,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      tr('potulky.parent_lectio'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _parentOpen ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: const Icon(
                      Icons.expand_more_rounded,
                      color: PotulkyColors.cream,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 220),
            crossFadeState: _parentOpen
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: const SizedBox(width: double.infinity),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.md,
              ),
              child: Text.rich(
                TextSpan(
                  style: const TextStyle(
                    color: PotulkyColors.cream,
                    fontSize: 15,
                    height: 1.5,
                  ),
                  children: [
                    line(tr('potulky.parent_text'), d.parentTextRef),
                    line('Meditatio', d.parentMeditatio),
                    line('Oratio', d.parentOratio),
                    line('Actio', d.parentActio),
                    TextSpan(
                      text: d.parentNote,
                      style: const TextStyle(fontStyle: FontStyle.italic),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/* ───────────────────────── 8 · splnené ───────────────────────── */

class _DoneStep extends StatelessWidget {
  final PotulkyDay day;
  final VoidCallback onClose;
  const _DoneStep({required this.day, required this.onClose});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PotulkyCard(
          child: Column(
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: PotulkyColors.success,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: Colors.white,
                  size: 44,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                tr('potulky.done_title'),
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: PotulkyColors.success,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                day.doneSummary,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 17,
                  height: 1.5,
                  color: PotulkyColors.text(context),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        VerseStrip(day: day, revealed: {day.letter.position}),
        const SizedBox(height: AppSpacing.md),
        LockedNextCard(title: '${day.nextName} — ${day.nextTheme}'),
        const SizedBox(height: AppSpacing.md),
        PotulkyCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DominikBubble(text: day.doneFarewell),
              const SizedBox(height: AppSpacing.lg),
              PotulkyButton(
                label: tr('potulky.close').toUpperCase(),
                icon: Icons.close_rounded,
                outlined: true,
                onPressed: onClose,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        _SupportCard(),
      ],
    );
  }
}

/// Nenásilná prosba o podporu — ukážka slúži aj na získanie podporovateľov.
class _SupportCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: PotulkyColors.gold.withValues(alpha: 0.4)),
        color: PotulkyColors.gold.withValues(alpha: 0.08),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('potulky.support_title'),
            style: HomeV2.serifTitle(context, size: 20, color: Colors.white),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            tr('potulky.support_text'),
            style: const TextStyle(
              color: PotulkyColors.cream,
              fontSize: 14.5,
              height: 1.5,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: PotulkyColors.gold,
                padding: EdgeInsets.zero,
              ),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => DonationScreen(
                    campaign: 'potulky',
                    campaignTitle: tr('projects.potulky.hero_title'),
                  ),
                  settings: const RouteSettings(name: '/donation/potulky'),
                ),
              ),
              icon: const Icon(Icons.favorite_rounded, size: 18),
              label: Text(
                tr('potulky.support_button'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
