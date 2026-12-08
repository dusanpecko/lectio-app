import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lectio_divina/utils/foreground_gate.dart';

// 11.3.1: otvorenie appky sa ráta LEN v popredí (docs/RETENTION_MERANIE_PLAN.md).
void main() {
  test('len resumed je skutočné otvorenie', () {
    expect(ForegroundGate.isRealOpen(AppLifecycleState.resumed), isTrue);
    for (final s in [
      AppLifecycleState.paused,
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.detached,
      null, // štart na pozadí — stav ešte neznámy
    ]) {
      expect(ForegroundGate.isRealOpen(s), isFalse, reason: '$s');
    }
  });

  testWidgets('pri pozadí sa akcia nespustí, po návrate do popredia áno', (
    tester,
  ) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    var called = 0;
    final f = ForegroundGate.whenForeground(
      () => called++,
      timeout: const Duration(seconds: 2),
      poll: const Duration(milliseconds: 100),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(called, 0);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 200));
    expect(await f, isTrue);
    expect(called, 1);
  });

  testWidgets('ostane na pozadí → po čase sa vzdá, nič nezapíše', (
    tester,
  ) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    var called = 0;
    final f = ForegroundGate.whenForeground(
      () => called++,
      timeout: const Duration(milliseconds: 500),
      poll: const Duration(milliseconds: 100),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(await f, isFalse);
    expect(called, 0);
  });
}
