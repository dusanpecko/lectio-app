import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:lectio_divina/services/media_player_bus.dart';

// 11.3.1 (7. 12. 2026): iPhone ukazoval ⏸, ale nehral (mŕtvy proxy just_audio
// po dlhom pozadí). Strážca prepne na priamy stream len pri skutočnom zaseknutí.
void main() {
  bool stalled(bool playing, ProcessingState st, int fromMs, int nowMs) =>
      MediaPlayerBus.isStalledForTest(
        playing: playing,
        state: st,
        from: Duration(milliseconds: fromMs),
        now: Duration(milliseconds: nowMs),
      );

  test('hrá, načítava a pozícia stojí → zaseknuté', () {
    expect(stalled(true, ProcessingState.loading, 0, 0), isTrue);
    expect(stalled(true, ProcessingState.buffering, 12000, 12200), isTrue);
  });

  test('pozícia ide → nie je zaseknuté', () {
    expect(stalled(true, ProcessingState.ready, 0, 7800), isFalse);
    expect(stalled(true, ProcessingState.buffering, 0, 3000), isFalse);
  });

  test('pauza alebo dohrané → strážca nezasahuje', () {
    expect(stalled(false, ProcessingState.loading, 0, 0), isFalse);
    expect(stalled(true, ProcessingState.completed, 0, 0), isFalse);
  });
}
