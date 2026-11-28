import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../bible/widgets/bible_hero.dart';
import '../../bible/widgets/bible_pill.dart';
import '../../screens/donation_screen.dart';
import '../../shared/app_orientation.dart';
import '../../shared/app_spacing.dart';
import '../../widgets/home_v2/home_v2_tokens.dart';
import '../potulky_models.dart';
import '../potulky_service.dart';
import '../widgets/potulky_fullscreen_video.dart';
import '../widgets/potulky_ui.dart';
import '../widgets/wordsearch_game.dart';

/// Potulky Bibliou — ukážkový deň (Abrahám), 10 kariet: domov → uvítanie →
/// hra → odomknutie → video → písmeno → zamyslenie → modlitba → výzva →
/// splnené. Len SK, obsah z `/api/public/potulky/demo`.
///
/// Celé Potulky sú NA LEŽATO (rozhodnutie Dušana): pri vstupe sa zamkne
/// landscape, pri odchode sa vráti orientácia appky ([AppOrientation]).
class PotulkyDemoScreen extends StatefulWidget {
  const PotulkyDemoScreen({super.key});

  @override
  State<PotulkyDemoScreen> createState() => _PotulkyDemoScreenState();
}

/// Kroky dňa — každý je jedna karta; reflexia sú 3 samostatné karty.
enum _Step {
  home,
  welcome,
  game,
  unlock,
  video,
  letter,
  catechesis,
  oratio,
  actio,
  done,
}

class _PotulkyDemoScreenState extends State<PotulkyDemoScreen> {
  final _service = PotulkyService.instance;
  PotulkyDay? _day;
  bool _loading = true;
  bool _completedBefore = false;
  _Step _step = _Step.home;
  bool _introChecked = false;

  @override
  void initState() {
    super.initState();
    AppOrientation.lockLandscape();
    _load();
  }

  @override
  void dispose() {
    AppOrientation.lockDefault();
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
    _maybeAutoIntro();
  }

  /// Pri prvom otvorení ukážky sa úvodné video série spustí samo
  /// (po čerstvom načítaní dňa, aby URL nebola zo zastaranej cache).
  Future<void> _maybeAutoIntro() async {
    final url = _day?.introVideoUrl;
    if (_introChecked || url == null) return;
    _introChecked = true;
    if (await _service.isIntroSeen() || !mounted) return;
    await _openIntro();
  }

  Future<void> _openIntro() async {
    final url = _day?.introVideoUrl;
    if (url == null) return;
    await openPotulkyVideo(context, url: url, title: tr('potulky.watch_intro'));
    await _service.markIntroSeen();
  }

  void _go(_Step s) {
    setState(() => _step = s);
    if (s == _Step.done) {
      _service.markCompleted();
      _completedBefore = true;
    }
  }

