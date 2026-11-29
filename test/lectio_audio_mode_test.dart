import 'package:flutter_test/flutter_test.dart';
import 'package:lectio_divina/models/podcast_episode.dart';
import 'package:lectio_divina/services/lectio_audio_mode.dart';

void main() {
  PodcastEpisode ep({String? l, String? s, String? l1, String? s1}) =>
      PodcastEpisode(
        id: '1',
        lang: 'sk',
        audioUrl: 'podcast.mp3',
        fullLongAudio: l,
        fullShortAudio: s,
        fullLongAudio1v: l1,
        fullShortAudio1v: s1,
      );

  group('resolveAudio', () {
    final all = ep(l: 'L', s: 'S', l1: 'L1', s1: 'S1');

    test('default = jeden hlas + hudba', () {
      expect(all.resolveAudio('long').url, 'L1');
      expect(all.resolveAudio('nezname').url, 'L1');
    });
    test('jeden hlas bez hudby', () => expect(all.resolveAudio('short').url, 'S1'));
    test('muž + žena + hudba', () => expect(all.resolveAudio('duo').url, 'L'));

    test('deň bez jednohlasu → dvojhlas (staršie dni, iné jazyky)', () {
      final old = ep(l: 'L', s: 'S');
      expect(old.resolveAudio('long').url, 'L');
      expect(old.resolveAudio('short').url, 'S');
    });
    test('nič kombinované → podcast', () {
      expect(ep().resolveAudio('long'), (url: 'podcast.mp3', variant: 'podcast'));
    });
  });

  group('stepAudio', () {
    final data = {'lectio_audio': 'a', 'lectio_audio_1v': 'b', 'oratio_audio': 'c'};
    test('jeden hlas berie *_1v', () => expect(LectioAudioMode.stepAudio(data, 'lectio_audio', 'long'), 'b'));
    test('duo berie pôvodné', () => expect(LectioAudioMode.stepAudio(data, 'lectio_audio', 'duo'), 'a'));
    test('oratio nemá variant', () => expect(LectioAudioMode.stepAudio(data, 'oratio_audio', 'long'), 'c'));
  });
}
