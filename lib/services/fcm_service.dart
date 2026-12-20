// lib/services/fcm_service.dart
import 'dart:convert';
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/notification_models.dart';
import '../utils/app_logger.dart';
import 'local_notifications_service.dart';
import 'notification_api.dart';
import 'umami_analytics_service.dart';

/// Logger pre background handler (musí byť top-level kvôli izolovanému kontextu)
final _backgroundLogger = appLogger;

/// TOP-LEVEL background handler – musí byť mimo triedy.
/// Na Androide pri notification+data payloadoch systém sám zobrazí notifikáciu,
/// preto zobrazujeme lokálnu len na iOS/macOS (kde je to potrebné).
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  _backgroundLogger.i('Background message received: ${message.data}');

  // Na Androide systém zobrazí notifikáciu automaticky (notification payload).
  // Ak by sme ju zobrazili aj my, používateľ by videl duplikát.
  if (!Platform.isAndroid) {
    await _showLocalNotification(message);
  }
}

/// Helper funkcia pre zobrazenie lokálnej notifikácie
/// V background isolate nemáme prístup k LocalNotificationsService singleton,
/// preto vytvárame a inicializujeme lokálnu inštanciu pluginu.
Future<void> _showLocalNotification(RemoteMessage message) async {
  try {
    final notification = message.notification;
    if (notification == null) return;

    // Inicializuj lokálnu inštanciu — v background isolate nie je dostupný singleton
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_stat_lectio'),
        iOS: DarwinInitializationSettings(),
      ),
    );

    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
          'lectio_divina_notifications',
          'Lectio Divina Notifications',
          channelDescription: 'Notifications for Lectio Divina app',
          importance: Importance.high,
          priority: Priority.high,
          ticker: 'ticker',
          icon: '@drawable/ic_stat_lectio',
        );

    const DarwinNotificationDetails iOSPlatformChannelSpecifics =
        DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        );

    const DarwinNotificationDetails macOSPlatformChannelSpecifics =
        DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        );

    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
      iOS: iOSPlatformChannelSpecifics,
      macOS: macOSPlatformChannelSpecifics,
    );

    await plugin.show(
      id: message.hashCode,
      title: notification.title,
      body: notification.body,
      notificationDetails: platformChannelSpecifics,
      payload: jsonEncode(message.data),
    );
  } catch (e) {
    _backgroundLogger.e('Error showing local notification: $e');
  }
}

/// Nastavenia notifikácií viazané na zariadenie (FCM token) — fungujú aj bez
/// účtu. Server ich číta pri dennom pushi (`daily_lectio_enabled`) a pri
/// ručných broadcastoch (`announcements_enabled`).
class DeviceNotificationSettings {
  final TimeOfDay? preferredLectioTime;
  final bool dailyLectioEnabled;
  final bool announcementsEnabled;

  const DeviceNotificationSettings({
    this.preferredLectioTime,
    this.dailyLectioEnabled = true,
    this.announcementsEnabled = true,
  });
}

class FcmService {
  FcmService._();
  static FcmService? _instance;
  static FcmService get instance => _instance ??= FcmService._();

  static void setInstanceForTesting(FcmService instance) {
    _instance = instance;
  }

  /// Logger pre inštanciu služby
  final _logger = appLogger;

  // Rate limiting pre APNS token retry
  int _apnsRetryCount = 0;
  static const int _maxApnsRetries = 3;

  // Current FCM token
  String? _currentToken;

  // Či sa token počas tohto behu appky podarilo zaregistrovať (len po povolení).
  bool _registeredThisRun = false;

  // API service instance
  final NotificationAPI _api = NotificationAPI.instance;

  // Callback pre handling notifikácií
  Function(RemoteMessage)? _onNotificationCallback;

  /// Už prebehla plná inicializácia? `init()` sa volá z `didChangeDependencies`,
  /// ktoré sa spúšťa pri KAŽDEJ zmene závislostí (jazyk, téma, škálovanie
  /// písma) — bez tejto poistky sa pri každom takom rebuilde znovu pridal
  /// odber `onMessage`/`onMessageOpenedApp` (duplicitné notifikácie a dvojité
  /// navigovanie z jedného kliknutia) a znovu sa žiadalo o Android povolenie.
  bool _initDone = false;
  String? _initLang;

