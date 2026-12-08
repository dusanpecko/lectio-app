import 'confession_mirror.dart';

/// Jedna časť prípravy pre kartu „Čo chcem vyznať“ v Sprievodcovi.
typedef PreparationPart = ({String title, List<String> items, String? note});

/// Zaškrtnuté otázky + poznámky zo spovedného zrkadla, po častiach v poradí
/// zrkadla (11.3.1). Človek ich má pred kňazom na jednej karte a nemusí
/// prepínať strany. Časti bez zaškrtnutia aj poznámky sa vynechajú.
/// Počíta sa len v pamäti z odomknutého trezoru — nič neopúšťa zariadenie.
List<PreparationPart> confessionPreparation(
  ConfessionMirror mirror,
  Set<String> checked,
  Map<String, String> notes,
) {
  final out = <PreparationPart>[];
  for (final s in mirror.sections) {
    final items = [
      for (final q in s.questions)
        if (checked.contains(q.id)) q.text.trim(),
    ];
    final note = notes[s.id]?.trim();
    if (items.isEmpty && (note == null || note.isEmpty)) continue;
    out.add((title: s.title, items: items, note: (note == null || note.isEmpty) ? null : note));
  }
  return out;
}
