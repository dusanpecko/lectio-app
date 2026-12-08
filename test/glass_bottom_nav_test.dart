import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lectio_divina/widgets/home_v2/glass_bottom_nav.dart';

// Audit F11 (29. 11. 2026): na 320 px päť položiek pretieklo (RenderFlex
// overflowed ~122 px). Teraz sa delia o šírku — na žiadnej šírke nič nepretečie.
void main() {
  for (final width in [320.0, 360.0, 390.0]) {
    for (final items in [GlassBottomNav.items, GlassBottomNav.itemsWithBible]) {
      testWidgets('šírka $width px, ${items[1].labelKey}', (tester) async {
        tester.view.physicalSize = Size(width * 3, 800 * 3);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              bottomNavigationBar: GlassBottomNav(
                currentIndex: 1,
                onTap: (_) {},
                navItems: items,
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(Icon), findsNWidgets(5));
      });
    }
  }
}
