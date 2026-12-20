import '../bible/bible_audio_queue.dart';
import '../bible/widgets/bible_now_playing_card.dart';
import '../services/media_player_bus.dart';
import '../services/lectio_audio_mode.dart';
import 'dart:async';
import 'dart:math';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:showcaseview/showcaseview.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../bible/bible_repository.dart';
import '../bible/screens/bible_home_screen.dart';
import '../potulky/potulky_service.dart';
import '../potulky/screens/potulky_demo_screen.dart';
import '../models/podcast_episode.dart';
import '../models/spiritual_exercise.dart';
import '../services/actio_service.dart';
import '../services/home_widget_service.dart';
import '../services/connectivity_service.dart';
import '../services/documents_service.dart';
import '../services/lectio_admin_service.dart';
import '../services/lectio_cache_service.dart';
import '../services/podcast_service.dart';
import '../services/spiritual_exercise_service.dart';
import '../services/app_share_service.dart';
import '../services/support_service.dart';
import '../services/umami_analytics_service.dart';
import '../shared/app_spacing.dart';
import '../shared/date_limits_config.dart';
import '../utils/app_logger.dart';
import '../utils/scripture_reference.dart';
import '../widgets/inbox_popup.dart';
import '../widgets/home_v2/daily_actio_card.dart';
import '../widgets/home_v2/daily_podcast_card.dart';
import '../widgets/home_v2/featured_exercise_card.dart';
import '../models/shop_product.dart';
import '../services/shop_service.dart';
import '../widgets/home_v2/featured_product_card.dart';
import '../widgets/home_v2/featured_project_card.dart';
import '../widgets/home_v2/follow_us_card.dart';
import '../widgets/home_v2/glass_bottom_nav.dart';
import '../widgets/home_v2/hero_pulse_button.dart';
import '../widgets/home_v2/home_hero_section.dart';
import '../widgets/home_v2/home_v2_tokens.dart';
import '../widgets/home_v2/lectio_date_selector.dart';
import '../widgets/home_v2/creators_horizontal_list.dart';
import '../widgets/home_v2/sponsors_horizontal_list.dart';
import '../widgets/home_v2/news_horizontal_list.dart';
import 'about_screen.dart';
import 'adoration_screen.dart';
import 'documents_list_screen.dart';
import 'donation_screen.dart';
import 'feedback_screen.dart';
import 'help_screen.dart';
import 'projects/potulky_bibliou_screen.dart';
import 'projects/kurz_lectio_screen.dart';
import 'shop/product_detail_screen.dart';
import 'shop/shop_screen.dart';
import 'intentions_list_screen.dart';
import 'intro_screen.dart';
import 'lectio_screen.dart';
import 'lectio_survey_screen.dart';
import 'news_detail_screen.dart';
import 'news_list_screen.dart';
import 'newsletter_list_screen.dart';
import 'notes_list_screen.dart';
import 'notifications_screen.dart';
import 'auth_screen.dart';
import 'profile_screen.dart';
import 'confession_gate_screen.dart';
import 'creator_detail_screen.dart';
import 'creators_screen.dart';
import 'novenas_screen.dart';
import 'prayers_screen.dart';
import 'rosary_screen.dart';
import 'settings_screen.dart';
import 'spiritual_exercise_detail_screen.dart';
import '../services/hero_image_service.dart';
import 'stations_of_cross_screen.dart';
import '../shared/app_clock.dart';

