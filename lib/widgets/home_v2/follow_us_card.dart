import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/app_activity_service.dart';
import '../../services/umami_analytics_service.dart';
import '../../shared/app_spacing.dart';
import '../../shared/social_channels.dart';
import 'home_v2_tokens.dart';

/// Kedy sa karta „Sledujte nás“ ukáže (Dušan 20. 12. 2026, 11.4.1).
///
/// Od [minActiveDays]. dňa používania (nováčikovia majú najprv sprievodcu).
/// Krížik ju odloží: vráti sa po [reshowAfterOpens] otvoreniach appky,
/// po [maxCloses]. krížiku sa už neukáže. Ťuknutie na kartu otvorí sieť a
/// karta sa už neukáže (Dušan 20. 12. potvrdil po teste na iPhone).
class FollowCardRule {
  FollowCardRule._();

  static const int minActiveDays = 3;
  static const int reshowAfterOpens = 10;
  static const int maxCloses = 3;

  static bool shouldShow({
    required int activeDays,
    required int opens,
    required bool followed,
    required int closedTimes,
    required int closedAtOpens,
  }) {
    if (followed || activeDays < minActiveDays) return false;
    if (closedTimes == 0) return true;
    if (closedTimes >= maxCloses) return false;
    return opens - closedAtOpens >= reshowAfterOpens;
  }

  /// Používateľ už sieť otvoril → karta na úvode sa neukáže.
  static String followedKey(String network) =>
      'follow_card_${network}_followed';

  /// Otvorí sieť a zapamätá si to (karta na úvode aj „Čo je nové“ 11.4.1).
  /// [place] ide do Umami `follow_us` (home | whats_new).
  static Future<void> follow(
    SocialChannel channel, {
    required String place,
  }) async {
    UmamiAnalyticsService().trackEvent(
      'follow_us',
      eventData: {'network': channel.key, 'place': place},
    );
    await launchUrl(
      Uri.parse(channel.url),
      mode: LaunchMode.externalApplication,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(followedKey(channel.key), true);
  }
}

/// Karta „Sledujte nás“ na úvode: sieť v jazyku appky (SK Facebook,
/// EN Instagram, ES kanál na WhatsAppe, FR nič), celá vo farbách siete,
/// bez tlačidla — ťuknutie kamkoľvek otvorí sieť. Stále miesto je
/// v O aplikácii. Keď sa nemá ukázať, nezaberá miesto (ani medzeru nad sebou).
class FollowUsCard extends StatefulWidget {
  const FollowUsCard({super.key});

  @override
  State<FollowUsCard> createState() => _FollowUsCardState();
}

class _FollowUsCardState extends State<FollowUsCard> {
  static String _kFollowed(String n) => FollowCardRule.followedKey(n);
  static String _kClosedTimes(String n) => 'follow_card_${n}_closed_times';
  static String _kClosedAt(String n) => 'follow_card_${n}_closed_at_opens';

  final _activity = AppActivityService.instance;

  /// Sieť, pre ktorú platí [_visible] (jazyk appky sa môže zmeniť).
  String? _evaluatedFor;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    // Úvod ostáva v pamäti — nové otvorenie appky (návrat po čase) kartu
    // prepočíta, inak by sa po krížiku vrátila až po reštarte.
    _activity.opens.addListener(_onOpensChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final channel = socialChannelForLang(context.locale.languageCode);
    if (channel?.key != _evaluatedFor) _evaluate(channel);
  }

  @override
  void dispose() {
    _activity.opens.removeListener(_onOpensChanged);
    super.dispose();
  }

  void _onOpensChanged() {
    if (mounted) _evaluate(socialChannelForLang(context.locale.languageCode));
  }

