/// „Dnešok“ pre obsah appky (lectio, úvod, Actio, podcast, obdobie).
///
/// Na snímky pre web a obchody (Dušan 20. 12. 2026) sa dá appka spustiť
/// z terminálu s pevným dňom:
///
///     flutter run --dart-define=SCREENSHOT_DATE=2026-03-15
///
/// Celá appka potom považuje tento deň za dnešok (úvod, lišta dní, kalendár,
/// limity dátumov, obrázky obdobia). Čas dňa ostáva skutočný (pozdrav ráno/
/// večer). Buildy pre obchody prepínač nemajú → vždy skutočný dátum.
///
/// Meranie (AppActivityService, Umami), notifikácie, cache a časové pečiatky
/// záznamov ostávajú na `DateTime.now()` — tam musí byť skutočný čas.
class AppClock {
  AppClock._();

  static const String _screenshotDate = String.fromEnvironment('SCREENSHOT_DATE');

  /// Pevný deň zo `SCREENSHOT_DATE`, inak `null`.
  static final DateTime? fakeDay =
      _screenshotDate.isEmpty ? null : DateTime.tryParse(_screenshotDate);

  static bool get isFaked => fakeDay != null;

  /// Skutočný čas, pri snímkach s dátumom zo `SCREENSHOT_DATE`.
  static DateTime now() {
    final real = DateTime.now();
    final day = fakeDay;
    if (day == null) return real;
    return DateTime(
      day.year,
      day.month,
      day.day,
      real.hour,
      real.minute,
      real.second,
      real.millisecond,
    );
  }

  /// Dnešok ako `YYYY-MM-DD` (miestny čas).
  static String todayIso() {
    final d = now();
    return '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }
}
