/// Textové pomôcky Biblie: normalizácia pre hľadanie a čítanie súradníc.
library;

const _diacritics = {
  'á': 'a',
  'ä': 'a',
  'à': 'a',
  'â': 'a',
  'č': 'c',
  'ç': 'c',
  'ď': 'd',
  'é': 'e',
  'ě': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'í': 'i',
  'î': 'i',
  'ï': 'i',
  'ĺ': 'l',
  'ľ': 'l',
  'ň': 'n',
  'ó': 'o',
  'ô': 'o',
  'ö': 'o',
  'ő': 'o',
  'ŕ': 'r',
  'ř': 'r',
  'š': 's',
  'ť': 't',
  'ú': 'u',
  'ů': 'u',
  'ü': 'u',
  'ű': 'u',
  'ý': 'y',
  'ž': 'z',
};

final Map<int, int> _diaRunes = {
  for (final e in _diacritics.entries)
    e.key.codeUnitAt(0): e.value.codeUnitAt(0),
};

/// Typografické znaky nad ASCII, ktoré nie sú písmená (úvodzovky, pomlčky…).
const _punct = {
  0x201C,
  0x201D,
  0x201E,
  0x2018,
  0x2019,
  0x201A,
  0x2013,
  0x2014,
  0x2026,
  0x00AB,
  0x00BB,
  0x00A0,
  0x2039,
  0x203A,
  0x00B7,
};

/// Malé písmená bez diakritiky a interpunkcie — „Ježiš“ == „jezis“.
/// Beží nad ~35 tis. veršami pri načítaní balíka → bez regexov.
String normalizeForSearch(String s) {
  final lower = s.toLowerCase();
  final out = List<int>.filled(lower.length, 32);
  var i = 0;
  for (final r in lower.codeUnits) {
    final mapped = _diaRunes[r];
    if (mapped != null) {
      out[i] = mapped;
    } else if ((r >= 97 && r <= 122) || (r >= 48 && r <= 57)) {
      out[i] = r;
    } else if (r > 127 && !_punct.contains(r)) {
      out[i] = r;
    }
    i++;
  }
  return String.fromCharCodes(out);
}

/// Súradnica z lectio („Lk 21, 5-11“, „Mt 5, 1-12a“, „Jn 10, 1-10. 14“) —
/// kniha, kapitola a verše v rámci tejto kapitoly.
class BibleRef {
  final String book;
  final int chapter;
  final Set<int> verses;
  const BibleRef(this.book, this.chapter, this.verses);

  static BibleRef? parse(String? raw) {
    final s = (raw ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
    final m = RegExp(
      r'^([1-3]?\s?\p{L}+)\s*(\d+)\s*(?:[,:]\s*(.*))?$',
      unicode: true,
    ).firstMatch(s);
    if (m == null) return null;
    final book = m.group(1)!.replaceAll(' ', '');
    final chapter = int.parse(m.group(2)!);
    final verses = <int>{};
    final rest = m.group(3) ?? '';
    // Úseky oddelené bodkou/bodkočiarkou/čiarkou; rozsah „5-11“ alebo „5–11“.
    for (final part in rest.split(RegExp(r'[.;,]'))) {
      final r = RegExp(
        r'(\d+)[a-z]?\s*(?:[-–]\s*(\d+)[a-z]?)?',
      ).firstMatch(part.trim());
      if (r == null) continue;
      final a = int.parse(r.group(1)!);
      final b = r.group(2) != null ? int.parse(r.group(2)!) : a;
      // „41 - 20, 2“ (Lk 19, 41 - 20, 2): rozsah do ďalšej kapitoly →
      // v tejto kapitole od verša a do konca (najdlhšia má 176 veršov),
      // zvyšok patrí ďalšej kapitole.
      if (b < a) {
        for (var v = a; v <= 176; v++) {
          verses.add(v);
        }
        break;
      }
      if (b - a > 200) continue;
      for (var v = a; v <= b; v++) {
        verses.add(v);
      }
      // Rozsah cez kapitolu („19 - 21, 2“) — ďalšie časti patria inej kapitole.
      if (part.contains(':')) break;
    }
    return BibleRef(book, chapter, verses);
  }
}