  Future<void> _evaluate(SocialChannel? channel) async {
    _evaluatedFor = channel?.key;
    if (channel == null) {
      if (_visible) setState(() => _visible = false);
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final days = await _activity.activeDaysCount();
    final opens = await _activity.opensCount();
    if (!mounted || _evaluatedFor != channel.key) return;
    final show = FollowCardRule.shouldShow(
      activeDays: days,
      opens: opens,
      followed: prefs.getBool(_kFollowed(channel.key)) ?? false,
      closedTimes: prefs.getInt(_kClosedTimes(channel.key)) ?? 0,
      closedAtOpens: prefs.getInt(_kClosedAt(channel.key)) ?? 0,
    );
    if (show != _visible) setState(() => _visible = show);
  }

  Future<void> _close(SocialChannel channel) async {
    setState(() => _visible = false);
    final prefs = await SharedPreferences.getInstance();
    final times = (prefs.getInt(_kClosedTimes(channel.key)) ?? 0) + 1;
    await prefs.setInt(_kClosedTimes(channel.key), times);
    await prefs.setInt(_kClosedAt(channel.key), await _activity.opensCount());
    UmamiAnalyticsService().trackEvent(
      'follow_card_closed',
      eventData: {'network': channel.key, 'times': times},
    );
  }

  Future<void> _follow(SocialChannel channel) async {
    await FollowCardRule.follow(channel, place: 'home');
    if (mounted) setState(() => _visible = false);
  }

  @override
  Widget build(BuildContext context) {
    final channel = socialChannelForLang(context.locale.languageCode);
    if (!_visible || channel == null || channel.key != _evaluatedFor) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 28, AppSpacing.lg, 0),
      child: FollowUsCardView(
        channel: channel,
        onTap: () => _follow(channel),
        onClose: () => _close(channel),
      ),
    );
  }
}

/// Samotný vzhľad karty (bez stavu) — kvôli náhľadom a testom.
@visibleForTesting
class FollowUsCardView extends StatelessWidget {
  final SocialChannel channel;
  final VoidCallback onTap;
  final VoidCallback onClose;

  const FollowUsCardView({
    super.key,
    required this.channel,
    required this.onTap,
    required this.onClose,
  });

  /// Pravý okraj textu — miesto pre krížik hore a šípku dole.
  static const double _sideRail = 44;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(HomeV2.radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: channel.cardGradient.last.withValues(alpha: 0.28),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: channel.cardGradient,
              ),
            ),
            child: InkWell(
              onTap: onTap,
              splashColor: Colors.white.withValues(alpha: 0.14),
              highlightColor: Colors.white.withValues(alpha: 0.06),
              child: Semantics(
                button: true,
                hint: 'follow_us.card_button_${channel.key}'.tr(),
                child: Stack(
                  children: [
                    // Veľké vyblednuté logo v rohu — karta je na prvý pohľad
                    // „Facebook / Instagram / WhatsApp“ aj bez čítania.
                    Positioned(
                      right: -26,
                      bottom: -34,
                      child: ExcludeSemantics(
                        child: SvgPicture.asset(
                          channel.asset,
                          width: 132,
                          height: 132,
                          colorFilter: ColorFilter.mode(
                            Colors.white.withValues(alpha: 0.12),
                            BlendMode.srcIn,
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.xl,
                        AppSpacing.xl,
                        _sideRail,
                        AppSpacing.xl,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: SvgPicture.asset(
                              channel.asset,
                              width: 24,
                              height: 24,
                              colorFilter: ColorFilter.mode(
                                channel.color,
                                BlendMode.srcIn,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'follow_us.card_title_${channel.key}'.tr(),
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    height: 1.3,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'follow_us.card_body'.tr(),
                                  style: TextStyle(
                                    fontSize: 15,
                                    height: 1.45,
                                    color: Colors.white.withValues(alpha: 0.92),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: IconButton(
                        icon: Icon(
                          Icons.close_rounded,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                        tooltip: 'follow_us.close'.tr(),
                        onPressed: onClose,
                      ),
                    ),
                    Positioned(
                      right: AppSpacing.lg,
                      bottom: AppSpacing.lg,
                      child: ExcludeSemantics(
                        child: Icon(
                          Icons.arrow_forward_rounded,
                          size: 22,
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
