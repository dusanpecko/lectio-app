import 'package:flutter_test/flutter_test.dart';
import 'package:lectio_divina/models/confession_mirror.dart';
import 'package:lectio_divina/models/confession_preparation.dart';

// 11.3.1: karta „Čo chcem vyznať“ v Sprievodcovi — zaškrtnuté otázky
// a poznámky po častiach, v poradí zrkadla.
void main() {
  const mirror = ConfessionMirror(
    id: 'm',
    shortcode: 'm',
    lang: 'sk',
    title: 'Zrkadlo',
    displayOrder: 0,
    sections: [
      ConfessionSection(
        id: 's1',
        sortOrder: 1,
        title: 'Boh',
        questions: [
          ConfessionQuestion(id: 'q1', sortOrder: 1, text: 'Modlil som sa? '),
          ConfessionQuestion(
            id: 'q2',
            sortOrder: 2,
            text: 'Bol som v nedeľu na omši?',
          ),
        ],
      ),
      ConfessionSection(
        id: 's2',
        sortOrder: 2,
        title: 'Blížny',
        questions: [
          ConfessionQuestion(id: 'q3', sortOrder: 1, text: 'Ohováral som?'),
        ],
      ),
      ConfessionSection(id: 's3', sortOrder: 3, title: 'Ja', questions: []),
    ],
  );

  test('zaškrtnuté po častiach, v poradí zrkadla, s poznámkou', () {
    final p = confessionPreparation(
      mirror,
      {'q3', 'q1'},
      {'s3': '  netrpezlivosť doma  '},
    );
    expect(p.map((x) => x.title), ['Boh', 'Blížny', 'Ja']);
    expect(p[0].items, ['Modlil som sa?']);
    expect(p[1].items, ['Ohováral som?']);
    expect(p[2].items, isEmpty);
    expect(p[2].note, 'netrpezlivosť doma');
  });

  test('nič zaškrtnuté ani poznačené → prázdne', () {
    expect(confessionPreparation(mirror, {}, {'s1': '   '}), isEmpty);
  });

  test('neexistujúce id (iné zrkadlo) sa ignoruje', () {
    expect(confessionPreparation(mirror, {'x'}, {'zz': 'text'}), isEmpty);
  });
}
