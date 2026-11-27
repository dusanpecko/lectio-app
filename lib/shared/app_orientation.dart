import 'package:flutter/services.dart';

/// Orientácia obrazovky appky.
///
/// Appka je na výšku (portrait) — nastavuje sa v `main.dart` pri štarte.
/// Výnimka: Potulky Bibliou sú na ležato a po odchode sa vracia [defaults].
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