  String _toLocaleCode(String appLang) {
    // DB používa 'cz'; ak v UI máš 'cs', mapujeme na 'cz'
    switch (appLang) {
      case 'cs':
        return 'cz';
      default:
        return appLang; // sk, en, es, de...
    }
  }

  /// Zobrazí foreground notifikáciu cez zdieľaný plugin z LocalNotificationsService.
  /// Tap callback je jednotný — spracuje ho LocalNotificationsService._onNotificationTapped.
  Future<void> _showForegroundNotification(RemoteMessage message) async {
    try {
      final notification = message.notification;
      if (notification == null) return;

      const AndroidNotificationDetails androidDetails =
          AndroidNotificationDetails(
            'lectio_divina_notifications',
            'Lectio Divina Notifications',
            channelDescription: 'Notifications for Lectio Divina app',
            importance: Importance.high,
            priority: Priority.high,
            ticker: 'ticker',
            icon: '@drawable/ic_stat_lectio',
            number: 1,
          );

      const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        badgeNumber: 1,
      );

      const DarwinNotificationDetails macosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        badgeNumber: 1,
      );

      const NotificationDetails details = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
        macOS: macosDetails,
      );

      await LocalNotificationsService.instance.plugin.show(
        id: message.hashCode,
        title: notification.title,
        body: notification.body,
        notificationDetails: details,
        payload: jsonEncode(message.data),
      );
    } catch (e) {
      _logger.e('Error showing foreground notification: $e');
    }
  }

  Future<void> init(String appLangCode) async {
    if (_initDone) {
      // Zmena jazyka appky: netreba znovu registrovať handlery, len prehlásiť
      // token a témy pre nový jazyk.
      if (_initLang != appLangCode) {
        _logger.i('FCM: jazyk zmenený $_initLang → $appLangCode, preregistrujem');
        _initLang = appLangCode;
        await _register(appLangCode);
      }
      return;
    }
    _initDone = true;
    _initLang = appLangCode;
    try {
      await _initOnce(appLangCode);
    } catch (e) {
      // Neúspešný pokus nesmie inicializáciu zamknúť navždy — ďalší rebuild
      // (alebo zmena jazyka) ju smie zopakovať.
      _initDone = false;
      rethrow;
    }
  }

  /// Jednorazová časť inicializácie — registrácia handlerov a prvé prihlásenie
  /// tokenu. Volať LEN cez [init], ktorý drží poistku proti dvojitému spusteniu.
  Future<void> _initOnce(String appLangCode) async {
    _logger.i('Initializing FCM with language: $appLangCode');
    final m = FirebaseMessaging.instance;

    // Povolenia pre FCM.
    // 11.2.4: systémový dialóg sa už NEpýta pri štarte — za 8 mesiacov ho povolili
    // len ~3 % zariadení. Pýta ho NotificationPromptService po prvom dočítanom /
    // dopočúvanom lectiu, s vysvetlením a výberom času. Tu len zistíme stav a pri
    // už udelenom povolení dokončíme registráciu (iOS: requestPermission bez
    // dialógu zaregistruje APNs).
    if (Platform.isIOS) {
      final before = await m.getNotificationSettings();
      if (before.authorizationStatus == AuthorizationStatus.notDetermined) {
        _logger.i('iOS notification permission not determined — dialóg až po lectiu');
      } else {
        final settings = await m.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
        _logger.i(
          'iOS notification permission status: ${settings.authorizationStatus}',
        );
      }
      await m.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    } else if (Platform.isAndroid) {
      final st = await Permission.notification.status;
      _logger.i('Android notification permission status: $st (dialóg až po lectiu)');
    }

    // Registruj background handler (top-level funkcia)
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    // Foreground message handler - zobraz lokálne notifikácie
    FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      _logger.i('Foreground message received:');
      _logger.i('Title: ${message.notification?.title}');
      _logger.i('Body: ${message.notification?.body}');
      _logger.i('Data: ${message.data}');

      // iOS: systémový banner zobrazí sám (presentation options alert:true) a
      // ťuknutie príde cez onMessageOpenedApp — vlastná lokálna kópia bola
      // duplikát. Android systém v popredí nič nezobrazí, tam ju kreslíme my.
      if (Platform.isIOS) return;
      await _showForegroundNotification(message);
    });

    // Handler pre otvorenie app z notifikácie
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      _logger.i('App opened from notification: ${message.data}');
      if (_onNotificationCallback != null) {
        _onNotificationCallback!(message);
      }
    });

    // Skontroluj či app bol otvorený z notifikácie
    final initialMessage = await m.getInitialMessage();
    if (initialMessage != null) {
      _logger.i('App launched from notification: ${initialMessage.data}');
      if (_onNotificationCallback != null) {
        _onNotificationCallback!(initialMessage);
      }
    }

    // Prvé zaregistrovanie tokenu + témy
    await _register(appLangCode);

    // Refresh tokenu
    m.onTokenRefresh.listen((newToken) {
      _currentToken = newToken;
      _register(_initLang ?? appLangCode);
    });

    // Keď sa zmení prihlásený user, dopíš user_id k tokenu. Jazyk sa berie
    // z `_initLang`, aby odber po zmene jazyka nepoužíval starú hodnotu.
    //
    // Odhlásenie: najprv odpojiť token od účtu, potom zaregistrovať anonymne.
    // Audit 29. 11. (F03): odpájanie bolo len v SessionHandleri (main.dart),
    // ktorý každé prihlásenie cez AuthScreen zahodí (pushAndRemoveUntil) →
    // po odhlásení telefón dostával notifikácie predchádzajúceho účtu. Táto
    // služba žije počas celého behu appky, preto je tu.
    Supabase.instance.client.auth.onAuthStateChange.listen((data) async {
      if (data.event == AuthChangeEvent.signedOut) {
        await deactivateToken();
      }
      await _register(_initLang ?? appLangCode);
    });
  }

  /// Smie sa token posielať na server? Len keď používateľ upozornenia povolil
  /// (Dušanovo rozhodnutie 19. 12. 2026: bez povolenia token nikam
  /// neposielame). Android < 13 hlási povolenie automaticky ako udelené.
  Future<bool> _notificationsPermitted() async {
    try {
      if (Platform.isAndroid) {
        return (await Permission.notification.status).isGranted;
      }
      final s = await FirebaseMessaging.instance.getNotificationSettings();
      return s.authorizationStatus == AuthorizationStatus.authorized ||
          s.authorizationStatus == AuthorizationStatus.provisional;
    } catch (e) {
      _logger.w('Notification permission check failed: $e');
      return false;
    }
  }

  Future<void> _register(String appLangCode) async {
    try {
      if (!await _notificationsPermitted()) {
        _logger.i('FCM: upozornenia nie sú povolené — token neregistrujem');
        return;
      }

      final m = FirebaseMessaging.instance;

      // Pre iOS, počkáme na APNS token ak ešte nie je dostupný
      if (Platform.isIOS) {
        try {
          final apnsToken = await m.getAPNSToken();
          if (apnsToken == null) {
            if (_apnsRetryCount < _maxApnsRetries) {
              _apnsRetryCount++;
              _logger.w(
                'APNS token not available yet, retrying in 2 seconds... (attempt $_apnsRetryCount/$_maxApnsRetries)',
              );
              await Future.delayed(const Duration(seconds: 2));
              return await _register(appLangCode); // Rekurzívne zavolanie
            } else {
              _logger.w(
                'Max APNS token retry attempts reached. Continuing without APNS token.',
              );
              _apnsRetryCount = 0; // Reset pre budúce pokusy
            }
          } else {
            _logger.i('APNS token available: ${apnsToken.substring(0, 20)}...');
            _apnsRetryCount = 0; // Reset úspešných pokusov
          }
        } catch (e) {
          _logger.w(
            'Failed to get APNS token: $e. Continuing with FCM token only.',
          );
          _apnsRetryCount = 0; // Reset pri chybe
        }
      }

      final token = await m.getToken();
      if (token == null || token.isEmpty) {
        _logger.w('FCM token is null or empty');
        return;
      }

      _currentToken = token;
      _logger.i('FCM Token: ${token.substring(0, 20)}...');

      final code = _toLocaleCode(appLangCode); // 'sk'|'en'|'cz'|'es'|'de'
      final platform = Platform.isIOS
          ? 'ios'
          : Platform.isMacOS
          ? 'macos'
          : 'android';
      final packageInfo = await PackageInfo.fromPlatform();
      final appVersion = '${packageInfo.version}+${packageInfo.buildNumber}';

      _logger.i('Registering with locale: $code, platform: $platform');

      // Získaj IANA timezone pre timezone-aware push notifikácie
      final timezone = LocalNotificationsService.instance.currentTimezoneName;

      // Registrácia ide VŽDY cez /api/public/fcm-token — pre prihlásených aj
      // neprihlásených. Priamy Supabase upsert tu bol do 5. 9. 2026 a pre
      // prihlásených padal: `INSERT … ON CONFLICT DO UPDATE` vyžaduje, aby bol
      // konfliktný riadok viditeľný cez SELECT politiku (`user_id = auth.uid()`),
      // takže token vytvorený anonymne pred prihlásením používateľ „nevidel"
      // → 42501 a token sa k účtu nikdy nepripojil. Server (service-role) to
      // vyrieši jedným zápisom a `user_id` berie z overeného Bearer tokenu.
      try {
        await _registerToken(
          token: token,
          deviceType: platform,
          localeCode: code,
          appVersion: appVersion,
          timezone: timezone,
        );
      } catch (dbError) {
        _logger.e('❌ Token registration failed: $dbError');
        // Pokračujeme aj s chybou - token je stále platný lokálne
      }

      _logger.i('Successfully completed FCM token registration');
    } catch (e) {
      _logger.e('Error in FCM registration: $e');
    }
  }

  /// Backend base URL (www. kvôli apex 301-redirectu).
  String get _backendUrl =>
      dotenv.env['NEXT_PUBLIC_BACKEND_URL'] ?? 'https://www.lectio.one';

  /// Registrácia tokenu cez `/api/public/fcm-token` — jediná cesta pre
  /// prihlásených aj neprihlásených. Ak je session, priloží sa Bearer a server
  /// z neho vezme `user_id` (a tým prevezme aj token registrovaný anonymne
  /// pred prihlásením). Bez session sa token uloží s `user_id = NULL`.
  Future<void> _registerToken({
    required String token,
    required String deviceType,
    required String localeCode,
    required String appVersion,
    required String timezone,
  }) async {
    try {
      final session = Supabase.instance.client.auth.currentSession;
      final res = await http
          .post(
            Uri.parse('$_backendUrl/api/public/fcm-token'),
            headers: {
              'Content-Type': 'application/json',
              if (session != null) 'Authorization': 'Bearer ${session.accessToken}',
            },
            body: jsonEncode({
              'token': token,
              'device_type': deviceType,
              'locale_code': localeCode,
              'app_version': appVersion,
              'timezone': timezone,
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (res.statusCode == 200) {
        _registeredThisRun = true;
        _logger.i('✅ Token registered (${session != null ? 'authed' : 'anon'})');
      } else {
        _logger.w('⚠️ fcm-token endpoint ${res.statusCode}: ${res.body}');
      }
    } catch (e) {
      _logger.e('❌ Token registration failed: $e');
    }
  }

  /// Zavolaj pri zmene jazyka v appke
  Future<void> onLanguageChanged(String oldAppLang, String newAppLang) async {
    try {
      _logger.i('Language changed from $oldAppLang to $newAppLang');
      if (!await _notificationsPermitted()) return;
      final m = FirebaseMessaging.instance;
      final newCode = _toLocaleCode(newAppLang);

      final token = await m.getToken();
      if (token != null) {
        // Rovnaká cesta ako pri registrácii — endpoint (upsert po tokene
        // aktualizuje len poslané polia, ostatné stĺpce nechá tak).
        try {
          final session = Supabase.instance.client.auth.currentSession;
          final res = await http
              .post(
                Uri.parse('$_backendUrl/api/public/fcm-token'),
                headers: {
                  'Content-Type': 'application/json',
                  if (session != null)
                    'Authorization': 'Bearer ${session.accessToken}',
                },
                body: jsonEncode({'token': token, 'locale_code': newCode}),
              )
              .timeout(const Duration(seconds: 15));
          if (res.statusCode == 200) {
            _logger.i('✅ Language updated (${session != null ? 'authed' : 'anon'})');
          } else {
            _logger.w('⚠️ fcm-token endpoint ${res.statusCode}: ${res.body}');
          }
        } catch (e) {
          _logger.w('Failed to update language: $e');
        }
      }
      _logger.i('Language change completed');
    } catch (e) {
      _logger.e('Error changing language: $e');
    }
  }

  /// Získa notification preferences z backend API
  Future<NotificationPreferencesResponse?> getNotificationPreferences({
    bool forceRefresh = false,
  }) async {
    try {
      return await _api.getNotificationPreferences(forceRefresh: forceRefresh);
    } catch (e) {
      _logger.e('Failed to get notification preferences: $e');
      return null;
    }
  }

  /// Aktualizuje preferencie pre konkrétny topic
  Future<bool> updateTopicPreference(String topicId, bool isEnabled) async {
    try {
      // Ulož do databázy - backend bude používať multicast na FCM tokeny
      await _api.updateTopicPreference(topicId: topicId, isEnabled: isEnabled);
      _logger.i(
        '✅ Updated topic preference in database: $topicId = $isEnabled',
      );

      return true;
    } catch (e) {
      _logger.e('❌ Failed to update topic preference: $e');
      return false;
    }
  }

  /// Hromadne aktualizuje viacero topic preferencií
  Future<bool> updateMultipleTopicPreferences(
    Map<String, bool> preferences,
  ) async {
    try {
      // Ulož do databázy - backend bude používať multicast na FCM tokeny
      await _api.updateMultipleTopicPreferences(preferences: preferences);
      _logger.i(
        '✅ Updated ${preferences.length} topic preferences in database',
      );

      return true;
    } catch (e) {
      _logger.e('❌ Failed to update multiple topic preferences: $e');
      return false;
    }
  }

  /// Deaktivuje FCM token (pri odhlásení)
  Future<void> deactivateToken() async {
    try {
      if (_currentToken != null) {
        // Cez endpoint: `signedOut` prichádza až po zahodení session, takže
        // priamy UPDATE by RLS ticho zahodila (0 riadkov, bez chyby) a token by
        // ostal aktívny aj priradený odhlásenému účtu — ten by na tomto
        // telefóne ďalej dostával osobné notifikácie.
        final res = await http
            .post(
              Uri.parse('$_backendUrl/api/public/fcm-token'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({'token': _currentToken, 'action': 'logout'}),
            )
            .timeout(const Duration(seconds: 15));
        if (res.statusCode == 200) {
          _logger.i('✅ FCM token deactivated (logout)');
        } else {
          _logger.w('⚠️ fcm-token logout ${res.statusCode}: ${res.body}');
        }
      }
    } catch (e) {
      _logger.e('Failed to deactivate FCM token: $e');
    }
  }

  /// Získa aktuálny FCM token
  Future<String?> getCurrentToken() async {
    try {
      final m = FirebaseMessaging.instance;
      final token = await m.getToken();
      _currentToken = token;
      return token;
    } catch (e) {
      _logger.e('Failed to get current FCM token: $e');
      return null;
    }
  }

  /// Testuje notification permissions
  Future<bool> hasNotificationPermissions() async {
    try {
      if (Platform.isIOS) {
        final settings = await FirebaseMessaging.instance
            .getNotificationSettings();
        return settings.authorizationStatus == AuthorizationStatus.authorized;
      } else if (Platform.isAndroid) {
        final status = await Permission.notification.status;
        return status.isGranted;
      }
      return false;
    } catch (e) {
      _logger.e('Failed to check notification permissions: $e');
      return false;
    }
  }

  /// Request notification permissions
  Future<bool> requestNotificationPermissions() async {
    try {
      if (Platform.isIOS) {
        final settings = await FirebaseMessaging.instance.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
        _trackPermissionResult(_authStatusName(settings.authorizationStatus));
        final granted =
            settings.authorizationStatus == AuthorizationStatus.authorized;
        // Token sa na server posiela až po povolení (iOS: aj APNs až teraz).
        if (granted) await refreshRegistration();
        return granted;
      } else if (Platform.isAndroid) {
        final result = await Permission.notification.request();
        _trackPermissionResult(result.isGranted ? 'granted' : 'denied');
        if (result.isGranted) await refreshRegistration();
        return result.isGranted;
      }
      return false;
    } catch (e) {
      _logger.e('Failed to request notification permissions: $e');
      return false;
    }
  }

  /// Umami: výsledok žiadosti o povolenie notifikácií.
  void _trackPermissionResult(String result) {
    UmamiAnalyticsService().trackEvent(
      'notification_permission',
      eventData: {
        'result': result,
        'platform': Platform.isIOS ? 'ios' : 'android',
      },
    );
  }

  static String _authStatusName(AuthorizationStatus status) {
    switch (status) {
      case AuthorizationStatus.authorized:
        return 'granted';
      case AuthorizationStatus.provisional:
        return 'provisional';
      case AuthorizationStatus.denied:
        return 'denied';
      case AuthorizationStatus.notDetermined:
        return 'not_determined';
      // firebase_messaging 16.7+: systém už dialóg nezobrazí (trvalé zamietnutie).
      case AuthorizationStatus.deniedPermanently:
        return 'denied_permanently';
    }
  }

  /// Vráti `true`, ak sú notifikácie zablokované na úrovni systému a OS už
  /// znova nezobrazí dialóg s povolením — používateľa treba poslať do
  /// systémových nastavení (cez [openSystemNotificationSettings]).
  Future<bool> isNotificationPermissionBlocked() async {
    try {
      if (Platform.isIOS) {
        final settings =
            await FirebaseMessaging.instance.getNotificationSettings();
        // `denied` / `deniedPermanently` = používateľ to už zamietol → iOS znova nepýta.
        // `notDetermined` = ešte sa nepýtalo → dialóg sa dá zobraziť.
        return settings.authorizationStatus == AuthorizationStatus.denied ||
            settings.authorizationStatus == AuthorizationStatus.deniedPermanently;
      } else if (Platform.isAndroid) {
        // Permanentne zamietnuté (Android 13+) → request() už dialóg nezobrazí.
        return await Permission.notification.isPermanentlyDenied;
      }
      return false;
    } catch (e) {
      _logger.e('Failed to check blocked notification permission: $e');
      return false;
    }
  }

  /// Otvorí systémové nastavenia aplikácie (sekcia povolení).
  Future<bool> openSystemNotificationSettings() => openAppSettings();

  /// Po udelení povolenia (NotificationPromptService / nastavenia) znova
  /// zaregistruje token — na iOS sa až teraz dá získať APNs token.
  Future<void> refreshRegistration() async {
    if (!_initDone) return;
    _apnsRetryCount = 0;
    await _register(_initLang ?? 'sk');
  }

  /// Zaregistruje token, ak sa to počas tohto behu appky ešte nepodarilo —
  /// napr. používateľ povolil upozornenia v systémových nastaveniach a vrátil
  /// sa na obrazovku upozornení.
  Future<void> ensureRegistered() async {
    if (_registeredThisRun) return;
    await refreshRegistration();
  }

  /// Nastaví callback pre spracovanie notifikácií
  void setNotificationCallback(Function(RemoteMessage) callback) {
    _onNotificationCallback = callback;
  }

  /// Aktualizuje preferovaný čas denného lectia v user_fcm_tokens
  /// [time] je TimeOfDay alebo null (reset na default 08:00)
  Future<bool> updatePreferredLectioTime(TimeOfDay? time) async {
    try {
      if (!await _notificationsPermitted()) return false;
      final token = _currentToken ?? await getCurrentToken();
      if (token == null) {
        _logger.w('Cannot update preferred lectio time: no FCM token');
        return false;
      }

      final timeStr = time != null
          ? '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}'
          : '08:00';

      // Cez endpoint, nie priamym zápisom: neprihlásenému RLS priamy update
      // ticho odmietne (`user_id = auth.uid()` na anonymnom riadku neplatí),
      // takže by si čas denného lectia nenastavil — a obrazovka nastavení
      // prihlásenie nevyžaduje.
      final session = Supabase.instance.client.auth.currentSession;
      final res = await http
          .post(
            Uri.parse('$_backendUrl/api/public/fcm-token'),
            headers: {
              'Content-Type': 'application/json',
              if (session != null)
                'Authorization': 'Bearer ${session.accessToken}',
            },
            body: jsonEncode({
              'token': token,
              'preferred_lectio_time': timeStr,
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (res.statusCode != 200) {
        _logger.w('⚠️ preferred_lectio_time ${res.statusCode}: ${res.body}');
        return false;
      }

      _logger.i('✅ Preferred lectio time updated to $timeStr');
      return true;
    } catch (e) {
      _logger.e('❌ Failed to update preferred lectio time: $e');
      return false;
    }
  }

  /// Získa preferovaný čas denného lectia z user_fcm_tokens
  Future<TimeOfDay?> getPreferredLectioTime() async =>
      (await getDeviceNotificationSettings())?.preferredLectioTime;

  /// Nastavenia zariadenia (čas denného lectia + príznaky odhlásenia) podľa
  /// FCM tokenu. Rovnaký dôvod pre endpoint ako pri zápise — anonymnému
  /// SELECT cez RLS nevráti nič. `null` = token nie je / sieť zlyhala.
  Future<DeviceNotificationSettings?> getDeviceNotificationSettings() async {
    try {
      final token = _currentToken ?? await getCurrentToken();
      if (token == null) return null;

      final res = await http
          .get(
            Uri.parse(
              '$_backendUrl/api/public/fcm-token?token=${Uri.encodeQueryComponent(token)}',
            ),
          )
          .timeout(const Duration(seconds: 15));

      if (res.statusCode != 200) {
        _logger.w('⚠️ device settings GET ${res.statusCode}');
        return null;
      }

      final json = jsonDecode(res.body) as Map<String, dynamic>;
      TimeOfDay? time;
      final timeStr = json['preferred_lectio_time'] as String?;
      if (timeStr != null) {
        final parts = timeStr.split(':');
        final h = parts.isNotEmpty ? int.tryParse(parts[0]) : null;
        final m = parts.length > 1 ? int.tryParse(parts[1]) : null;
        if (h != null && m != null) time = TimeOfDay(hour: h, minute: m);
      }
      return DeviceNotificationSettings(
        preferredLectioTime: time,
        dailyLectioEnabled: json['daily_lectio_enabled'] as bool? ?? true,
        announcementsEnabled: json['announcements_enabled'] as bool? ?? true,
      );
    } catch (e) {
      _logger.e('Failed to get device notification settings: $e');
      return null;
    }
  }

  /// Zapne/vypne denný push lectia alebo ručné oznamy pre TOTO zariadenie —
  /// funguje aj bez účtu (predtým si neprihlásený nevedel vypnúť nič).
  Future<bool> setDeviceNotificationFlags({
    bool? dailyLectioEnabled,
    bool? announcementsEnabled,
  }) async {
    if (dailyLectioEnabled == null && announcementsEnabled == null) return true;
    try {
      if (!await _notificationsPermitted()) return false;
      final token = _currentToken ?? await getCurrentToken();
      if (token == null) {
        _logger.w('Cannot update device flags: no FCM token');
        return false;
      }
      final session = Supabase.instance.client.auth.currentSession;
      final res = await http
          .post(
            Uri.parse('$_backendUrl/api/public/fcm-token'),
            headers: {
              'Content-Type': 'application/json',
              if (session != null)
                'Authorization': 'Bearer ${session.accessToken}',
            },
            body: jsonEncode({
              'token': token,
              'daily_lectio_enabled': ?dailyLectioEnabled,
              'announcements_enabled': ?announcementsEnabled,
            }),
          )
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) {
        _logger.w('⚠️ device flags POST ${res.statusCode}: ${res.body}');
        return false;
      }
      _logger.i(
        '✅ Device flags updated (daily: $dailyLectioEnabled, announcements: $announcementsEnabled)',
      );
      return true;
    } catch (e) {
      _logger.e('❌ Failed to update device flags: $e');
      return false;
    }
  }
}
