import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:flutter_svg/flutter_svg.dart';

import '../services/lectio_audio_mode.dart';
import '../shared/social_channels.dart';
import '../widgets/home_v2/follow_us_card.dart';
import '../services/umami_analytics_service.dart';
import '../utils/app_logger.dart';
import '../widgets/video/whats_new_video_screen.dart';
import '../shared/app_colors.dart';
import '../shared/app_spacing.dart';
import '../widgets/home_v2/home_v2_tokens.dart';

/// Krátka „Čo je nové" obrazovka pre existujúcich používateľov po update.
/// Zobrazí sa raz (gate v `main.dart` podľa `onboarding_version`).
/// Bez výberu jazyka — existujúci používateľ ho už má nastavený (mení sa
/// v Nastaveniach); nové jazyky oznamuje feature karta.
class OnboardingUpdateScreen extends StatefulWidget {
  final VoidCallback onComplete;

  /// Verzia „Čo je nové“ (kCurrentOnboardingVersion) — kľúč videa v
  /// `whats_new_videos` (admin → Aktualizácia appky).
  final int onboardingVersion;

  /// Otvorené z Nastavení → O aplikácii (nie pri prvom štarte po update) —
  /// voľba hlasu sa v Umami zapíše so `source: about`.
  final bool fromAbout;

  /// Verzia „Čo je nové“, ktorú používateľ videl naposledy (z preferences).
  /// Voľba hlasu (11.3 = verzia 8) sa ukáže len tomu, kto ju ešte nevidel —
  /// inak by sa v Umami `lectio_audio_choice` zapísala znova.
  final int seenVersion;
  const OnboardingUpdateScreen({
    super.key,
    required this.onComplete,
    required this.onboardingVersion,
    this.fromAbout = false,
    this.seenVersion = 0,
  });

  @override
  State<OnboardingUpdateScreen> createState() => _OnboardingUpdateScreenState();
}

class _OnboardingUpdateScreenState extends State<OnboardingUpdateScreen> {
  // Novinky AKTUÁLNEJ verzie (v11.4.1 — december 2026) + za nimi karta
  // „Sledujte nás“ podľa jazyka ([socialChannelForLang], FR ju nemá)
  // — pri ďalšom update uprav (staré presuň pod oddeľovač do
  // [_featuresPrev], alebo ich vymeň úplne). Nezabudni zvýšiť
  // `kCurrentOnboardingVersion` v shared/onboarding_version.dart, inak sa obrazovka nikomu neukáže.
  static const _featuresNew = [
    (icon: Icons.shield_rounded, key: 'privacy'),
    (icon: Icons.download_rounded, key: 'data_export'),
  ];

  // Novinky predchádzajúcej verzie (v11.4 — december 2026) — pod oddeľovačom.
  static const _featuresPrev = [
    (icon: Icons.auto_stories_rounded, key: 'sepia'),
    (icon: Icons.download_for_offline_rounded, key: 'bible_offline'), // len SK
    (icon: Icons.edit_note_rounded, key: 'bible_note'), // len SK
    (icon: Icons.image_rounded, key: 'share_image'),
    (icon: Icons.bookmark_rounded, key: 'reader_bookmark'),
    (icon: Icons.lock_rounded, key: 'confession_guide'),
  ];

  /// 11.3: voľba hlasu lectia (len SK — jednohlas sa generuje len po slovensky).
  /// Uloží sa pri „Pokračovať“ aj bez zmeny → Umami `lectio_audio_choice`
  /// (source whats_new) ukáže, koľkí si nechali dva hlasy a koľkí zvolili jeden.
  String _voice = LectioAudioMode.duo;

  /// Video o novinkách (Vimeo) pre jazyk appky — null = tlačidlo sa neukáže.
  String? _videoUrl;

