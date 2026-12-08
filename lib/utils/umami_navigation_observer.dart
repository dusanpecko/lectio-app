import 'package:flutter/widgets.dart';
import 'package:lectio_divina/services/umami_analytics_service.dart';
import 'package:lectio_divina/utils/app_logger.dart';
import 'package:lectio_divina/utils/foreground_gate.dart';

class UmamiNavigationObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    _trackScreen(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    if (newRoute != null) {
      _trackScreen(newRoute);
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    if (previousRoute != null) {
      _trackScreen(previousRoute);
    }
  }

  /// Obrazovka otvorená, kým appka nebola v popredí (štart na pozadí
  /// z pushu) — pošle sa až keď ju človek naozaj uvidí (11.3.1): pri prvom
  /// `resumed` do 15 s, inak pri neskoršom návrate ([onAppResumed]).
  static String? _pending;
  static bool _waiting = false;

  /// Volá main.dart pri `AppLifecycleState.resumed`.
  static void onAppResumed() => _sendPending();

  static void _sendPending() {
    final path = _pending;
    _pending = null;
    if (path == null) return;
    appLogger.d('📊 Umami Tracking Screen (po návrate do popredia): $path');
    UmamiAnalyticsService().trackPageView(path: path);
  }

  void _trackScreen(Route<dynamic> route) {
    final screenName = route.settings.name;

    if (screenName != null) {
      if (ForegroundGate.isForeground) {
        _pending = null;
        appLogger.d('📊 Umami Tracking Screen: $screenName');
        UmamiAnalyticsService().trackPageView(path: screenName);
      } else {
        _pending = screenName;
        if (!_waiting) {
          _waiting = true;
          ForegroundGate.whenForeground(_sendPending).whenComplete(
            () => _waiting = false,
          );
        }
      }
    } else {
      appLogger.w(
        '⚠️ Umami Tracking: Route "${route.runtimeType}" has NO NAME. Add RouteSettings(name: "/...")',
      );
    }
  }
}
