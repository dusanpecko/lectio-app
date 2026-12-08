import 'package:flutter_test/flutter_test.dart';
import 'package:lectio_divina/models/podcast_episode.dart';
import 'package:lectio_divina/services/lectio_audio_mode.dart';
import 'package:lectio_divina/services/media_player_bus.dart';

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

    test('default = dva hlasy + hudba', () {
      expect(all.resolveAudio('long'), (url: 'L', variant: 'long'));
      expect(all.resolveAudio('nezname').url, 'L');
    });
    test(
      'dva hlasy bez hudby',
      () => expect(all.resolveAudio('short').url, 'S'),
    );
    test('jeden hlas + hudba', () {
      expect(all.resolveAudio('long', oneVoice: true), (
        url: 'L1',
        variant: 'long_1v',
      ));
    });
    test('jeden hlas bez hudby', () {
      expect(all.resolveAudio('short', oneVoice: true), (
        url: 'S1',
        variant: 'short_1v',
      ));
    });
    test('deň bez jednohlasu → dva hlasy s rovnakou hudbou', () {
      final old = ep(l: 'L', s: 'S');
      expect(old.resolveAudio('long', oneVoice: true).url, 'L');
      expect(old.resolveAudio('short', oneVoice: true).url, 'S');
    });
    test('nič kombinované → podcast', () {
      expect(ep().resolveAudio('long'), (
        url: 'podcast.mp3',
        variant: 'podcast',
      ));
    });
  });

  group('stepAudio', () {
    final data = {
      'lectio_audio': 'a',
      'lectio_audio_1v': 'b',
      'oratio_audio': 'c',
    };
    test(
      'jeden hlas berie *_1v',
      () => expect(LectioAudioMode.stepAudio(data, 'lectio_audio', true), 'b'),
    );
    test(
      'dva hlasy berú pôvodné',
      () => expect(LectioAudioMode.stepAudio(data, 'lectio_audio', false), 'a'),
    );
    test(
      'oratio nemá variant',
      () => expect(LectioAudioMode.stepAudio(data, 'oratio_audio', true), 'c'),
    );
  });

  test('normalize: hodnoty zo starších verzií', () {
    expect(LectioAudioMode.normalize(null), 'long');
    expect(LectioAudioMode.normalize('steps'), 'long');
    expect(LectioAudioMode.normalizeVoice(null), 'duo');
  });

  test('Umami variant z ID média (long_1v nesmie byť „1v“)', () {
    expect(
      MediaPlayerBus.variantOfForTest('lectio_audio_12_long_1v'),
      'long_1v',
    );
    expect(
      MediaPlayerBus.variantOfForTest('lectio_audio_a1b2-c3_short'),
      'short',
    );
    expect(MediaPlayerBus.variantOfForTest('podcast_5'), 'podcast');
  });
}
