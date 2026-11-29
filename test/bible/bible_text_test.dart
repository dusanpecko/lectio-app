import 'package:flutter_test/flutter_test.dart';
import 'package:lectio_divina/bible/bible_models.dart';
import 'package:lectio_divina/bible/bible_text.dart';

void main() {
  group('normalizeForSearch', () {
    test('ignoruje diakritiku a veľkosť písmen', () {
      expect(normalizeForSearch('Ježiš'), 'jezis');
      expect(normalizeForSearch('ĽÚŤOSŤ'), 'lutost');
    });
    test('interpunkcia → medzera, dĺžka sa nemení', () {
      const s = '„Ja som dobrý pastier.“';
      final n = normalizeForSearch(s);
      expect(n.length, s.length);
      expect(n.contains('dobry pastier'), isTrue);
    });
  });

  group('BibleRef.parse', () {
    test('jednoduchý rozsah', () {
      final r = BibleRef.parse('Lk 21, 5-11')!;
      expect(r.book, 'Lk');
      expect(r.chapter, 21);
      expect(r.verses, {5, 6, 7, 8, 9, 10, 11});
    });
    test('písmená pri veršoch a viac úsekov', () {
      final r = BibleRef.parse('Mt 5, 1-3a. 7')!;
      expect(r.verses, {1, 2, 3, 7});
    });
    test('číslovaná kniha s medzerou', () {
      final r = BibleRef.parse('1 Kor 13, 4-7')!;
      expect(r.book, '1Kor');
      expect(r.chapter, 13);
    });
    test('pomlčka – a viac medzier', () {
      final r = BibleRef.parse('Jn  10 ,  1–3')!;
      expect(r.verses, {1, 2, 3});
    });
    test('rozsah do ďalšej kapitoly', () {
      final r = BibleRef.parse('Lk 19, 41 - 20, 2')!;
      expect(r.chapter, 19);
      expect(r.verses.contains(41), isTrue);
      expect(r.verses.contains(48), isTrue);
      expect(r.verses.contains(2), isFalse);
    });
    test('neplatný vstup', () {
      expect(BibleRef.parse(''), isNull);
      expect(BibleRef.parse(null), isNull);
      expect(BibleRef.parse('Lectio'), isNull);
    });
  });

  group('formatBibleRef', () {
    test('súvislé a prerušené verše', () {
      expect(formatBibleRef('Ján', 10, [3, 1, 2, 7]), 'Ján 10, 1-3. 7');
      expect(formatBibleRef('Ján', 10, [5]), 'Ján 10, 5');
      expect(formatBibleRef('Sirachovec', 0, [1]), 'Sirachovec Prológ, 1');
    });
  });
}
