import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';

/// Orientácia obrazovky appky.
///
/// Appka je na výšku (portrait) — nastavuje sa v `main.dart` pri štarte.
/// Výnimka: video Potuliek na celú obrazovku je na ležato (Dušan 7. 12.:
/// všetko na výšku, len videá na šírku).
///
/// iOS: Info.plist povoľuje na iPhone aj landscape (inak by ho iOS nepustil
/// ani Potulkám); zvyšok appky drží na výšku práve tento zámok v Dart
/// (výsledná orientácia = prienik Info.plist × [defaults] = len portrait).
class AppOrientation {
  AppOrientation._();

  static const defaults = <DeviceOrientation>[
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ];

  static const landscape = <DeviceOrientation>[
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ];

  static Future<void> lockDefault() =>
      SystemChrome.setPreferredOrientations(defaults);

  static Future<void> lockLandscape() =>
      SystemChrome.setPreferredOrientations(landscape);
}

/// Orientácia podľa VRCHNEJ obrazovky (11.3.1, code review 29. 11.):
/// Video Potuliek (`/potulky/video`) na ležato, všetko ostatné na výšku.
///
/// Predtým si Potulky zamkli ležato samy a výšku vracali len pri vlastnom
/// zatvorení — obrazovka otvorená NAD nimi (push, deep link, widget →
/// lectio) sa preto ukázala na šírku. Dialógy a spodné panely (nie
/// [PageRoute]) orientáciu nemenia.
class OrientationRouteObserver extends NavigatorObserver {
  bool? _landscape;

  /// Čisté rozhodnutie (testované bez enginu).
  static bool wantsLandscape(String? routeName) =>
      routeName == '/potulky/video';

  void _apply(Route<dynamic>? top) {
    if (top is! PageRoute) return;
    final landscape = wantsLandscape(top.settings.name);
    if (landscape == _landscape) return;
    _landscape = landscape;
    landscape ? AppOrientation.lockLandscape() : AppOrientation.lockDefault();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _apply(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _apply(previousRoute);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (newRoute?.isCurrent ?? false) _apply(newRoute);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute?.isCurrent ?? false) _apply(previousRoute);
  }
}

/// Jediná inštancia pre `MaterialApp.navigatorObservers`.
final orientationRouteObserver = OrientationRouteObserver();
