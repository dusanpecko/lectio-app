import 'package:flutter_test/flutter_test.dart';
import 'package:lectio_divina/bible/bible_models.dart';
import 'package:lectio_divina/bible/bible_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 8. 12. 2026 (podnet používateľky): „Naposledy čítané a počúvané“ —
// jedna položka na knihu, najviac 5, najnovšia prvá.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final repo = BibleRepository.instance;
  List<String> books() => [
    for (final p in repo.recentPlaces) '${p.book} ${p.chapter}',
  ];

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    for (final p in [...repo.recentPlaces]) {
      await repo.removeRecent(p);
    }
  });

  test('jedna položka na knihu, posledná kapitola, najnovšia prvá', () async {
    await repo.saveLastPlace(const BiblePlace('SSV', 'Gn', 24));
    await repo.saveLastPlace(const BiblePlace('SSV', 'Mt', 5));
    await repo.saveLastPlace(const BiblePlace('SSV', 'Gn', 25));
    expect(books(), ['Gn 25', 'Mt 5']);
    expect(repo.lastPlace?.chapter, 25);
  });

  test('najviac 5 kníh', () async {
    for (final b in ['Gn', 'Ex', 'Ž', 'Mt', 'Mk', 'Lk']) {
      await repo.saveLastPlace(BiblePlace('SSV', b, 1));
    }
    expect(books(), ['Lk 1', 'Mk 1', 'Mt 1', 'Ž 1', 'Ex 1']);
  });

  test('✕ odstráni knihu; po prvej nastúpi ďalšia', () async {
    await repo.saveLastPlace(const BiblePlace('SSV', 'Gn', 24));
    await repo.saveLastPlace(const BiblePlace('SSV', 'Mt', 5));
    await repo.clearLastPlace(); // karta „Pokračovať“ = Mt
    expect(books(), ['Gn 24']);
    expect(repo.lastPlace?.book, 'Gn');
    await repo.removeRecent(const BiblePlace('SSV', 'Gn', 24));
    expect(repo.recentPlaces, isEmpty);
    expect(repo.lastPlace, isNull);
  });

  test('uloží sa do preferencií', () async {
    await repo.saveLastPlace(const BiblePlace('SSV', 'Jn', 3));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('bible.recent'), ['SSV|Jn|3']);
  });
}
