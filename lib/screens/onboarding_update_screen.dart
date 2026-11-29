import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/lectio_audio_mode.dart';
import '../shared/app_colors.dart';
import '../shared/app_spacing.dart';
import '../widgets/home_v2/home_v2_tokens.dart';

/// Krátka „Čo je nové" obrazovka pre existujúcich používateľov po update.
/// Zobrazí sa raz (gate v `main.dart` podľa `onboarding_version`).
/// Bez výberu jazyka — existujúci používateľ ho už má nastavený (mení sa
/// v Nastaveniach); nové jazyky oznamuje feature karta.
class OnboardingUpdateScreen extends StatefulWidget {
  final VoidCallback onComplete;
  const OnboardingUpdateScreen({super.key, required this.onComplete});

  @override
  State<OnboardingUpdateScreen> createState() => _OnboardingUpdateScreenState();
}

class _OnboardingUpdateScreenState extends State<OnboardingUpdateScreen> {
  // Novinky AKTUÁLNEJ verzie (v11.3 — Vianoce 2026, darček: Biblia v SK)
  // — pri ďalšom update uprav (staré presuň pod oddeľovač do
  // [_featuresPrev], alebo ich vymeň úplne). Nezabudni zvýšiť
  // `kCurrentOnboardingVersion` v main.dart, inak sa obrazovka nikomu neukáže.
  static const _featuresNew = [
    (icon: Icons.menu_book_rounded, key: 'bible'), // len SK
    (icon: Icons.headphones_rounded, key: 'bible_audio'), // len SK
    (icon: Icons.explore_rounded, key: 'potulky'), // len SK — ukážkový deň Abrahám
    (icon: Icons.play_circle_rounded, key: 'audio_fix'),
  ];

  // Novinky predchádzajúcej verzie (v11.2.6 — Advent 2026) — pod oddeľovačom.
  static const _featuresPrev = [
    (icon: Icons.local_fire_department_rounded, key: 'advent'),
    (icon: Icons.record_voice_over_rounded, key: 'advent_voices'),
  ];

  /// 11.3: voľba hlasu lectia (len SK — jednohlas sa generuje len po slovensky).
  /// Uloží sa pri „Pokračovať“ aj bez zmeny → Umami `lectio_audio_choice`
  /// (source whats_new) ukáže, koľkí si nechali dva hlasy a koľkí zvolili jeden.
  String _voice = LectioAudioMode.duo;

  @override
  void initState() {
    super.initState();
    LectioAudioMode.load().then((s) {
      if (mounted) setState(() => _voice = s.oneVoice ? LectioAudioMode.one : LectioAudioMode.duo);
    });
  }

  bool get _showVoiceChoice =>
      LectioAudioMode.voiceChoiceAvailable(context.locale.languageCode);

  bool _showFeature(String key) =>
      !{'eshop', 'cod', 'bible', 'bible_audio', 'potulky'}.contains(key) || context.locale.languageCode == 'sk';

