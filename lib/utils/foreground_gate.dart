import 'dart:async';

import 'package:flutter/scheduler.dart';

/// Rozlíšenie „človek appku naozaj otvoril“ vs. „systém ju spustil na pozadí“
/// (11.3.1, docs/RETENTION_MERANIE_PLAN.md).
///
/// Android pri rannom pushi spustí proces appky bez obrazovky → doteraz sa
/// zapísalo otvorenie (DAU +600–700 denne) aj Umami pageview `/`. Otvorenie
/// sa smie zapísať LEN v stave [AppLifecycleState.resumed].
class ForegroundGate {
  ForegroundGate._();

  /// Čisté rozhodnutie (testované bez Flutter enginu).
  static bool isRealOpen(AppLifecycleState? state) =>
      state == AppLifecycleState.resumed;

  static bool get isForeground =>
      isRealOpen(SchedulerBinding.instance.lifecycleState);

  /// Zavolá [action], keď je appka v popredí: hneď, alebo keď sa do
  /// [timeout] objaví `resumed` (pri štarte býva stav chvíľu neznámy).
  /// Ak sa nedočká, nič neurobí — skutočný návrat do popredia potom zachytí
  /// `didChangeAppLifecycleState(resumed)`.
  static Future<bool> whenForeground(
    FutureOr<void> Function() action, {
    Duration timeout = const Duration(seconds: 15),
    Duration poll = const Duration(milliseconds: 300),
  }) async {
    // Počet pokusov namiesto hodín (DateTime) — funguje aj vo falošnom čase testov.
    final attempts = (timeout.inMilliseconds / poll.inMilliseconds).ceil();
    for (var i = 0; i <= attempts; i++) {
      if (isForeground) {
        await action();
        return true;
      }
      if (i < attempts) await Future<void>.delayed(poll);
    }
    return false;
  }
}
