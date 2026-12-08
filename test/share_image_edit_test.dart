import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lectio_divina/widgets/share_image/share_image_sheet.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('úprava textu a uloženie nespadne', (tester) async {
    tester.view.physicalSize = const Size(1206, 2622);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: TextButton(
              onPressed: () =>
                  showShareImageSheet(ctx, text: 'Pane, buď so mnou a veď ma.'),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Nový text a skúška');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.check_rounded));
    await tester.pumpAndSettle();
    expect(find.textContaining('Nový text'), findsOneWidget);
  });

  for (final size in const [Size(750, 1334), Size(1206, 2622)]) {
    testWidgets('ladenie vzhľadu bez pretečenia ($size)', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = size.width > 1000 ? 3 : 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) => Scaffold(
              body: TextButton(
                onPressed: () => showShareImageSheet(
                  ctx,
                  text: 'Pane, buď so mnou a veď ma. ' * 6,
                  label: 'Actio',
                  reference: 'Mt 5, 1-12',
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      // Text na maximum, potom citácia na maximum
      await tester.drag(find.byType(Slider), const Offset(600, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('share_image.reference'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Slider), const Offset(600, 0));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