/// Prémiový HomeScreen (v2) — nová verzia popri pôvodnom [HomeScreen].
/// Hero → denný podcast → výber dňa → actio → aktuality, plávajúce glass menu.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  // Hero obrázok — náhodný pri spustení; sady podľa liturgického obdobia
  // zo servera, inak vstavané (11.3.1, HeroImageService).
  late final ImageProvider _heroImage = HeroImageService.instance.pick();

  // Kotva date-selectora — VŽDY aktuálny dnešok (getter, nie uložená hodnota).
  // Fix 4.7.2026: `final _selectedDate = DateTime.now()` zamrzol na dni mountu —
  // appka cez noc na pozadí potom zvýrazňovala včerajšok.
  DateTime get _selectedDate => AppClock.now();

  /// Deň, pre ktorý sú načítané denné dáta (podcast, actio…) — na detekciu
  /// prechodu cez polnoc pri návrate z pozadia.
  DateTime _loadedDay = AppClock.now();
  // -1 = žiadna položka nie je trvalo zvýraznená (menu je launcher, nie taby).
  final int _navIndex = -1;

  PodcastEpisode? _podcast;
  bool _loadingPodcast = true;
  // Režim „celého Lectio" audia (Nastavenia): 'long' (default) / 'short' / 'duo'.
  String _lectioAudioMode = 'long';
  bool _oneVoice = false;

  String? _actio;
  bool _loadingActio = true;

  List<Map<String, dynamic>> _news = [];
  bool _loadingNews = true;

  SpiritualExercise? _exercise;

  // Featured carousel (cvičenie + projekty Slovo bez hraníc)
  final PageController _featuredController = PageController();
  int _featuredPage = 0;
  bool _featuredRandomized = false; // náhodný štartovací slide raz za spustenie
  List<ShopProduct> _featuredProducts = const [];

  String? _avatarUrl;
  bool _isSupporter = false;

  /// Ukážka Potuliek (SK) už prejdená → karta „Pozrieť znova“.
  bool _potulkyDemoDone = false;
  String? _supportTier; // tier predplatného → farba prstenca okolo avatara
  bool _canViewDocuments = false;
  bool _isAdmin =
      false; // projektové stránky (Potulky, Kurz) sú len pre adminov

  bool _heartEligible = false;
  bool _profileLoaded = false;

  /// Dotazník je dočasne vypnutý (spustili sme podporu kurzu Lectio).
  /// Logiku ani stránku [LectioSurveyScreen] nemažeme — pre budúci dotazník
  /// stačí prepnúť tento flag na `true`.
  static const bool _surveyFeatureEnabled = false;
  bool _surveyPending = false;

  bool _isOffline = false;
  final Set<String> _cachedDates = {};
  StreamSubscription<bool>? _connSub;
  StreamSubscription<AuthState>? _authSub;
  String? _authUserId;

  bool _dataLoaded = false;
  String? _lastLocale;

  // ── Coach marks (prvé spustenie) ─────────────────────────────────────────
  // DOČASNE true → sprievodca sa ukáže pri každom reštarte (vývoj/testovanie).
  // Pred vydaním prepnúť na false → ukáže sa len raz (flag `_kCoachFlag`).
  static const bool _kCoachAlwaysShow = false;
  static const String _kCoachFlag = 'coach_marks_v1';
  final GlobalKey _scProfile = GlobalKey();
  final GlobalKey _scAudio = GlobalKey();
  final GlobalKey _scLectio = GlobalKey();
  final GlobalKey _scIntro = GlobalKey();
  final GlobalKey _scIntentions = GlobalKey();
  final GlobalKey _scMore = GlobalKey();
  ShowcaseView? _showcase;
  // Vlastný scope pre každú inštanciu: pri výmene root obrazovky (prihlásenie,
  // zmena jazyka, onboarding) sa nová Home zaregistruje skôr, než stará zavolá
  // dispose → unregister() predvoleného scope by zmazal registráciu NOVEJ Home
  // a jej Showcase spadol na „No ShowcaseView is registered“ (červená obrazovka).
  late final String _showcaseScope = 'home_${identityHashCode(this)}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _showcase = ShowcaseView.register(
      scope: _showcaseScope,
      // Offline/bez Spotify → chýbajúce ciele preskočí (nezasekne sa sekvencia).
      skipIfTargetNotPresent: true,
      // Posunie obsah tak, aby bol cieľ viditeľný (tour ide cez scrollovaný obsah).
      enableAutoScroll: true,
    );
    _checkHeroNudges();
    _initConnectivity();
    // Home ostáva pri prechode hosť → prihlásenie (audit F03) — profil,
    // podporovateľ, dokumenty a admin sa musia načítať pre nový účet.
    try {
      _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((data) {
        final uid = data.session?.user.id;
        if (uid == _authUserId) return;
        _authUserId = uid;
        if (mounted && _dataLoaded) _loadAll();
      });
      _authUserId = Supabase.instance.client.auth.currentUser?.id;
    } catch (_) {}
    _loadPotulkyDemoState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybeStartCoachMarks();
      // Home je nasadený ako root → bezpečné otvoriť Lectio z widgetu
      // (ak appka štartovala ťuknutím na Actio widget).
      HomeWidgetService.markHomeReady();
      _maybeShowInbox();
    });
  }

  Future<void> _loadPotulkyDemoState() async {
    final done = await PotulkyService.instance.isCompleted();
    if (mounted && done != _potulkyDemoDone) {
      setState(() => _potulkyDemoDone = done);
    }
  }

  Future<void> _openPotulkyDemo() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const PotulkyDemoScreen(),
        settings: const RouteSettings(name: '/potulky/demo'),
      ),
    );
    _loadPotulkyDemoState();
  }

  /// Inbox popup — po dosadnutí home. Krátke oneskorenie, aby sa nekrížil
  /// s coach marks / widget navigáciou. Ticho nič nespraví, ak nič nevyhovuje.
  Future<void> _maybeShowInbox() async {
    await Future.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    await maybeShowInboxPopup(context);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connSub?.cancel();
    _authSub?.cancel();
    _showcase?.unregister();
    _featuredController.dispose();
    super.dispose();
  }

  /// Návrat z pozadia po polnoci: appka cez noc na pozadí zobrazovala včerajší
  /// deň (kalendár aj audio) — pri resume v iný deň prekreslíme (getter
  /// `_selectedDate` + selector si dnešok počítajú v build) a znovu načítame
  /// denné dáta (podcast, actio, quote…).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state != AppLifecycleState.resumed) return;
    final now = AppClock.now();
    final dayChanged =
        now.year != _loadedDay.year ||
        now.month != _loadedDay.month ||
        now.day != _loadedDay.day;
    if (dayChanged && mounted) {
      _loadedDay = now;
      setState(() {});
      _loadAll();
    }
  }

  /// Featured carousel: odporúčané cvičenie + projekty Slovo bez hraníc
  /// + vstupné body na duchovný obsah (pobožnosti).
  Widget _buildFeaturedCarousel() {
    final mq = MediaQuery.of(context);
    // Na tablete vyššia karta (telefón 180); v landscape ešte vyššia, inak je
    // featured karta na šírku neproporčne nízka.
    final cardH = mq.size.shortestSide < 600
        ? 180.0
        : (mq.orientation == Orientation.landscape ? 300.0 : 240.0);

    final pages = <Widget>[
      if (_exercise != null)
        FeaturedExerciseCard(
          exercise: _exercise!,
          height: cardH,
          onTap: () => _push(
            SpiritualExerciseDetailScreen(slug: _exercise!.slug),
            '/spiritual-exercise',
          ),
        ),
      if (_hasBible)
        FeaturedProjectCard(
          imageAsset: 'assets/images/intro_lectio_bg.webp',
          height: cardH,
          icon: Icons.auto_stories_rounded,
          badge: tr('bible_module.tile_badge'),
          title: tr('bible_module.title'),
          subtitle: tr('bible_module.tile_subtitle'),
          onTap: () => _push(const BibleHomeScreen(), '/bible'),
        ),
      // Potulky s Bibliou — ukážkový deň (Abrahám), zatiaľ len SK.
      if (_hasBible)
        FeaturedProjectCard(
          imageAsset: 'assets/images/potulky_hero.webp',
          height: cardH,
          icon: _potulkyDemoDone
              ? Icons.check_circle_rounded
              : Icons.auto_awesome_rounded,
          badge: tr('potulky.tile_badge'),
          title: tr('potulky.title'),
          subtitle: _potulkyDemoDone
              ? tr('potulky.tile_subtitle_done')
              : tr('potulky.tile_subtitle'),
          onTap: _openPotulkyDemo,
        ),
      FeaturedProjectCard(
        imageAsset: 'assets/images/potulky_hero.webp',
        height: cardH,
        icon: Icons.volunteer_activism_rounded,
        badge: tr('projects.support_button'),
        title: tr('projects.potulky.hero_title'),
        subtitle: tr('projects.potulky.hero_badge'),
        onTap: () => _push(const PotulkyBibliouScreen(), '/potulky-bibliou'),
      ),
      FeaturedProjectCard(
        imageAsset: 'assets/images/course.webp',
        height: cardH,
        icon: Icons.volunteer_activism_rounded,
        badge: tr('projects.support_button'),
        title: tr('projects.kurz.hero_title'),
        subtitle: tr('projects.kurz.hero_badge'),
        onTap: () => _push(const KurzLectioScreen(), '/kurz-lectio'),
      ),
      FeaturedProjectCard(
        imageAsset: 'assets/images/station_cross_backround.webp',
        height: cardH,
        icon: Icons.church_rounded,
        badge: tr('devotions'),
        title: tr('stations_of_cross_title'),
        subtitle: tr('stations_of_cross_subtitle'),
        onTap: () => _push(const StationsOfCrossScreen(), '/stations'),
      ),
      FeaturedProjectCard(
        imageAsset: 'assets/images/praying.webp',
        height: cardH,
        icon: Icons.church_rounded,
        badge: tr('devotions'),
        title: tr('prayers.title'),
        subtitle: tr('prayers.subtitle'),
        onTap: () => _push(const PrayersScreen(), '/prayers'),
      ),
      FeaturedProjectCard(
        imageAsset: 'assets/images/pray_slide.webp',
        height: cardH,
        icon: Icons.church_rounded,
        badge: tr('devotions'),
        title: tr('novena.title'),
        subtitle: tr('novena.subtitle'),
        onTap: () => _push(const NovenasScreen(), '/novenas'),
      ),
      FeaturedProjectCard(
        imageAsset: 'assets/images/confession.webp',
        height: cardH,
        icon: Icons.church_rounded,
        badge: tr('devotions'),
        title: tr('confession.title'),
        subtitle: tr('confession.subtitle'),
        onTap: _openConfession,
      ),
      FeaturedProjectCard(
        imageAsset: 'assets/images/rosary_backround.webp',
        height: cardH,
        icon: Icons.church_rounded,
        badge: tr('devotions'),
        title: tr('rosary_title'),
        subtitle: tr('rosary_description'),
        onTap: () => _push(const RosaryScreen(), '/rosary'),
      ),
      FeaturedProjectCard(
        imageAsset: 'assets/images/adoration-background.webp',
        height: cardH,
        icon: Icons.church_rounded,
        badge: tr('devotions'),
        title: tr('adoration_title'),
        subtitle: tr('adoration_main_subtitle'),
        onTap: () => _push(const AdorationScreen(), '/adoration'),
      ),
      // Produkty z e-shopu — ktoré a v akom poradí určuje admin (hviezda +
      // šípky v admin e-shope). Mimo SK mutácie je zoznam prázdny.
      for (final product in _featuredProducts)
        FeaturedProductCard(
          product: product,
          locale: context.locale.languageCode,
          height: cardH,
          onTap: () =>
              _push(ProductDetailScreen(product: product), '/shop-product'),
        ),
    ];

    return Column(
      children: [
        SizedBox(
          height: cardH,
          child: PageView.builder(
            controller: _featuredController,
            itemCount: pages.length,
            onPageChanged: (i) => setState(() => _featuredPage = i),
            itemBuilder: (_, i) => pages[i],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(pages.length, (i) {
            final active = i == _featuredPage.clamp(0, pages.length - 1);
            return AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: active ? 20 : 7,
              height: 7,
              decoration: BoxDecoration(
                color: active
                    ? HomeV2.primary
                    : HomeV2.primary.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(4),
              ),
            );
          }),
        ),
      ],
    );
  }

  Future<void> _maybeStartCoachMarks() async {
    if (!_kCoachAlwaysShow) {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_kCoachFlag) ?? false) return;
      await prefs.setBool(_kCoachFlag, true);
    }
    if (!mounted) return;
    // Krátke oneskorenie — nech je hero vykreslený a layout ustálený.
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;
    _showcase?.startShowCase([
      _scProfile,
      _scAudio,
      _scLectio,
      _scIntro,
      _scIntentions,
      _scMore,
    ]);
  }

  void _initConnectivity() {
    // Predpokladaj online → žiadny offline „flash" pri štarte, kým prebehne
    // prvá (asynchrónna) kontrola reálneho internetu.
    _connSub = ConnectivityService.instance.onConnectivityChanged.listen((
      isOnline,
    ) {
      if (!mounted) return;
      final wasOffline = _isOffline;
      setState(() => _isOffline = !isOnline);
      if (wasOffline && isOnline) {
        _loadAll(); // refresh po obnovení pripojenia
      } else if (!isOnline) {
        _checkCachedDates();
      }
    });
    // Potvrď stav asynchrónne (nie prechodný sync isOnline).
    ConnectivityService.instance.checkConnectivity().then((online) {
      if (!mounted || online) return;
      setState(() => _isOffline = true);
      _checkCachedDates();
    });
  }

  /// Označí dni, ktoré sú stiahnuté (dostupné offline) — pre kalendár.
  Future<void> _checkCachedDates() async {
    final today = AppClock.now();
    final lang = _localeCode;
    final dates = <String>{};
    for (int i = -3; i <= 6; i++) {
      final date = today.add(Duration(days: i));
      final dateStr = date.toIso8601String().substring(0, 10);
      final cached = await LectioCacheService.instance.getCachedLectio(
        dateStr,
        lang,
        ignoreExpiry: true,
      );
      if (cached != null) dates.add(dateStr);
    }
    if (!mounted) return;
    setState(() {
      _cachedDates
        ..clear()
        ..addAll(dates);
    });
  }

  /// Pripraví stredový „spotlight" badge. Priorita: dotazník (od 6. spustenia,
  /// kým nie je vyplnený — ako v1) > donation srdce (každé 10. otvorenie,
  /// nie podporovateľom). Konkrétny badge sa skladá v [_buildHeroBadge].
  Future<void> _checkHeroNudges() async {
    final prefs = await SharedPreferences.getInstance();

    // Donation srdce — každé 10. otvorenie.
    final heartCount = (prefs.getInt('support_heart_open_count') ?? 0) + 1;
    await prefs.setInt('support_heart_open_count', heartCount);
    _heartEligible = heartCount % 10 == 0;

    // Dotazník — po 6. spustení, kým nie je vyplnený. Výpočet je ponechaný,
    // no brána `_surveyFeatureEnabled` ho drží vypnutý (beží podpora kurzu).
    final completed = prefs.getBool('survey_completed') ?? false;
    final surveyCount = (prefs.getInt('survey_launch_count') ?? 0) + 1;
    await prefs.setInt('survey_launch_count', surveyCount);
    _surveyPending = !completed && surveyCount >= 6 && _surveyFeatureEnabled;

    if (mounted) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = context.locale.languageCode;
    if (!_dataLoaded) {
      _dataLoaded = true;
      _lastLocale = locale;
      _loadAll();
    } else if (_lastLocale != locale) {
      _lastLocale = locale;
      _loadAll();
    }
  }

  Future<void> _loadAll() async {
    _loadedDay = AppClock.now();
    // Náhodný štartovací slide sa losuje až keď sú doma OBA sieťové vstupy
    // carouselu (cvičenie + produkty) — inak by produkty nikdy nemohli byť
    // štartovacím slidom, lebo los prebehol skôr, než prišli zo siete.
    final featuredInputs = Future.wait([
      _loadExercise(),
      _loadFeaturedProducts(),
    ]).then((_) => _randomizeFeaturedStart());

    await Future.wait([
      _loadPodcast(),
      _loadActio(),
      _loadNews(),
      _loadProfile(),
      featuredInputs,
      _loadDocumentsAccess(),
      _loadAdmin(),
    ]);
  }

  /// Featured produkty do carouselu — len SK mutácia (e-shop je zatiaľ len
  /// slovenský; rovnaká podmienka ako e-shopové karty v update screene).
  /// Max 3, aby duchovný obsah ostal ťažiskom home obrazovky.
  Future<void> _loadFeaturedProducts() async {
    if (!mounted || context.locale.languageCode != 'sk') return;
    final products = await ShopService.instance.fetchFeaturedProducts();
    if (!mounted) return;
    setState(() => _featuredProducts = products.take(3).toList());
  }

  Future<void> _loadDocumentsAccess() async {
    final allowed = await DocumentsService.instance.hasAccess();
    if (!mounted) return;
    setState(() => _canViewDocuments = allowed);
  }

  Future<void> _loadAdmin() async {
    final admin = await LectioAdminService.instance.isAdmin();
    if (!mounted) return;
    setState(() => _isAdmin = admin);
  }

  Future<void> _loadExercise() async {
    // Produkcia: len publikované, aktívne a budúce cvičenia.
    final ex = await SpiritualExerciseService.instance.fetchFeatured(
      _localeCode,
    );
    if (!mounted) return;
    setState(() => _exercise = ex);
  }

  /// Každé N-té otvorenie home štartuje carousel na produkte z e-shopu —
  /// čistá náhoda by mu pri ~10 kartách dala len ~1 z 10 spustení.
  static const int _productSlideEvery = 4;

  /// Počítadlo otvorení pre rytmus produktového slidu. Počíta sa KAŽDÉ
  /// otvorenie (aj keď produkty nie sú — offline, EN mutácia), aby rytmus
  /// nezávisel od toho, či sa fetch práve podaril.
  Future<bool> _isProductStartTurn() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final n = (prefs.getInt('featured_start_counter') ?? 0) + 1;
      await prefs.setInt('featured_start_counter', n);
      return n % _productSlideEvery == 0;
    } catch (_) {
      return false;
    }
  }

  /// Pri každom spustení zobrazí náhodný slide vo featured carouseli
  /// (raz za mount; poradie strán: cvičenie? + projekty + pobožnosti
  /// + produkty na konci). Každé [_productSlideEvery]. otvorenie štartuje
  /// na produkte, ostatné losujú z pevných kariet.
  Future<void> _randomizeFeaturedStart() async {
    if (_featuredRandomized) return;
    _featuredRandomized = true;
    // 2 projekty + 6 pobožností (krížová cesta, modlitby, novény,
    // spytovanie, ruženec, adorácie). Konštanta 8 musí sedieť s pevnými
    // kartami v _buildFeaturedCarousel.
    final fixedCount = (_exercise != null ? 1 : 0) + 8;
    final productTurn = await _isProductStartTurn();
    if (!mounted) return;

    final int target;
    if (productTurn && _featuredProducts.isNotEmpty) {
      target = fixedCount + Random().nextInt(_featuredProducts.length);
    } else {
      if (fixedCount <= 1) return;
      target = Random().nextInt(fixedCount);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_featuredController.hasClients) {
        _featuredController.jumpToPage(target);
      }
      setState(() => _featuredPage = target);
    });
  }

  Future<void> _loadProfile() async {
    final summary = await SupportService.instance.fetchProfileSummary();
    if (!mounted) return;
    setState(() {
      _avatarUrl = summary.avatarUrl;
      _isSupporter = summary.isSupporter;
      _supportTier = summary.supportTier;
      _profileLoaded = true;
    });
  }

  Future<void> _loadPodcast() async {
    if (mounted) setState(() => _loadingPodcast = true);
    final prefs = await SharedPreferences.getInstance();
    final mode = LectioAudioMode.normalize(
      prefs.getString(LectioAudioMode.prefKey),
    );
    final oneVoice =
        LectioAudioMode.normalizeVoice(
          prefs.getString(LectioAudioMode.voicePrefKey),
        ) ==
        LectioAudioMode.one;
    final ep = await PodcastService.instance.fetchTodaysEpisode(_localeCode);
    if (!mounted) return;
    setState(() {
      _podcast = ep;
      _lectioAudioMode = mode;
      _oneVoice = oneVoice;
      _loadingPodcast = false;
    });
  }

  Future<void> _loadActio() async {
    if (mounted) setState(() => _loadingActio = true);
    final quote = await ActioService.instance.fetchTodaysActio(_localeCode);
    if (!mounted) return;
    setState(() {
      _actio = quote?.text;
      _loadingActio = false;
    });
    // Biblia: „Úryvok dnešného lectio“ a odkaz z kapitoly späť na lectio.
    if (_localeCode == 'sk') {
      BibleRepository.instance.todayLectioRef = quote?.suradnice;
    }
    // Aktualizuj domovský widget „Actio" — text + súradnice dňa.
    HomeWidgetService.pushActio(
      text: quote?.text,
      reference: ScriptureReference.format(quote?.suradnice, _localeCode),
      date: AppClock.now(),
      lang: _localeCode,
    );
  }

  Future<void> _loadNews() async {
    if (mounted) setState(() => _loadingNews = true);
    try {
      final now = DateTime.now().toIso8601String();
      final res = await Supabase.instance.client
          .from('news')
          .select()
          .eq('lang', _localeCode)
          .lte('published_at', now)
          .order('sort_order', ascending: true, nullsFirst: false)
          .order('published_at', ascending: false)
          .limit(8);
      if (!mounted) return;
      setState(() {
        _news = List<Map<String, dynamic>>.from(res);
        _loadingNews = false;
      });
    } catch (e) {
      appLogger.e('❌ HomeV2 news: $e');
      if (mounted) setState(() => _loadingNews = false);
    }
  }

  String get _localeCode => context.locale.languageCode;

  // ── Navigácia ─────────────────────────────────────────────────────────────

  void _push(Widget screen, String routeName) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => screen,
        settings: RouteSettings(name: routeName),
      ),
    );
  }

  /// Vstup do Spytovania svedomia. Jediná analytika celej funkcie: anonymné
  /// počítadlo ťuknutí TU na home (koľko ľudí sekciu otvára) — nič z obrazoviek
  /// za PIN bránou sa nemeria (spovedné tajomstvo, viď confession_privacy_sheet).
  void _openConfession() {
    UmamiAnalyticsService().trackEvent(
      'confession_entry',
      eventData: {'language': context.locale.languageCode},
    );
    _push(const ConfessionGateScreen(), '/confession');
  }

  void _openLectio(DateTime date) {
    // Kotva na home (`_selectedDate`) ostáva DNEŠOK — otvorenie iného dňa
    // neposunie lištu ani nezmení zvýraznený deň po návrate. Do Lectia ide
    // vybraný `date`.
    _push(LectioScreen(selectedDate: date), '/lectio');
  }

  Future<void> _openDatePicker() async {
    // Admin: bez obmedzenia (široký rozsah); bežný používateľ: limity.
    final firstDate = _isAdmin
        ? DateTime(2000)
        : DateLimitsConfig.getMinDate(isSupporter: _isSupporter);
    final lastDate = _isAdmin
        ? DateTime(2100)
        : DateLimitsConfig.getMaxDate(isSupporter: _isSupporter);
    // initialDate MUSÍ byť v [firstDate, lastDate], inak sa picker v release
    // builde na Androide správa chybne (nedá sa posúvať).
    var initialDate = _selectedDate;
    if (initialDate.isBefore(firstDate)) initialDate = firstDate;
    if (initialDate.isAfter(lastDate)) initialDate = lastDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      locale: context.locale,
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      builder: (context, child) => HomeV2.datePickerTheme(context, child!),
    );
    if (picked != null) _openLectio(picked);
  }

  Future<void> _openSpotify() async {
    final url = PodcastService.spotifyShowUrl(_localeCode);
    if (url == null) return;
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _openSurvey() {
    UmamiAnalyticsService().trackEvent(
      'survey_icon_clicked',
      eventData: {'source': 'home_v2'},
    );
    _push(const LectioSurveyScreen(), '/survey');
  }

  /// Stredový „spotlight" badge: dotazník má prioritu pred donation srdcom.
  Widget? _buildHeroBadge() {
    if (_surveyPending) {
      return HeroPulseButton(
        icon: Icons.assignment_rounded,
        gradient: const [Color(0xFF800020), Color(0xFFB23A52)],
        glowColor: const Color(0xFF800020),
        tooltip: tr('survey_nudge'),
        onTap: _openSurvey,
      );
    }
    if (_heartEligible && _profileLoaded && !_isSupporter) {
      return HeroPulseButton(
        icon: Icons.favorite_rounded,
        gradient: const [HomeV2.gold, HomeV2.goldLight],
        glowColor: HomeV2.gold,
        tooltip: tr('support'),
        onTap: () => _push(const DonationScreen(), '/donation'),
      );
    }
    return null;
  }

  /// Biblia je len v SK mutácii (licencie prekladov).
  bool get _hasBible => context.locale.languageCode == 'sk';

  void _openNotes() {
    if (Supabase.instance.client.auth.currentSession != null) {
      _push(const NotesListScreen(), '/notes');
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr('login_required'))));
    }
  }

  void _onNavTap(int index) {
    // Launcher (Domov odstránený — menu je viditeľné len na home):
    // 0 Lectio · 1 Poznámky · 2 Modlitby · 3 Na úvod · 4 Viac
    switch (index) {
      case 0:
        _openLectio(AppClock.now());
        break;
      case 1:
        // SK (11.3): Biblia; ostatné jazyky: Poznámky.
        if (_hasBible) {
          _push(const BibleHomeScreen(), '/bible');
        } else {
          _openNotes();
        }
        break;
      case 2:
        _push(const IntentionsListScreen(), '/intentions');
        break;
      case 3:
        _push(const IntroScreen(), '/intro');
        break;
      case 4:
        _showMoreMenu();
        break;
    }
  }

  void _showActioDialog() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final actio = (_actio != null && _actio!.trim().isNotEmpty)
            ? _actio!
            : tr('quote_not_available');
        return Dialog(
          backgroundColor: HomeV2.card(dialogContext),
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(HomeV2.radius),
          ),
          insetPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.xxl,
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Overline „ACTIO" v brand štýle (namiesto generického titulku)
                Row(
                  children: [
                    Icon(
                      Icons.wb_sunny_rounded,
                      size: 18,
                      color: HomeV2.iconAccent(dialogContext),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      tr('actio').toUpperCase(),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: HomeV2.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Flexible(
                  child: SingleChildScrollView(
                    child: Text(
                      actio,
                      style: HomeV2.serifQuote(
                        dialogContext,
                        size: 20,
                        color: HomeV2.textDark(dialogContext),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      style: TextButton.styleFrom(
                        foregroundColor: HomeV2.textMuted(dialogContext),
                      ),
                      child: Text(tr('close')),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.pop(dialogContext);
                        _openLectio(AppClock.now());
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: HomeV2.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(HomeV2.radiusSm),
                        ),
                      ),
                      child: Text(tr('start_lectio_today')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showMoreMenu() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: HomeV2.card(context),
      shape: RoundedRectangleBorder(borderRadius: AppRadius.bottomSheet),
      builder: (sheetContext) {
        Widget tile(IconData icon, String labelKey, VoidCallback onTap) {
          return ListTile(
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: HomeV2.iconAccent(context).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(icon, color: HomeV2.iconAccent(context), size: 20),
            ),
            title: Text(tr(labelKey)),
            trailing: Icon(
              Icons.chevron_right_rounded,
              color: HomeV2.textMuted(context),
            ),
            onTap: () {
              Navigator.pop(sheetContext);
              onTap();
            },
          );
        }

        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetContext).size.height * 0.82,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  decoration: BoxDecoration(
                    color: HomeV2.textMuted(context).withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        tile(
                          Icons.favorite_rounded,
                          'support_lectio',
                          () => _push(const DonationScreen(), '/donation'),
                        ),
                        // Odporúčanie od známeho = najlacnejší nový používateľ
                        tile(
                          Icons.ios_share_rounded,
                          'share_app.title',
                          () => AppShareService.instance.shareApp(context),
                        ),
                        // E-shop je len pre SK → dlaždica len v SK mutácii.
                        if (context.locale.languageCode == 'sk')
                          tile(
                            Icons.shopping_bag_rounded,
                            'shop.title',
                            () => _push(const ShopScreen(), '/shop'),
                          ),
                        // Projektové stránky (Slovo bez hraníc) — pre všetkých.
                        tile(
                          Icons.explore_rounded,
                          'projects.potulky.hero_title',
                          () => _push(
                            const PotulkyBibliouScreen(),
                            '/potulky-bibliou',
                          ),
                        ),
                        tile(
                          Icons.school_rounded,
                          'projects.kurz.hero_title',
                          () => _push(const KurzLectioScreen(), '/kurz-lectio'),
                        ),
                        // SK: Poznámky sa presunuli zo spodného menu sem.
                        if (_hasBible)
                          tile(
                            Icons.edit_note_rounded,
                            'notes_title',
                            _openNotes,
                          ),
                        tile(
                          Icons.church_rounded,
                          'devotions',
                          _showDevotionsMenu,
                        ),
                        tile(
                          Icons.campaign_rounded,
                          'news',
                          () => _push(const NewsListScreen(), '/news-list'),
                        ),
                        tile(
                          Icons.mail_rounded,
                          'newsletter_title',
                          () => _push(
                            const NewsletterListScreen(),
                            '/newsletter',
                          ),
                        ),
                        if (_canViewDocuments)
                          tile(
                            Icons.folder_special_rounded,
                            'documents.title',
                            () => _push(
                              const DocumentsListScreen(),
                              '/documents',
                            ),
                          ),
                        tile(
                          Icons.notifications_rounded,
                          'notifications.title',
                          () => _push(
                            const NotificationsScreen(),
                            '/notifications',
                          ),
                        ),
                        tile(
                          Icons.settings_rounded,
                          'settings',
                          () => _push(const SettingsScreen(), '/settings'),
                        ),
                        tile(
                          Icons.help_outline_rounded,
                          'help.title',
                          () => _push(const HelpScreen(), '/help'),
                        ),
                        tile(
                          Icons.feedback_rounded,
                          'feedback.title',
                          () => _push(const FeedbackScreen(), '/feedback'),
                        ),
                        tile(
                          Icons.info_rounded,
                          'about_title',
                          () => _push(const AboutScreen(), '/about'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Submenu „Pobožnosti" — Ruženec, Adorácia, Krížové cesty.
  void _showDevotionsMenu() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: HomeV2.card(context),
      shape: RoundedRectangleBorder(borderRadius: AppRadius.bottomSheet),
      builder: (sheetContext) {
        Widget tile(IconData icon, String labelKey, VoidCallback onTap) {
          return ListTile(
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: HomeV2.iconAccent(context).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(icon, color: HomeV2.iconAccent(context), size: 20),
            ),
            title: Text(tr(labelKey)),
            trailing: Icon(
              Icons.chevron_right_rounded,
              color: HomeV2.textMuted(context),
            ),
            onTap: () {
              Navigator.pop(sheetContext);
              onTap();
            },
          );
        }

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                decoration: BoxDecoration(
                  color: HomeV2.textMuted(context).withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xs,
                  0,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.arrow_back_rounded,
                        color: HomeV2.textDark(context),
                      ),
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).backButtonTooltip,
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _showMoreMenu();
                      },
                    ),
                    Text(
                      tr('devotions'),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: HomeV2.textDark(context),
                      ),
                    ),
                  ],
                ),
              ),
              tile(
                Icons.menu_book_rounded,
                'prayers.title',
                () => _push(const PrayersScreen(), '/prayers'),
              ),
              tile(
                Icons.local_fire_department_rounded,
                'novena.title',
                () => _push(const NovenasScreen(), '/novenas'),
              ),
              tile(
                Icons.favorite_border_rounded,
                'confession.title',
                _openConfession,
              ),
              tile(
                Icons.auto_stories_rounded,
                'rosary_title',
                () => _push(const RosaryScreen(), '/rosary'),
              ),
              tile(
                Icons.brightness_7_rounded,
                'adoration_title',
                () => _push(const AdorationScreen(), '/adoration'),
              ),
              tile(
                Icons.add_rounded,
                'stations_of_cross_title',
                () => _push(const StationsOfCrossScreen(), '/stations'),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
          ),
        );
      },
    );
  }

  /// Branded showcase obal (coach mark) okolo cieľového widgetu.
  /// [radius] = zaoblenie zvýraznenia (pre väčšie karty napr. HomeV2.radius).
  Widget _coachMark(
    GlobalKey key,
    String titleKey,
    String descKey,
    Widget child, {
    bool circle = false,
    double radius = 14,
    EdgeInsets targetPadding = const EdgeInsets.all(6),
  }) {
    return Showcase(
      key: key,
      scope: _showcaseScope,
      title: tr(titleKey),
      description: tr(descKey),
      titleTextAlign: TextAlign.center,
      descriptionTextAlign: TextAlign.center,
      tooltipBackgroundColor: HomeV2.card(context),
      textColor: HomeV2.textDark(context),
      titleTextStyle: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w800,
        color: HomeV2.primary,
      ),
      descTextStyle: TextStyle(
        fontSize: 14,
        height: 1.4,
        color: HomeV2.textMuted(context),
      ),
      tooltipBorderRadius: BorderRadius.circular(HomeV2.radiusSm),
      tooltipPadding: const EdgeInsets.all(AppSpacing.md),
      overlayColor: Colors.black,
      overlayOpacity: 0.78,
      targetShapeBorder: circle
          ? const CircleBorder()
          : RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
      targetBorderRadius: circle ? null : BorderRadius.circular(radius),
      targetPadding: targetPadding,
      child: child,
    );
  }

  // ── Build ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    // Priestor pod poslednou kartou (aktuality) tak, aby ju neprekryla plávajúca
    // navigácia. Blok pod hero je posunutý o −84 (Transform), čo už dole pridáva
    // medzeru — preto stačí menšia rezerva.
    final bottomClearance =
        56 + MediaQuery.of(context).viewPadding.bottom + AppSpacing.lg;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Ikony stavového riadka podľa témy, nie natvrdo: `Brightness.dark`
      // znamená ČIERNE ikony, takže v tmavom režime boli čierne na tmavom
      // pozadí a hodiny ani wifi nebolo vidieť.
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: HomeV2.isDark(context)
            ? Brightness.light
            : Brightness.dark,
        statusBarBrightness: HomeV2.isDark(context)
            ? Brightness.dark
            : Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: HomeV2.background(context),
        body: Stack(
          children: [
            RefreshIndicator(
              color: HomeV2.primary,
              onRefresh: _loadAll,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.only(bottom: bottomClearance),
                children: [
                  // Hero + blok pod ním v JEDNOM prvku zoznamu: blok je posunutý
                  // o −84 px cez hero. Ako samostatné položky ListView by ťuknutia
                  // do jeho horných 84 px dostal hero (iPhone 29. 11.: ✕ na karte
                  // Biblie nereagovalo, play až na 3.–4. ťuknutie). Column skúša
                  // deti od posledného → posunutý blok má prednosť.
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      HomeHeroSection(
                        image: _heroImage,
                        avatarUrl: _avatarUrl,
                        supportTier: _supportTier,
                        floatingBadge: _isOffline ? null : _buildHeroBadge(),
                        onProfileTap: () {
                          // Bez session nemá profil zmysel — rovno na prihlásenie
                          // (kryje aj zaseknutý stav po zlyhanom odhlásení).
                          if (Supabase.instance.client.auth.currentSession ==
                              null) {
                            _push(const AuthScreen(), '/auth');
                          } else {
                            _push(const ProfileScreen(), '/profile');
                          }
                        },
                        onNotificationsTap: () => _push(
                          const NotificationsScreen(),
                          '/notifications',
                        ),
                        wrapProfile: (child) => _coachMark(
                          _scProfile,
                          'coach.profile_title',
                          'coach.profile_desc',
                          child,
                          circle: true,
                        ),
                      ),
                      // Blok pod hero. Online: podcast prekrýva spodok hera (overlap
                      // −84). Offline: žiadny overlap (0) — hore banner, sieťové
                      // sekcie (podcast/cvičenia/aktuality) sú skryté.
                      Transform.translate(
                        offset: Offset(0, _isOffline ? 0 : -84),
                        child: Column(
                          children: [
                            if (_isOffline) ...[
                              _buildOfflineBanner(),
                              const SizedBox(height: AppSpacing.lg),
                            ] else ...[
                              _buildPodcastSection(),
                              const SizedBox(height: AppSpacing.xxl),
                            ],
                            // Mierne odsadenie zľava/sprava — aby coach-mark
                            // zvýraznenie selectora nešlo od kraja po kraj.
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                              ),
                              child: _coachMark(
                                _scLectio,
                                'coach.lectio_title',
                                'coach.lectio_desc',
                                LectioDateSelector(
                                  selectedDate: _selectedDate,
                                  onDateSelected: _openLectio,
                                  onCalendarTap: _openDatePicker,
                                  isOffline: _isOffline,
                                  cachedDates: _cachedDates,
                                ),
                                radius: HomeV2.radius,
                                targetPadding: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                  vertical: 8,
                                ),
                              ),
                            ),
                            const SizedBox(height: 28),
                            DailyActioCard(
                              actioText: _actio,
                              isLoading: _loadingActio,
                              onTap: _showActioDialog,
                            ),
                            // Sledujte nás — sieť v jazyku appky; medzeru nad
                            // sebou si karta pridá sama, len keď sa ukáže.
                            if (!_isOffline) const FollowUsCard(),
                            if (!_isOffline) ...[
                              const SizedBox(height: 28),
                              _buildFeaturedCarousel(),
                            ],
                            if (!_isOffline) ...[
                              const SizedBox(height: 28),
                              NewsHorizontalList(
                                articles: _news,
                                isLoading: _loadingNews,
                                onArticleTap: (article) => _push(
                                  NewsDetailScreen(newsData: article),
                                  '/news/${article['id']}',
                                ),
                                onSeeAll: () =>
                                    _push(const NewsListScreen(), '/news-list'),
                              ),
                            ],
                            if (!_isOffline) ...[
                              const SizedBox(height: 28),
                              CreatorsHorizontalList(
                                onSeeAll: () =>
                                    _push(const CreatorsScreen(), '/creators'),
                                onOpen: (c) => _push(
                                  CreatorDetailScreen(summary: c),
                                  '/creator-detail',
                                ),
                              ),
                              const SizedBox(height: 28),
                              // „Podporili nás" — logá sponzorov; bez zverejnených
                              // sponzorov sa sekcia nezobrazí (fail-soft).
                              const SponsorsHorizontalList(),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Plávajúce glass menu
            Align(
              alignment: Alignment.bottomCenter,
              child: GlassBottomNav(
                currentIndex: _navIndex,
                onTap: _onNavTap,
                navItems: _hasBible
                    ? GlassBottomNav.itemsWithBible
                    : GlassBottomNav.items,
                wrapItem: (i, child) {
                  if (i == 2) {
                    return _coachMark(
                      _scIntentions,
                      'coach.intentions_title',
                      'coach.intentions_desc',
                      child,
                    );
                  }
                  if (i == 3) {
                    return _coachMark(
                      _scIntro,
                      'coach.intro_title',
                      'coach.intro_desc',
                      child,
                    );
                  }
                  if (i == 4) {
                    return _coachMark(
                      _scMore,
                      'coach.more_title',
                      'coach.more_desc',
                      child,
                    );
                  }
                  return child;
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPodcastSection() {
    // Počúva sa Biblia (čítačka už je zavretá) → namiesto karty lectia karta
    // Biblie; kapitoly idú za sebou, lectio sa vráti po ✕ (Dušan 29. 11.).
    return ListenableBuilder(
      listenable: Listenable.merge([
        MediaPlayerBus.instance,
        BibleAudioQueue.instance,
      ]),
      builder: (context, _) {
        if (isBibleAudioActive(MediaPlayerBus.instance)) {
          return const Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: BibleNowPlayingCard(),
          );
        }
        return _buildLectioAudioCard();
      },
    );
  }

  Widget _buildLectioAudioCard() {
    if (_loadingPodcast) {
      return const _PodcastLoadingCard();
    }
    if (_podcast == null) {
      return const SizedBox.shrink();
    }
    final hasSpotify = PodcastService.spotifyShowUrl(_localeCode) != null;
    // Margin riešime zvonka (Padding) a karte ho vynulujeme → coach-mark
    // zvýraznenie sadne presne na bielu kartu, bez pozadia po stranách.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: _coachMark(
        _scAudio,
        'coach.audio_title',
        'coach.audio_desc',
        DailyPodcastCard(
          episode: _podcast!,
          onSpotify: hasSpotify ? _openSpotify : null,
          margin: EdgeInsets.zero,
          audioMode: _lectioAudioMode,
          oneVoice: _oneVoice,
        ),
        radius: HomeV2.radius,
        targetPadding: EdgeInsets.zero,
      ),
    );
  }

  Widget _buildOfflineBanner() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4E5),
        borderRadius: BorderRadius.circular(HomeV2.radiusSm),
        border: Border.all(color: const Color(0xFFF1D2A0)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            color: Color(0xFFB26A00),
            size: 22,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('offline.no_connection'),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF8A5200),
                  ),
                ),
                Text(
                  tr('offline.cached_data'),
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFB26A00),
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

class _PodcastLoadingCard extends StatelessWidget {
  const _PodcastLoadingCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      height: 220,
      decoration: BoxDecoration(
        color: HomeV2.card(context),
        borderRadius: BorderRadius.circular(HomeV2.radius),
        boxShadow: HomeV2.softShadow(context),
      ),
      child: Center(
        child: CircularProgressIndicator(color: HomeV2.primary, strokeWidth: 2),
      ),
    );
  }
}
