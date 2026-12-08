import 'package:flutter_test/flutter_test.dart';
import 'package:lectio_divina/widgets/share_image/share_image_sheet.dart';

void main() {
  const nb = ' ';
  String f(String s) => keepSingleLettersWithNext(s);

  test('jednopísmenové slovo sa viaže s nasledujúcim', () {
    expect(f('Pane, buď so mnou a veď ma'), 'Pane, buď so mnou a${nb}veď ma');
  });
  test('reťaz „a v dome“', () {
    expect(f('prišiel a v dome zostal'), 'prišiel a${nb}v${nb}dome zostal');
  });
  test('na začiatku, po úvodzovke a zátvorke', () {
    expect(f('V tom čase'), 'V${nb}tom čase');
    expect(f('„A on povedal“'), '„A${nb}on povedal“');
    expect(f('(k nim)'), '(k${nb}nim)');
  });
  test('dvojpísmenové slová a koniec textu sa nemenia', () {
    expect(f('na ceste do mesta'), 'na ceste do mesta');
    expect(f('pôjdem s'), 'pôjdem s');
  });
  test('cudzie jazyky (y, à)', () {
    expect(f('pan y vino'), 'pan y${nb}vino');
    expect(f('va à Jérusalem'), 'va à${nb}Jérusalem');
  });
}
