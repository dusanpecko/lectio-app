import 'package:flutter/widgets.dart';

/// Vstup do appky ako stav, nie navigácia (audit F03).
///
/// Koreňová route `FCMInitializer(SessionHandler)` drží lifecycle observer
/// a odber prihlásenia — nesmie sa odstrániť cez `pushAndRemoveUntil`.
/// Prihlásenie/hosť preto len upraví stav a vráti sa na koreň; SessionHandler
/// sám ukáže Home alebo prihlásenie.
class AppEntry {
  AppEntry._();

  /// Používateľ zvolil „Pokračovať ako hosť“ (len do zatvorenia appky,
  /// rovnako ako doteraz; po odhlásení sa ruší).
  static bool guest = false;

  /// Zvýši sa pri každom vstupe — SessionHandler si znovu prečíta session.
  static final ValueNotifier<int> changes = ValueNotifier<int>(0);

  /// Vstup do appky po prihlásení ([asGuest] = bez účtu).
  static void enter(BuildContext context, {bool asGuest = false}) {
    if (asGuest) guest = true;
    changes.value++;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  /// Odhlásenie / zmazanie účtu — späť na koreň, ten ukáže prihlásenie.
  static void leave(BuildContext context) {
    guest = false;
    changes.value++;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }
}
