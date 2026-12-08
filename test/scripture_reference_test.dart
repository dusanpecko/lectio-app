import 'package:flutter_test/flutter_test.dart';
import 'package:lectio_divina/utils/scripture_reference.dart';

void main() {
  test('súradnice podľa jazyka', () {
    expect(ScriptureReference.format('Mk 3, 22-30', 'es'), 'Mc 3, 22-30');
    expect(ScriptureReference.format('Lk10,25-37', 'fr'), 'Lc 10, 25-37');
    expect(ScriptureReference.format('Jn3,31-36', 'pt-BR'), 'Jo 3, 31-36');
    expect(ScriptureReference.format('Mk 3, 22-30', 'en'), 'Mk 3:22-30');
    expect(ScriptureReference.format('Mk1,12-15', 'sk'), 'Mk 1, 12-15');
  });
}
