import 'package:shared_preferences/shared_preferences.dart';

import 'umami_analytics_service.dart';

/// Nastavenie audia lectia (Nastavenia → Lectio audio) = dve nezávislé voľby:
///
///  - **hudba** — [prefKey] `lectio_audio_mode`: [long] = s hudbou (default),
///    [short] = bez hudby. Hodnoty sú zo starších verzií, význam sa nemení.
///  - **hlas** (11.3) — [voicePrefKey] `lectio_audio_voice`: [duo] = muž + žena
///    (default), [one] = jeden hlas (Hlas 1 číta aj lectio, meditatio,
///    contemplatio → stĺpce `*_audio_1v`).
///
/// Dušan 29. 11. 2026: na dva hlasy prišli 3 sťažnosti, mnohým sa však páčia →
/// predvolené ostáva muž + žena, jeden hlas je voľba (Nastavenia + „Čo je nové“).
/// Výber sa meria v Umami (`lectio_audio_choice`), počúvanie v `audio_start` /
/// `audio_finish` cez variant long / short / long_1v / short_1v.
abstract final class LectioAudioMode {
  static const prefKey = 'lectio_audio_mode';
  static const long = 'long';
  static const short = 'short';

  static const voicePrefKey = 'lectio_audio_voice';
  static const duo = 'duo';
  static const one = 'one';

  static String normalize(String? music) => music == short ? short : long;
  static String normalizeVoice(String? voice) => voice == one ? one : duo;

  /// Jednohlasné audio sa zatiaľ generuje len po slovensky — inde by voľba
  /// sľubovala niečo, čo deň nemá.
  static bool voiceChoiceAvailable(String languageCode) => languageCode == 'sk';

  static Future<({String music, bool oneVoice})> load() async {
    final prefs = await SharedPreferences.getInstance();
    return (
      music: normalize(prefs.getString(prefKey)),
      oneVoice: normalizeVoice(prefs.getString(voicePrefKey)) == one,
    );
  }

  /// Uloží voľbu a pošle ju do Umami. [source] = 'settings' / 'whats_new' /
  /// 'onboarding'. [track] = false: len uloží (sprievodca posiela konečnú
  /// voľbu raz, pri odchode zo stránky).
  static Future<void> save({
    String? music,
    String? voice,
    required String source,
    bool track = true,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (music != null) await prefs.setString(prefKey, normalize(music));
    if (voice != null) {
      await prefs.setString(voicePrefKey, normalizeVoice(voice));
    }
    if (!track) return;
    UmamiAnalyticsService().trackEvent(
      'lectio_audio_choice',
      eventData: {
        'voice': normalizeVoice(prefs.getString(voicePrefKey)),
        'music': normalize(prefs.getString(prefKey)),
        'source': source,
      },
    );
  }

  /// Kroky, ktoré majú jednohlasný variant (inak ich číta Hlas 2).
  static const oneVoiceSteps = {
    'lectio_audio',
    'meditatio_audio',
    'contemplatio_audio',
  };

  /// URL audia kroku: pri jednom hlase `lectio_audio_1v`, ak existuje, inak
  /// pôvodné pole.
  static String? stepAudio(
    Map<String, dynamic> data,
    String audioField,
    bool oneVoice,
  ) {
    if (oneVoice && oneVoiceSteps.contains(audioField)) {
      final v = (data['${audioField}_1v'] as String?)?.trim();
      if (v != null && v.isNotEmpty) return v;
    }
    return data[audioField] as String?;
  }
}
