import 'package:flutter/material.dart';

import '../../widgets/share_image/share_image_sheet.dart';

/// Náhľad verša ako obrázka (4:5) + zdieľanie PNG.
/// Od 11.3.1 cez spoločný [showShareImageSheet] — fotky z galérie + logo.
Future<void> showBibleVerseImageSheet(
  BuildContext context, {
  required String text,
  required String reference,
}) {
  return showShareImageSheet(
    context,
    text: text,
    reference: reference,
    quoted: true,
    filePrefix: 'lectio-biblia',
    shareText: '$reference\nlectio.one',
  );
}