  /// Dar je mimo Potuliek → na čas daru späť na výšku, potom znova ležato.
  Future<void> _openSupport() async {
    await AppOrientation.lockDefault();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DonationScreen(
          campaign: 'potulky',
          campaignTitle: tr('projects.potulky.hero_title'),
        ),
        settings: const RouteSettings(name: '/donation/potulky'),
      ),
    );
    if (mounted) await AppOrientation.lockLandscape();
  }

  @override
  Widget build(BuildContext context) {
    final day = _day;
    return PopScope(
      // Orientácia appky sa vracia už pri odchode (nie až po animácii).
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) AppOrientation.lockDefault();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: HomeV2.isDark(context)
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: HomeV2.background(context),
          // Jemný prechod hore ako BibleHero (bez veľkého hero — sme na ležato).
          body: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0, 0.45],
                colors: [
                  HomeV2.primary.withValues(
                    alpha: HomeV2.isDark(context) ? 0.32 : 0.14,
                  ),
                  HomeV2.background(context),
                ],
              ),
            ),
            // V landscape je výrez/Dynamic Island po stranách → SafeArea všade.
            child: SafeArea(
              child: day == null
                  ? _emptyState()
                  : Column(
                      children: [
                        _topBar(day),
                        Expanded(
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 1100),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  AppSpacing.lg,
                                  0,
                                  AppSpacing.lg,
                                  AppSpacing.md,
                                ),
                                // Výmena kariet: nová prichádza sprava,
                                // jemne sa zväčší a zosvetlí.
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 360),
                                  switchInCurve: Curves.easeOutCubic,
                                  switchOutCurve: Curves.easeInCubic,
                                  layoutBuilder: (current, previous) =>
                                      Stack(children: [...previous, ?current]),
                                  transitionBuilder: (child, anim) =>
                                      FadeTransition(
                                        opacity: anim,
                                        child: SlideTransition(
                                          position: Tween(
                                            begin: const Offset(0.06, 0),
                                            end: Offset.zero,
                                          ).animate(anim),
                                          child: ScaleTransition(
                                            scale: Tween(
                                              begin: 0.96,
                                              end: 1.0,
                                            ).animate(anim),
                                            child: child,
                                          ),
                                        ),
                                      ),
                                  child: PotulkyStepCard(
                                    key: ValueKey(_step),
                                    child: _stepView(day),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Stack(
      children: [
        Positioned(
          top: AppSpacing.sm,
          left: AppSpacing.lg,
          child: BibleCircleButton(
            icon: Icons.arrow_back_rounded,
            onTap: () => Navigator.of(context).maybePop(),
          ),
        ),
        Center(
          child: _loading
              ? const CircularProgressIndicator(color: HomeV2.primary)
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.wifi_off_rounded,
                          color: HomeV2.textMuted(context),
                          size: 40,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          tr('potulky.load_error'),
                          textAlign: TextAlign.center,
                          style: potulkyBody(context, size: 16),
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
    );
  }

  /// Kompaktná lišta (na ležato je výška vzácna): zavrieť · názov · priebeh.
  Widget _topBar(PotulkyDay day) {
    final progress = _step.index / (_Step.values.length - 1);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xs,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          BibleCircleButton(
            icon: _step == _Step.home
                ? Icons.arrow_back_rounded
                : Icons.close_rounded,
            tooltip: tr('potulky.close'),
            onTap: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: AppSpacing.md),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 280),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  tr('potulky.title'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: HomeV2.serifTitle(context, size: 19),
                ),
                Text(
                  '${tr('potulky.demo_badge')} · ${tr('potulky.day_of', args: ['${day.dayNumber}', '${day.charCount}'])}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: HomeV2.textMuted(context),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          // Tajná veta stále na očiach + tenký priebeh dňa pod ňou.
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                MiniVerseStrip(
                  day: day,
                  revealed: _completedBefore || _step.index > _Step.letter.index
                      ? {day.letter.position}
                      : const {},
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: progress),
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => LinearProgressIndicator(
                      value: v,
                      minHeight: 3,
                      backgroundColor: PotulkyColors.tint(context),
                      valueColor: const AlwaysStoppedAnimation(HomeV2.primary),
                    ),
                  ),
                ),
              ],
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
          onIntro: day.introVideoUrl == null ? null : _openIntro,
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
        return _LetterStep(day: day, onNext: () => _go(_Step.catechesis));
      case _Step.catechesis:
        return _CatechesisStep(day: day, onNext: () => _go(_Step.oratio));
      case _Step.oratio:
        return _OratioStep(day: day, onNext: () => _go(_Step.actio));
      case _Step.actio:
        return _ActioStep(day: day, onNext: () => _go(_Step.done));
      case _Step.done:
        return _DoneStep(
          day: day,
          onClose: () => Navigator.of(context).maybePop(),
          onSupport: _openSupport,
        );
    }
  }
}

/* ───────────────────────── 1 · domov ───────────────────────── */

class _HomeStep extends StatelessWidget {
  final PotulkyDay day;
  final bool completedBefore;
  final VoidCallback onStart;
  final VoidCallback? onIntro;
  const _HomeStep({
    required this.day,
    required this.completedBefore,
    required this.onStart,
    this.onIntro,
  });

