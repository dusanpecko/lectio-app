import 'package:flutter_test/flutter_test.dart';
import 'package:lectio_divina/services/hero_image_service.dart';

// 11.3.1: obrázky úvodu zo servera podľa obdobia; pokazená odpoveď či
// uložený zoznam nesmú appku zhodiť — vtedy idú vstavané obrázky.
void main() {
  test('odpoveď servera → len platné URL', () {
    const body =
        '{"season":"advent","images":[{"url":"https://x.sk/a.webp"},{"url":"cached"},{"id":3},{"url":"https://x.sk/b.webp"}]}';
    expect(HeroImageService.parseResponse(body), [
      'https://x.sk/a.webp',
      'https://x.sk/b.webp',
    ]);
  });

  test('prázdna sada → prázdny zoznam (vstavané obrázky)', () {
    expect(
      HeroImageService.parseResponse('{"season":"ordinary","images":[]}'),
      isEmpty,
    );
  });

  test('uložený zoznam — pokazený alebo chýbajúci = prázdny', () {
    expect(HeroImageService.decodeList(null), isEmpty);
    expect(HeroImageService.decodeList('nie json'), isEmpty);
    expect(HeroImageService.decodeList('["https://x.sk/a.webp"]'), [
      'https://x.sk/a.webp',
    ]);
  });
}
