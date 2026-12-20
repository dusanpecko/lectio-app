import 'package:flutter_test/flutter_test.dart';
import 'package:lectio_divina/services/app_activity_service.dart';
import 'package:lectio_divina/widgets/home_v2/follow_us_card.dart';

void main() {
  group('AppActivityService.isNewOpen (11.4.1)', () {
    final now = DateTime(2027, 1, 10, 8, 0);

    test('štart appky je otvorenie', () {
      expect(
        AppActivityService.isNewOpen(
          countedThisProcess: false,
          backgroundAt: null,
          now: now,
        ),
        isTrue,
      );
    });

    test('krátke odskočenie (Facebook z karty, zdieľanie) nie je otvorenie', () {
      expect(
        AppActivityService.isNewOpen(
          countedThisProcess: true,
          backgroundAt: now.subtract(const Duration(minutes: 5)),
          now: now,
        ),
        isFalse,
      );
    });

    test('návrat po 30 min na pozadí je otvorenie', () {
      expect(
        AppActivityService.isNewOpen(
          countedThisProcess: true,
          backgroundAt: now.subtract(AppActivityService.sessionGap),
          now: now,
        ),
        isTrue,
      );
    });

    test('opakované resumed bez pozadia sa neráta', () {
      expect(
        AppActivityService.isNewOpen(
          countedThisProcess: true,
          backgroundAt: null,
          now: now,
        ),
        isFalse,
      );
    });
  });

  group('FollowCardRule (Dušan 20. 12. 2026)', () {
    bool show({
      int days = 5,
      int opens = 40,
      bool followed = false,
      int closed = 0,
      int closedAt = 0,
    }) =>
        FollowCardRule.shouldShow(
          activeDays: days,
          opens: opens,
          followed: followed,
          closedTimes: closed,
          closedAtOpens: closedAt,
        );

    test('až od 3. dňa používania', () {
      expect(show(days: 2), isFalse);
      expect(show(days: 3), isTrue);
    });

    test('po ťuknutí na kartu už nikdy', () {
      expect(show(followed: true), isFalse);
    });

    test('po 1. krížiku sa vráti po 10 otvoreniach', () {
      expect(show(closed: 1, closedAt: 40, opens: 49), isFalse);
      expect(show(closed: 1, closedAt: 40, opens: 50), isTrue);
    });

    test('po 2. krížiku znova po 10 otvoreniach', () {
      expect(show(closed: 2, closedAt: 50, opens: 59), isFalse);
      expect(show(closed: 2, closedAt: 50, opens: 60), isTrue);
    });

    test('po 3. krížiku už vôbec', () {
      expect(show(closed: 3, closedAt: 60, opens: 500), isFalse);
    });
  });
}