  @override
  Widget build(BuildContext context) {
    return TwoPane(
      left: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr('potulky.title'),
            style: HomeV2.serifTitle(context, size: 30),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            tr('potulky.intro'),
            style: TextStyle(
              color: HomeV2.textMuted(context),
              fontSize: 15,
              height: 1.5,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          VerseStrip(
            day: day,
            revealed: completedBefore ? {day.letter.position} : const {},
          ),
          if (onIntro != null) ...[
            const SizedBox(height: AppSpacing.md),
            // Nenápadné sekundárne tlačidlo — úvod série kedykoľvek znova.
            Align(
              alignment: Alignment.centerLeft,
              child: BiblePill(
                label: tr('potulky.watch_intro'),
                icon: Icons.play_circle_rounded,
                selected: false,
                onTap: onIntro!,
              ),
            ),
          ],
        ],
      ),
      right: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PotulkySection(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: SectionLabel(
                        tr('potulky.day_n', args: ['${day.dayNumber}']),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: completedBefore
                            ? PotulkyColors.success
                            : HomeV2.primary,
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
                    size: 28,
                    color: HomeV2.textDark(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${day.theme} · ${day.bibleRef}',
                  style: TextStyle(
                    fontSize: 15,
                    color: HomeV2.textMuted(context),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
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
      ),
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
    return TwoPane(
      leftFlex: 2,
      rightFlex: 3,
      left: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (day.illustrationUrl != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: AspectRatio(
                aspectRatio: 4 / 3,
                child: Image.network(
                  day.illustrationUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      const Center(child: DominikAvatar(size: 120)),
                ),
              ),
            )
          else
            const DominikAvatar(size: 132),
          const SizedBox(height: AppSpacing.md),
          Text('Dominik', style: HomeV2.serifTitle(context, size: 22)),
          const SizedBox(height: 2),
          Text(
            tr('potulky.guide'),
            style: TextStyle(color: HomeV2.textMuted(context), fontSize: 13),
          ),
        ],
      ),
      right: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DominikBubble(
            text: day.welcomeText,
            showAvatar: false,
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
    // Na ležato vedľa seba: žiara vľavo, nápis vpravo (výška ~300 pt).
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onDone,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 190,
                height: 190,
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (_, _) => Stack(
                    alignment: Alignment.center,
                    children: [
                      Transform.scale(
                        scale: 1 + _c.value * 0.45,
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
              const SizedBox(width: AppSpacing.xl),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Text(
                  widget.text,
                  style: HomeV2.serifTitle(context, size: 30),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/* ───────────────────────── 5 · video ───────────────────────── */

class _VideoStep extends StatefulWidget {
  final PotulkyDay day;
  final VoidCallback onNext;
  const _VideoStep({required this.day, required this.onNext});

  @override
  State<_VideoStep> createState() => _VideoStepState();
}

class _VideoStepState extends State<_VideoStep> {
  String get _title => '${widget.day.name} · ${widget.day.bibleRef}';

  @override
  void initState() {
    super.initState();
    // Hlavné video sa otvára rovno na celú obrazovku.
    final url = widget.day.videoUrl;
    if (url != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) openPotulkyVideo(context, url: url, title: _title);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.day;
    return TwoPane(
      leftFlex: 3,
      rightFlex: 2,
      left: PotulkyVideoSlot(
        url: d.videoUrl,
        posterUrl: d.videoPosterUrl,
        label: _title,
      ),
      right: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(d.name, style: HomeV2.serifTitle(context, size: 28)),
          const SizedBox(height: 4),
          Text(
            '${d.theme} · ${d.bibleRef}',
            style: TextStyle(color: HomeV2.textMuted(context), fontSize: 14),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(d.videoCaption, style: potulkyBody(context, size: 16)),
          const SizedBox(height: AppSpacing.lg),
          if (d.videoUrl != null) ...[
            PotulkyButton(
              label: tr('potulky.watch_again'),
              icon: Icons.play_arrow_rounded,
              outlined: true,
              onPressed: () =>
                  openPotulkyVideo(context, url: d.videoUrl!, title: _title),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          // Ukážka: bez 95 % zámku (plná séria bude mať férové odomknutie).
          PotulkyButton(
            label: tr('potulky.continue'),
            icon: Icons.arrow_forward_rounded,
            onPressed: widget.onNext,
          ),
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
    return TwoPane(
      leftFlex: 2,
      rightFlex: 3,
      left: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SectionLabel(
            tr('potulky.new_letter'),
            color: HomeV2.isDark(context)
                ? PotulkyColors.gold
                : PotulkyColors.goldDeep,
          ),
          const SizedBox(height: AppSpacing.md),
          AnimatedSlide(
            offset: _added ? const Offset(0.9, -0.2) : Offset.zero,
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeInCubic,
            child: AnimatedScale(
              scale: _added ? 0.35 : 1,
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeInCubic,
              child: AnimatedOpacity(
                opacity: _added ? 0 : 1,
                duration: const Duration(milliseconds: 700),
                child: Container(
                  width: 168,
                  height: 168,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(30),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFFFF6DC), Color(0xFFF1E3C4)],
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
                    textScaler: TextScaler.noScaling,
                    style: hebrewStyle(
                      size: 104,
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
                  style: HomeV2.serifTitle(context, size: 24),
                ),
                TextSpan(
                  text: '  · „${l.sound}“',
                  style: TextStyle(
                    fontSize: 18,
                    color: HomeV2.textMuted(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      right: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l.positionText,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: HomeV2.textDark(context),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: PotulkyColors.tint(context),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  l.funfact,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.5,
                    color: HomeV2.textDark(context),
                  ),
                ),
              ),
              if (!_added) ...[
                const SizedBox(height: AppSpacing.md),
                PotulkyButton(
                  label: tr('potulky.add_to_verse'),
                  icon: Icons.add_rounded,
                  onPressed: _add,
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          VerseStrip(
            day: widget.day,
            revealed: _added ? {l.position} : const {},
            flash: _added ? l.position : null,
          ),
        ],
      ),
    );
  }
}

/* ──────────────── 7–9 · zamyslenie, modlitba, výzva ──────────────── */

/// Karta jednej časti reflexie: video vľavo, text vpravo + tlačidlo Ďalej.
class _ReflectionCard extends StatelessWidget {
  final int n;
  final ReflectionPart part;
  final List<Widget> body;
  final String buttonLabel;
  final IconData buttonIcon;
  final VoidCallback onNext;
  const _ReflectionCard({
    required this.n,
    required this.part,
    required this.body,
    required this.buttonLabel,
    required this.buttonIcon,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return TwoPane(
      leftFlex: 2,
      rightFlex: 3,
      left: PotulkyVideoSlot(url: part.videoUrl, label: part.videoLabel),
      right: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: HomeV2.primary,
                ),
                child: Text(
                  '$n/3',
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: SectionLabel(part.title)),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          ...body,
          const SizedBox(height: AppSpacing.md),
          PotulkyButton(
            label: buttonLabel,
            icon: buttonIcon,
            onPressed: onNext,
          ),
        ],
      ),
    );
  }
}

class _CatechesisStep extends StatelessWidget {
  final PotulkyDay day;
  final VoidCallback onNext;
  const _CatechesisStep({required this.day, required this.onNext});

  @override
  Widget build(BuildContext context) {
    return _ReflectionCard(
      n: 1,
      part: day.catechesis,
      buttonLabel: tr('potulky.next'),
      buttonIcon: Icons.arrow_forward_rounded,
      onNext: onNext,
      body: [
        for (final p in day.catechesisText.split(RegExp(r'\n\n+')))
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(p, style: potulkyBody(context)),
          ),
      ],
    );
  }
}

class _OratioStep extends StatelessWidget {
  final PotulkyDay day;
  final VoidCallback onNext;
  const _OratioStep({required this.day, required this.onNext});

  @override
  Widget build(BuildContext context) {
    return _ReflectionCard(
      n: 2,
      part: day.oratio,
      buttonLabel: tr('potulky.next'),
      buttonIcon: Icons.arrow_forward_rounded,
      onNext: onNext,
      body: [
        PotulkySection(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                day.fixedPrayer,
                style: HomeV2.serifQuote(
                  context,
                  size: 21,
                  color: HomeV2.textDark(context),
                ),
              ),
              if (day.oratioAudioUrl != null) ...[
                const SizedBox(height: 8),
                PotulkyAudioButton(
                  id: 'potulky-demo-oratio',
                  url: day.oratioAudioUrl!,
                  title: '${day.oratio.title} · ${day.name}',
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
              color: HomeV2.iconAccent(context),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(day.openPrompt, style: potulkyBody(context))),
          ],
        ),
      ],
    );
  }
}

class _ActioStep extends StatefulWidget {
  final PotulkyDay day;
  final VoidCallback onNext;
  const _ActioStep({required this.day, required this.onNext});

  @override
  State<_ActioStep> createState() => _ActioStepState();
}

class _ActioStepState extends State<_ActioStep> {
  bool _parentOpen = false;

  Widget _box({
    required String label,
    required String text,
    required Color bg,
    required Color fg,
    required IconData icon,
  }) => PotulkySection(
    color: bg,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: 6),
            Expanded(child: SectionLabel(label, color: fg)),
          ],
        ),
        const SizedBox(height: 6),
        Text(text, style: potulkyBody(context, size: 16)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final d = widget.day;
    return _ReflectionCard(
      n: 3,
      part: d.actio,
      buttonLabel: tr('potulky.done_button'),
      buttonIcon: Icons.check_rounded,
      onNext: widget.onNext,
      body: [
        _box(
          label: tr('potulky.question'),
          text: d.actioQuestion,
          bg: PotulkyColors.tint(context),
          fg: HomeV2.iconAccent(context),
          icon: Icons.forum_rounded,
        ),
        const SizedBox(height: 10),
        _box(
          label: tr('potulky.deed'),
          text: d.actioDeed,
          bg: PotulkyColors.successSoft(context),
          fg: PotulkyColors.successText(context),
          icon: Icons.volunteer_activism_rounded,
        ),
        const SizedBox(height: 10),
        _parentLectio(d),
      ],
    );
  }

  /// „Pre rodiča: dnešné Lectio“ — súčasť karty Výzva, rozbaľovacie.
  Widget _parentLectio(PotulkyDay d) {
    TextSpan line(String k, String v) => TextSpan(
      children: [
        TextSpan(
          text: '$k: ',
          style: TextStyle(
            color: HomeV2.textDark(context),
            fontWeight: FontWeight.w700,
          ),
        ),
        TextSpan(text: '$v\n\n'),
      ],
    );
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(HomeV2.radiusSm),
        border: Border.all(
          color: HomeV2.textMuted(context).withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(HomeV2.radiusSm),
            onTap: () => setState(() => _parentOpen = !_parentOpen),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Icon(
                    Icons.family_restroom_rounded,
                    color: HomeV2.iconAccent(context),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      tr('potulky.parent_lectio'),
                      style: TextStyle(
                        color: HomeV2.textDark(context),
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _parentOpen ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      Icons.expand_more_rounded,
                      color: HomeV2.textMuted(context),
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
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Text.rich(
                TextSpan(
                  style: TextStyle(
                    color: HomeV2.textMuted(context),
                    fontSize: 15,
                    height: 1.6,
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
  final VoidCallback onSupport;
  const _DoneStep({
    required this.day,
    required this.onClose,
    required this.onSupport,
  });

  @override
  Widget build(BuildContext context) {
    return TwoPane(
      left: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: PotulkyColors.success,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: Colors.white,
                  size: 38,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                tr('potulky.done_title'),
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: PotulkyColors.successText(context),
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                day.doneSummary,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  height: 1.5,
                  color: HomeV2.textDark(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          VerseStrip(day: day, revealed: {day.letter.position}),
        ],
      ),
      right: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DominikBubble(text: day.doneFarewell),
              const SizedBox(height: AppSpacing.md),
              PotulkyButton(
                label: tr('potulky.close').toUpperCase(),
                icon: Icons.close_rounded,
                outlined: true,
                onPressed: onClose,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          LockedNextCard(title: '${day.nextName} — ${day.nextTheme}'),
          const SizedBox(height: AppSpacing.md),
          _SupportCard(onSupport: onSupport),
        ],
      ),
    );
  }
}

/// Nenásilná prosba o podporu — ukážka slúži aj na získanie podporovateľov.
class _SupportCard extends StatelessWidget {
  final VoidCallback onSupport;
  const _SupportCard({required this.onSupport});

  @override
  Widget build(BuildContext context) {
    return PotulkySection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('potulky.support_title'),
            style: HomeV2.serifTitle(context, size: 18),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            tr('potulky.support_text'),
            style: TextStyle(
              color: HomeV2.textMuted(context),
              fontSize: 14,
              height: 1.5,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          BiblePill(
            label: tr('potulky.support_button'),
            icon: Icons.favorite_rounded,
            selected: false,
            onTap: onSupport,
          ),
        ],
      ),
    );
  }
}