  @override
  void initState() {
    super.initState();
    LectioAudioMode.load().then((s) {
      if (mounted) {
        setState(
          () => _voice = s.oneVoice ? LectioAudioMode.one : LectioAudioMode.duo,
        );
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadVideo());
  }

  Future<void> _loadVideo() async {
    try {
      final row = await Supabase.instance.client
          .from('whats_new_videos')
          .select('url')
          .eq('onboarding_version', widget.onboardingVersion)
          .eq('lang', context.locale.languageCode)
          .maybeSingle()
          .timeout(const Duration(seconds: 6));
      final url = (row?['url'] as String?)?.trim();
      if (mounted && url != null && url.isNotEmpty) {
        setState(() => _videoUrl = url);
        // Menovateľ pre „koľkí z tých, čo tlačidlo videli, video otvorili“.
        UmamiAnalyticsService().trackEvent(
          'whats_new_video',
          eventData: {
            'action': 'shown',
            'source': widget.fromAbout ? 'about' : 'whats_new',
          },
        );
      }
    } catch (e) {
      // Offline / chyba → bez tlačidla, obrazovka funguje ďalej.
      appLogger.d('Čo je nové: video sa nenačítalo: $e');
    }
  }

  /// Pred spustením otázka „so zvukom / bez zvuku“ (Dušan 29. 11.).
  Future<void> _playVideo() async {
    final url = _videoUrl;
    if (url == null) return;
    HapticFeedback.lightImpact();
    final muted = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: HomeV2.card(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.lg,
            AppSpacing.xl,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                tr('onboarding_update.video_sound_title'),
                textAlign: TextAlign.center,
                style: HomeV2.serifTitle(ctx, size: 20),
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton.icon(
                onPressed: () => Navigator.pop(ctx, false),
                icon: const Icon(Icons.volume_up_rounded),
                label: Text(tr('onboarding_update.video_sound_on')),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: () => Navigator.pop(ctx, true),
                icon: const Icon(Icons.volume_off_rounded),
                label: Text(tr('onboarding_update.video_sound_off')),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (muted == null || !mounted) return;
    UmamiAnalyticsService().trackEvent(
      'whats_new_video',
      eventData: {'action': 'open', 'sound': muted ? 'off' : 'on'},
    );
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => WhatsNewVideoScreen(url: url, muted: muted),
        settings: const RouteSettings(name: '/whats-new/video'),
      ),
    );
  }

  bool get _showVoiceChoice =>
      LectioAudioMode.voiceChoiceAvailable(context.locale.languageCode) &&
      (widget.fromAbout || widget.seenVersion < 8);

  bool _showFeature(String key) =>
      !{
        'eshop',
        'cod',
        'bible',
        'bible_audio',
        'bible_offline',
        'bible_note',
        'potulky',
      }.contains(key) ||
      context.locale.languageCode == 'sk';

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
                            style: HomeV2.serifTitle(
                              context,
                              size: 28,
                              height: 1.1,
                            ),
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
                          if (_videoUrl != null) ...[
                            const SizedBox(height: AppSpacing.lg),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: _playVideo,
                                icon: const Icon(
                                  Icons.play_circle_fill_rounded,
                                ),
                                label: Text(
                                  tr('onboarding_update.video_button'),
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: AppSpacing.lg,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.full,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.xl),

                          // Voľba hlasu navrchu (Dušan 29. 11.) — jediná karta,
                          // kde sa niečo vyberá, nesmie sa stratiť pod novinkami.
                          if (_showVoiceChoice)
                            _VoiceChoiceCard(
                              value: _voice,
                              onChanged: (v) {
                                HapticFeedback.selectionClick();
                                setState(() => _voice = v);
                              },
                            ),

                          // Novinky aktuálnej verzie (v11.4.1)
                          ..._featuresNew
                              .where((f) => _showFeature(f.key))
                              .map(
                                (f) => _FeatureCard(
                                  icon: f.icon,
                                  title: tr(
                                    'onboarding_update.feat_${f.key}_title',
                                  ),
                                  description: tr(
                                    'onboarding_update.feat_${f.key}_desc',
                                  ),
                                ),
                              ),

                          // Sledujte nás — sieť v jazyku appky, ťuknutím sa otvorí
                          if (socialChannelForLang(context.locale.languageCode)
                              case final channel?)
                            _FeatureCard(
                              icon: Icons.favorite_rounded,
                              leading: SvgPicture.asset(
                                channel.asset,
                                width: 22,
                                height: 22,
                                colorFilter: ColorFilter.mode(
                                  channel.color,
                                  BlendMode.srcIn,
                                ),
                              ),
                              title: tr('follow_us.card_title_${channel.key}'),
                              description: tr(
                                'onboarding_update.feat_follow_desc',
                              ),
                              onTap: () => FollowCardRule.follow(
                                channel,
                                place: 'whats_new',
                              ),
                            ),

                          // Oddeľovač — novinky predchádzajúcej verzie
                          _SectionDivider(
                            label: tr('onboarding_update.prev_section'),
                          ),

                          ..._featuresPrev
                              .where((f) => _showFeature(f.key))
                              .map(
                                (f) => _FeatureCard(
                                  icon: f.icon,
                                  title: tr(
                                    'onboarding_update.feat_${f.key}_title',
                                  ),
                                  description: tr(
                                    'onboarding_update.feat_${f.key}_desc',
                                  ),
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
                            LectioAudioMode.save(
                              voice: _voice,
                              source: widget.fromAbout ? 'about' : 'whats_new',
                            );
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

  /// Namiesto [icon] (napr. logo siete pri „Sledujte nás“).
  final Widget? leading;

  /// Ťuknuteľná karta — vpravo šípka.
  final VoidCallback? onTap;
  const _FeatureCard({
    required this.icon,
    required this.title,
    required this.description,
    this.leading,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      decoration: BoxDecoration(
        color: HomeV2.card(context),
        borderRadius: BorderRadius.circular(HomeV2.radius),
        boxShadow: HomeV2.softShadowSm(context),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(HomeV2.radius),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: _content(context),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.10),
            shape: BoxShape.circle,
          ),
          child:
              leading ??
              Icon(icon, size: 22, color: HomeV2.iconAccent(context)),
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
        if (onTap != null) ...[
          const SizedBox(width: AppSpacing.sm),
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Icon(
              Icons.arrow_forward_rounded,
              size: 20,
              color: HomeV2.iconAccent(context),
            ),
          ),
        ],
      ],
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
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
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
