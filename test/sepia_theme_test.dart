import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lectio_divina/bible/bible_reader_settings.dart';
import 'package:lectio_divina/providers/theme_provider.dart';
import 'package:lectio_divina/shared/app_colors.dart';
import 'package:lectio_divina/shared/app_theme.dart';
import 'package:lectio_divina/widgets/home_v2/home_v2_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sépia sa uloží a po reštarte načíta ako svetlá téma', () async {
    SharedPreferences.setMockInitialValues({});
    final p = ThemeProvider();
    await p.initialize();
    await p.setAppearance(AppAppearance.sepia);
    expect(p.isSepia, isTrue);
    expect(p.themeMode, ThemeMode.light);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('themeMode'), 'sepia');

    final again = ThemeProvider();
    await again.initialize();
    expect(again.appearance, AppAppearance.sepia);

    await again.setAppearance(AppAppearance.dark);
    expect(again.isSepia, isFalse);
    expect(again.themeMode, ThemeMode.dark);
  });

  testWidgets('tokeny a Biblia v sépii', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.sepia,
      home: Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      }),
    ));
    expect(AppColors.isSepia(ctx), isTrue);
    expect(HomeV2.background(ctx), AppColors.sepiaBackground);
    expect(HomeV2.card(ctx), AppColors.sepiaCard);
    expect(HomeV2.textDark(ctx), AppColors.sepiaCardTitle);
    expect(BibleReaderSettings.instance.palette(ctx), same(BiblePalette.sepia));
  });

  testWidgets('Biblia: sépia zvolená len pre čítačku aj pri svetlej appke', (tester) async {
    SharedPreferences.setMockInitialValues({});
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      }),
    ));
    final s = BibleReaderSettings.instance;
    await tester.runAsync(() => s.setTheme(BibleReaderTheme.sepia));
    expect(s.palette(ctx), same(BiblePalette.sepia));
    await tester.runAsync(() => s.setTheme(BibleReaderTheme.system));
  });

  testWidgets('svetlá téma ostáva bez zmeny', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      }),
    ));
    expect(AppColors.isSepia(ctx), isFalse);
    expect(HomeV2.card(ctx), Colors.white);
    expect(BibleReaderSettings.instance.palette(ctx), same(BiblePalette.light));
  });
}
