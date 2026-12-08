import 'package:flutter_test/flutter_test.dart';
import 'package:lectio_divina/widgets/share_image/share_image_sheet.dart';

void main() {
  test('uvádzacia veta pred dvojbodkou sa oddelí', () {
    final (intro, main) = splitIntro(
      'Kázal takto: Ide za mnou mocnejší ako ja; nie som hoden zohnúť sa.',
    );
    expect(intro, 'Kázal takto:');
    expect(main, startsWith('Ide za mnou'));
  });

  test('bez dvojbodky alebo s dlhým úvodom ostane text celý', () {
    expect(splitIntro('Blahoslavení chudobní duchom.').$1, isNull);
    expect(
      splitIntro('${'a' * 70}: zvyšok textu, ktorý je dosť dlhý').$1,
      isNull,
    );
  });

  test('úvod s koncom vety alebo krátky zvyšok sa neoddelí', () {
    expect(
      splitIntro('Pane. Ty vieš: všetko ti je známe, aj to skryté.').$1,
      isNull,
    );
    expect(splitIntro('Ježiš povedal: Poď.').$1, isNull);
  });
}
