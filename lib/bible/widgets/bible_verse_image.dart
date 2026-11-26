import 'dart:io';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../shared/app_spacing.dart';
import '../../utils/app_logger.dart';
import '../../widgets/home_v2/home_v2_tokens.dart';

const _navy = Color(0xFF0A0E1A);
const _navy2 = Color(0xFF1B2140);
const _gold = Color(0xFFD4A853);
const _cream = Color(0xFFE8DCC8);

/// Náhľad verša ako obrázka (4:5, brandové farby) + zdieľanie PNG.
Future<void> showBibleVerseImageSheet(
  BuildContext context, {
  required String text,
  required String reference,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: HomeV2.card(context),
    shape: RoundedRectangleBorder(borderRadius: AppRadius.bottomSheet),
    builder: (_) => _VerseImageSheet(text: text, reference: reference),
  );
}

class _VerseImageSheet extends StatefulWidget {
  final String text;
  final String reference;
  const _VerseImageSheet({required this.text, required this.reference});

  @override
  State<_VerseImageSheet> createState() => _VerseImageSheetState();
}

class _VerseImageSheetState extends State<_VerseImageSheet> {
  final _boundary = GlobalKey();
  bool _busy = false;

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      final ro =
          _boundary.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (ro == null) return;
      // Výstup ~1080 px na šírku (Instagram 4:5 = 1080×1350).
      final ratio = 1080 / ro.size.width;
      final image = await ro.toImage(pixelRatio: ratio);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) return;
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/lectio-biblia-${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(bytes.buffer.asUint8List());
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text: '${widget.reference}\nlectio.one',
          sharePositionOrigin: box != null
              ? box.localToGlobal(Offset.zero) & box.size
              : null,
        ),
      );
    } catch (e) {
      appLogger.w('Bible image share: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxW = MediaQuery.of(context).size.width - 2 * AppSpacing.xl;
    final width = maxW.clamp(200.0, 420.0);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tr('bible_module.image_title'),
              style: HomeV2.serifTitle(context, size: 20),
            ),
            const SizedBox(height: AppSpacing.lg),
            RepaintBoundary(
              key: _boundary,
              child: SizedBox(
                width: width,
                height: width * 1.25,
                child: _VerseCard(
                  text: widget.text,
                  reference: widget.reference,
                  width: width,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: _busy ? null : _share,
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.ios_share_rounded),
              label: Text(tr('bible_module.share')),
            ),
          ],
        ),
      ),
    );
  }
}

class _VerseCard extends StatelessWidget {
  final String text;
  final String reference;
  final double width;
  const _VerseCard({
    required this.text,
    required this.reference,
    required this.width,
  });

  @override
  Widget build(BuildContext context) {
    // Dlhší úryvok → menšie písmo; extrémne dlhý sa skráti.
    final body = text.length > 700 ? '${text.substring(0, 690).trim()}…' : text;
    final len = body.length;
    final scale = width / 360;
    final size =
        (len < 120
            ? 26.0
            : len < 260
            ? 22.0
            : len < 450
            ? 18.0
            : 15.0) *
        scale;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_navy2, _navy],
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        28 * scale,
        28 * scale,
        28 * scale,
        22 * scale,
      ),
      child: Column(
        children: [
          _Cross(size: 22 * scale),
          Container(
            width: 40 * scale,
            height: 1,
            margin: EdgeInsets.only(top: 6 * scale),
            color: _gold.withValues(alpha: 0.6),
          ),
          Expanded(
            child: Center(
              child: Text(
                '„$body“',
                textAlign: TextAlign.center,
                style: GoogleFonts.cormorantGaramond(
                  fontSize: size,
                  height: 1.4,
                  fontStyle: FontStyle.italic,
                  fontWeight: FontWeight.w500,
                  color: _cream,
                ),
              ),
            ),
          ),
          Text(
            reference.toUpperCase(),
            textAlign: TextAlign.center,
            style: GoogleFonts.cormorantGaramond(
              fontSize: 14 * scale,
              letterSpacing: 2 * scale,
              fontWeight: FontWeight.w700,
              color: _gold,
            ),
          ),
          SizedBox(height: 14 * scale),
          Text(
            'lectio.one',
            style: GoogleFonts.playfairDisplay(
              fontSize: 11 * scale,
              letterSpacing: 1,
              color: _cream.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }
}

/// Jednoduchý latinský kríž (Material ikony kríž nemajú).
class _Cross extends StatelessWidget {
  final double size;
  const _Cross({required this.size});

  @override
  Widget build(BuildContext context) {
    final bar = size * 0.12;
    final color = _gold.withValues(alpha: 0.85);
    return SizedBox(
      width: size * 0.7,
      height: size,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Container(width: bar, height: size, color: color),
          Positioned(
            top: size * 0.28,
            child: Container(width: size * 0.7, height: bar, color: color),
          ),
        ],
      ),
    );
  }
}
