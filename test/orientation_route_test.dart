import 'package:flutter_test/flutter_test.dart';
import 'package:lectio_divina/shared/app_orientation.dart';

// 11.3.1 (Dušan 7. 12.): na ležato len video Potuliek na celú obrazovku;
// deň Potuliek aj všetko ostatné na výšku.
void main() {
  test('na ležato len video Potuliek', () {
    expect(OrientationRouteObserver.wantsLandscape('/potulky/demo'), isFalse);
    expect(OrientationRouteObserver.wantsLandscape('/potulky/video'), isTrue);
  });

  test('ostatné obrazovky na výšku', () {
    for (final name in [
      '/lectio',
      '/donation/potulky',
      '/bible/reader',
      '/',
      null,
    ]) {
      expect(
        OrientationRouteObserver.wantsLandscape(name),
        isFalse,
        reason: '$name',
      );
    }
  });
}
