import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lectio_divina/bible/bible_audio_offline.dart';

// 11.3.1: počúvanie Biblie offline — zoznam stiahnutých kapitol musí prežiť
// uloženie/načítanie, pokazené dáta nesmú appku zhodiť.
void main() {
  test('kapitola: uloženie a načítanie (relatívna cesta, časy veršov)', () {
    const ch = OfflineChapter('https://x.sk/mk/1.mp3?v=1', 'SSV/Mk/1.mp3', [
      (1, 0.0),
      (2, 4.5),
    ], 1200);
    final back = OfflineChapter.fromJson(jsonDecode(jsonEncode(ch.toJson())));
    expect(back!.url, ch.url);
    expect(back.path, 'SSV/Mk/1.mp3');
    expect(back.verses, [(1, 0.0), (2, 4.5)]);
    expect(back.bytes, 1200);
  });

  test('manifest: knihy a kapitoly, pokazené položky sa preskočia', () {
    final raw = jsonEncode({
      'SSV|Mk': {
        '1': {
          'url': 'https://x.sk/1.mp3',
          'path': 'SSV/Mk/1.mp3',
          'verses': [
            [1, 0],
          ],
          'bytes': 10,
        },
        '2': {'path': 'chýba url'},
        'x': {'url': 'u', 'path': 'p'},
      },
      'SSV|Lk': 'zlé',
    });
    final m = BibleAudioOffline.decodeManifest(raw);
    expect(m.keys, ['SSV|Mk']);
    expect(m['SSV|Mk']!.keys, [1]);
  });

  test('pokazený manifest = nič stiahnuté', () {
    expect(BibleAudioOffline.decodeManifest('nie json'), isEmpty);
    expect(BibleAudioOffline.decodeManifest('[]'), isEmpty);
  });

  test('kľúč knihy nezávisí od veľkosti písmen prekladu', () {
    expect(
      BibleAudioOffline.key('ssv', 'Mk'),
      BibleAudioOffline.key('SSV', 'Mk'),
    );
  });
}