  @override
  Widget build(BuildContext context) {
    final isDark = HomeV2.isDark(context);
    final mq = MediaQuery.of(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: HomeV2.background(context),
        body: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/images/pozadie_slide.png',
                fit: BoxFit.cover,
                opacity: AlwaysStoppedAnimation(isDark ? 0.12 : 0.20),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.xl,
                        AppSpacing.xxl,
                        AppSpacing.xl,
                        AppSpacing.lg,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.auto_awesome_rounded,
                              size: 30,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          Text(
                            tr('onboarding_update.title'),
                            style: HomeV2.serifTitle(context, size: 28, height: 1.1),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            tr('onboarding_update.subtitle'),
                            style: TextStyle(
                              fontSize: 15,
                              height: 1.5,
                              color: HomeV2.textMuted(context),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xl),

                          // Novinky aktuálnej verzie (v11.3)
                          ..._featuresNew.where((f) => _showFeature(f.key)).map(
                                (f) => _FeatureCard(
                                  icon: f.icon,
                                  title: tr(
                                      'onboarding_update.feat_${f.key}_title'),
                                  description: tr(
                                      'onboarding_update.feat_${f.key}_desc'),
                                ),
                              ),

                          if (_showVoiceChoice)
                            _VoiceChoiceCard(
                              value: _voice,
                              onChanged: (v) {
                                HapticFeedback.selectionClick();
                                setState(() => _voice = v);
                              },
                            ),

                          // Oddeľovač — novinky predchádzajúcej verzie
                          _SectionDivider(
                            label: tr('onboarding_update.prev_section'),
                          ),

                          ..._featuresPrev.where((f) => _showFeature(f.key)).map(
                                (f) => _FeatureCard(
                                  icon: f.icon,
                                  title: tr(
                                      'onboarding_update.feat_${f.key}_title'),
                                  description: tr(
                                      'onboarding_update.feat_${f.key}_desc'),
                                ),
                              ),
                        ],
                      ),
                    ),
                  ),

                  // Pokračovať
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.xl,
                      AppSpacing.sm,
                      AppSpacing.xl,
                      mq.padding.bottom + AppSpacing.md,
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          if (_showVoiceChoice) {
                            LectioAudioMode.save(voice: _voice, source: 'whats_new');
                          }
                          widget.onComplete();
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.lg,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.full),
                          ),
                        ),
                        child: Text(
                          tr('onboarding_update.continue'),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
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
}

/// Oddeľovač sekcie „predchádzajúca verzia" — čiara s textom v strede.
class _SectionDivider extends StatelessWidget {
  final String label;
  const _SectionDivider({required this.label});

  @override
  Widget build(BuildContext context) {
    final line = Expanded(
      child: Divider(
        height: 1,
        color: HomeV2.textMuted(context).withValues(alpha: 0.3),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: Row(
        children: [
          line,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
                color: HomeV2.textMuted(context),
              ),
            ),
          ),
          line,
        ],
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  const _FeatureCard({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: HomeV2.card(context),
        borderRadius: BorderRadius.circular(HomeV2.radius),
        boxShadow: HomeV2.softShadowSm(context),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 22, color: HomeV2.iconAccent(context)),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: HomeV2.textDark(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: HomeV2.textMuted(context),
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

/// Karta „Jeden alebo dva hlasy“ s výberom priamo v „Čo je nové“ (11.3).
class _VoiceChoiceCard extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const _VoiceChoiceCard({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    Widget option(String v, IconData icon, String label) {
      final selected = value == v;
      return Expanded(
        child: Semantics(
          selected: selected,
          button: true,
          child: Material(
            color: selected
                ? AppColors.primary.withValues(alpha: 0.12)
                : Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              side: BorderSide(
                color: selected
                    ? AppColors.primary
                    : HomeV2.textMuted(context).withValues(alpha: 0.3),
                width: selected ? 1.5 : 1,
              ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.md),
              onTap: () => onChanged(v),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: AppSpacing.md,
                  horizontal: AppSpacing.sm,
                ),
                child: Column(
                  children: [
                    Icon(
                      icon,
                      size: 22,
                      color: selected
                          ? HomeV2.iconAccent(context)
                          : HomeV2.textMuted(context),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        color: HomeV2.textDark(context),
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

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: HomeV2.card(context),
        borderRadius: BorderRadius.circular(HomeV2.radius),
        boxShadow: HomeV2.softShadowSm(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.record_voice_over_rounded,
                  size: 22,
                  color: HomeV2.iconAccent(context),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('onboarding_update.feat_voices_title'),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: HomeV2.textDark(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tr('onboarding_update.feat_voices_desc'),
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.45,
                        color: HomeV2.textMuted(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              option(
                LectioAudioMode.duo,
                Icons.people_alt_rounded,
                tr('settings_screen.lectio_audio.voice_duo'),
              ),
              const SizedBox(width: AppSpacing.sm),
              option(
                LectioAudioMode.one,
                Icons.record_voice_over_rounded,
                tr('settings_screen.lectio_audio.voice_one'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
