/// Režim prehrávania audia lectia (Nastavenia → Lectio audio), uložený
/// v SharedPreferences pod [prefKey].
///
/// 11.3 (Dušan 29. 11. 2026): na dva hlasy (muž + žena) prišli sťažnosti,
/// mnohým sa však páčia → voľba. Predvolený je jeden hlas (Hlas 1 číta aj
/// lectio, meditatio, contemplatio). Hodnoty 'long'/'short' sú zo starších
/// verzií — ostávajú, len už znamenajú jeden hlas (s hudbou / bez hudby).
abstract final class LectioAudioMode {
  static const prefKey = 'lectio_audio_mode';

  /// Jeden hlas + hudba (default).
  static const long = 'long';

  /// Jeden hlas bez hudby.
  static const short = 'short';

  /// Muž + žena + hudba.
  static const duo = 'duo';

  static String normalize(String? mode) =>
      mode == short || mode == duo ? mode! : long;

  /// Hrá sa jednohlasný variant krokov (`*_audio_1v`)?
  static bool isOneVoice(String? mode) => normalize(mode) != duo;

  /// Kroky, ktoré majú jednohlasný variant (inak ich číta Hlas 2).
  static const oneVoiceSteps = {'lectio_audio', 'meditatio_audio', 'contemplatio_audio'};

  /// URL audia kroku podľa režimu: pri jednom hlase `lectio_audio_1v`, ak
  /// existuje, inak pôvodné pole.
  static String? stepAudio(Map<String, dynamic> data, String audioField, String? mode) {
    if (isOneVoice(mode) && oneVoiceSteps.contains(audioField)) {
      final v = (data['${audioField}_1v'] as String?)?.trim();
      if (v != null && v.isNotEmpty) return v;
    }
    return data[audioField] as String?;
  }
}
