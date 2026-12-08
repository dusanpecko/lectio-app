import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/umami_analytics_service.dart';
import '../../shared/app_spacing.dart';
import '../../utils/app_logger.dart';
import '../home_v2/home_v2_tokens.dart';

// Zdieľací obrázok 4:5 (Instagram 1080×1350) — 11.3.1.
// Pozadie: tímové fotky z /admin/creator-gallery (tag „zdielanie“, cez
// /api/public/share-backgrounds) alebo brandový prechod. Biely text, logo
// lectio.one vľavo dole — rovnaký štýl ako príspevky na FB/IG.
// Autor fotky sa na obrázok nepíše (tímové fotky, dohodnuté 6. 12. 2026).

const _navy = Color(0xFF0A0E1A);
const _navy2 = Color(0xFF1B2140);
const _gold = Color(0xFFD4A853);
const _cream = Color(0xFFE8DCC8);
const _logoAsset = 'assets/icon/share_logo_w.png';

/// Typografia: jednopísmenové slová (a, i, k, o, s, v, z, u; aj „y“, „à“…)
/// nesmú ostať na konci riadku → medzera za nimi je nezalomiteľná (U+00A0).
/// Lookbehind, aby fungovali aj reťaze „a v dome“.
final _singleLetterWord = RegExp(
  r'(?<=^|[\s(\[„“"‚‘»«\u00A0])([\p{L}\d])[ \t]+(?=\S)',
  unicode: true,
);

String keepSingleLettersWithNext(String text) =>
    text.replaceAllMapped(_singleLetterWord, (m) => '${m[1]}\u00A0');

/// Štýl obrázka (11.3.1): tmavý = biely text na stmavenej fotke,
/// panel = svetlý matný panel s rámikom, fotka ostáva svetlá (Dušan 7. 12.).
enum ShareImageStyle { dark, panel }

/// Uvádzacia veta pred dvojbodkou („Kázal takto: …“) sa v štýle panel píše
/// zvlášť tenkou kurzívou. Len krátky úvod a len ak po ňom ostane citát.
(String?, String) splitIntro(String text) {
  final t = text.trim();
  final i = t.indexOf(':');
  if (i <= 0 || i > 60) return (null, t);
  final intro = t.substring(0, i + 1).trim();
  final main = t.substring(i + 1).trim();
  if (main.length < 20 || intro.contains(RegExp(r'[.!?]'))) return (null, t);
  return (intro, main);
}

class ShareBackground {
  final String url;
  final String thumbUrl;
  const ShareBackground(this.url, this.thumbUrl);
}

/// Zoznam pozadí — raz za beh appky (pri chybe skúsi nabudúce znova).
class ShareBackgroundService {
  ShareBackgroundService._();
  static List<ShareBackground>? _cache;

  static Future<List<ShareBackground>> load() async {
    if (_cache != null) return _cache!;
    try {
      final base =
          dotenv.env['NEXT_PUBLIC_BACKEND_URL'] ?? 'https://www.lectio.one';
      final res = await http
          .get(Uri.parse('$base/api/public/share-backgrounds'))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return const [];
      final list = (jsonDecode(res.body)['images'] as List? ?? [])
          .whereType<Map>()
          .where((m) => m['url'] is String)
          .map(
            (m) => ShareBackground(
              m['url'] as String,
              (m['thumb_url'] as String?) ?? m['url'] as String,
            ),
          )
          .toList();
      _cache = list;
      return list;
    } catch (e) {
      appLogger.w('Share backgrounds: $e');
      return const [];
    }
  }
}

/// Náhľad + výber pozadia + zdieľanie PNG.
///
/// [label] = malý nadpis nad textom (napr. „PROSBA“), [reference] = riadok pod
/// textom (súradnice), [quoted] = text v úvodzovkách (Písmo).
Future<void> showShareImageSheet(
  BuildContext context, {
  required String text,
  String? label,
  String? reference,
  bool quoted = false,
  String filePrefix = 'lectio',
  String? shareText,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: HomeV2.card(context),
    shape: RoundedRectangleBorder(borderRadius: AppRadius.bottomSheet),
    builder: (_) => _ShareImageSheet(
      text: text,
      label: label,
      reference: reference,
      quoted: quoted,
      filePrefix: filePrefix,
      shareText: shareText,
    ),
  );
}

enum _Adjust { overlay, text, reference }

class _ShareImageSheet extends StatefulWidget {
  final String text;
  final String? label;
  final String? reference;
  final bool quoted;
  final String filePrefix;
  final String? shareText;
  const _ShareImageSheet({
    required this.text,
    required this.label,
    required this.reference,
    required this.quoted,
    required this.filePrefix,
    required this.shareText,
  });

  @override
  State<_ShareImageSheet> createState() => _ShareImageSheetState();
}

class _ShareImageSheetState extends State<_ShareImageSheet> {
  final _boundary = GlobalKey();
  List<ShareBackground> _bgs = const [];

  /// -1 = brandový prechod, -2 = vlastná fotka, inak index v [_bgs].
  int _selected = -1;

  /// Vlastná fotka z galérie telefónu (11.3.1) — ostáva len v zariadení,
  /// nikam sa nenahráva.
  File? _own;

  Future<void> _pickOwn() async {
    try {
      final x = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 2160,
        maxHeight: 2700,
        imageQuality: 92,
      );
      if (x == null || !mounted) return;
      final file = File(x.path);
      setState(() {
        _own = file;
        _selected = -2;
        _ready = false;
      });
      await precacheImage(FileImage(file), context);
    } catch (e) {
      appLogger.w('Share own photo: $e');
    }
    if (mounted && _selected == -2) setState(() => _ready = true);
  }

  /// Fotka vybraného pozadia je dekódovaná → dá sa zachytiť.
  bool _ready = true;
  bool _busy = false;

  /// Text na obrázku — človek si ho môže pred zdieľaním upraviť/skrátiť.
  late String _text = widget.text;

  /// Ladenie vzhľadu (11.3.1): čo práve posuvník mení + hodnoty.
  _Adjust _adjust = _Adjust.text;
  double _overlay = 0.5;
  double _textScale = 1;
  double _refScale = 1;

  /// Štýl — pamätá sa posledný zvolený.
  ShareImageStyle _style = ShareImageStyle.dark;
  static const _stylePref = 'share_image_style';

  Future<void> _loadStyle() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString(_stylePref);
    final st = ShareImageStyle.values.where((v) => v.name == name).firstOrNull;
    if (st != null && mounted) setState(() => _style = st);
  }

  void _setStyle(ShareImageStyle st) {
    HapticFeedback.selectionClick();
    setState(() => _style = st);
    SharedPreferences.getInstance().then(
      (p) => p.setString(_stylePref, st.name),
    );
  }

  Future<void> _editText() async {
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: HomeV2.card(context),
      shape: RoundedRectangleBorder(borderRadius: AppRadius.bottomSheet),
      builder: (_) => _EditTextSheet(current: _text, original: widget.text),
    );
    if (!mounted || result == null) return;
    final t = result.trim();
    setState(() => _text = t.isEmpty ? widget.text : t);
  }

  @override
  void initState() {
    super.initState();
    _loadStyle();
    ShareBackgroundService.load().then((list) {
      if (!mounted || list.isEmpty) return;
      setState(() => _bgs = list);
      // Predvolene náhodná fotka — každé zdieľanie trochu iné.
      _select(Random().nextInt(list.length));
    });
  }

  Future<void> _select(int i) async {
    HapticFeedback.selectionClick();
    setState(() {
      _selected = i;
      _ready = i < 0;
    });
    if (i == -2) {
      if (_own != null) {
        await precacheImage(FileImage(_own!), context);
        if (mounted && _selected == -2) setState(() => _ready = true);
      }
      return;
    }
    if (i < 0) return;
    try {
      await precacheImage(CachedNetworkImageProvider(_bgs[i].url), context);
    } catch (e) {
      appLogger.w('Share background load: $e');
    }
    if (mounted && _selected == i) setState(() => _ready = true);
  }

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      // Počkať na dokreslenie (fotka práve dekódovaná).
      await WidgetsBinding.instance.endOfFrame;
      final ro =
          _boundary.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (ro == null) return;
      final ratio = 1080 / ro.size.width;
      final image = await ro.toImage(pixelRatio: ratio);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) return;
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/${widget.filePrefix}-${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(bytes.buffer.asUint8List());
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      final result = await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text: widget.shareText ?? 'lectio.one',
          sharePositionOrigin: box != null
              ? box.localToGlobal(Offset.zero) & box.size
              : null,
        ),
      );
      // Umami: čo ľudia zdieľajú a s akým pozadím (11.3.1). Málo vlastností —
      // Umami účtuje každú ako ďalšiu udalosť.
      UmamiAnalyticsService().trackEvent(
        'share_image',
        eventData: {
          'source': widget.filePrefix.replaceFirst('lectio-', ''),
          'bg': _selected == -2
              ? 'own'
              : _selected == -1
              ? 'gradient'
              : 'gallery',
          'edited': _text != widget.text,
          'style': _style.name,
          'result': result.status.name,
        },
      );
    } catch (e) {
      appLogger.w('Share image: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Prepínače Prekrytie / Text / Citácia + jeden posuvník pre zvolenú vec.
  Widget _buildAdjust(bool photo) {
    final options = <_Adjust>[
      if (photo) _Adjust.overlay,
      _Adjust.text,
      if ((widget.reference ?? '').isNotEmpty) _Adjust.reference,
    ];
    final current = options.contains(_adjust) ? _adjust : _Adjust.text;
    final (value, min, max, def) = switch (current) {
      _Adjust.overlay => (_overlay, 0.0, 1.0, 0.5),
      _Adjust.text => (_textScale, 0.7, 1.5, 1.0),
      _Adjust.reference => (_refScale, 0.7, 1.8, 1.0),
    };
    void set(double v) => setState(() {
      switch (current) {
        case _Adjust.overlay:
          _overlay = v;
        case _Adjust.text:
          _textScale = v;
        case _Adjust.reference:
          _refScale = v;
      }
    });
    final muted = HomeV2.textMuted(context);
    return Column(
      children: [
        SegmentedButton<_Adjust>(
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
            selectedBackgroundColor: HomeV2.primary,
            selectedForegroundColor: Colors.white,
            foregroundColor: HomeV2.textDark(context),
            visualDensity: VisualDensity.compact,
            textStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          segments: [
            for (final o in options)
              ButtonSegment(
                value: o,
                label: Text(
                  tr(
                    o == _Adjust.overlay && _style == ShareImageStyle.panel
                        ? 'share_image.panel'
                        : 'share_image.${o.name}',
                  ),
                ),
              ),
          ],
          selected: {current},
          onSelectionChanged: (s) {
            HapticFeedback.selectionClick();
            setState(() => _adjust = s.first);
          },
        ),
        Row(
          children: [
            Icon(Icons.remove_rounded, size: 18, color: muted),
            Expanded(
              child: Slider(
                value: value.clamp(min, max),
                min: min,
                max: max,
                activeColor: HomeV2.primary,
                onChanged: set,
              ),
            ),
            Icon(Icons.add_rounded, size: 18, color: muted),
            IconButton(
              tooltip: tr('share_image.reset'),
              visualDensity: VisualDensity.compact,
              onPressed: value == def ? null : () => set(def),
              icon: const Icon(Icons.restart_alt_rounded, size: 20),
              color: HomeV2.primary,
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    // Náhľad + výber + tlačidlo sa musia zmestiť aj na malý telefón.
    final maxW = mq.size.width - 2 * AppSpacing.xl;
    final maxH = mq.size.height * 0.46;
    final width = min(maxW, maxH / 1.25).clamp(200.0, 420.0);
    final bg = _selected >= 0 && _selected < _bgs.length
        ? _bgs[_selected]
        : null;
    return SafeArea(
      // Malé telefóny (SE): panel sa dá posunúť, nič sa neodreže.
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tr('share_image.title'),
              style: HomeV2.serifTitle(context, size: 20),
            ),
            const SizedBox(height: AppSpacing.lg),
            Stack(
              alignment: Alignment.center,
              children: [
                RepaintBoundary(
                  key: _boundary,
                  child: SizedBox(
                    width: width,
                    height: width * 1.25,
                    child: ShareImageCard(
                      text: _text,
                      label: widget.label,
                      reference: widget.reference,
                      quoted: widget.quoted,
                      backgroundUrl: bg?.url,
                      backgroundFile: _selected == -2 ? _own : null,
                      width: width,
                      overlay: _overlay,
                      textScale: _textScale,
                      referenceScale: _refScale,
                      style: _style,
                    ),
                  ),
                ),
                if (!_ready)
                  const CircularProgressIndicator(color: Colors.white),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: width,
              child: SegmentedButton<ShareImageStyle>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: HomeV2.primary,
                  selectedForegroundColor: Colors.white,
                  foregroundColor: HomeV2.textDark(context),
                  visualDensity: VisualDensity.compact,
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                segments: [
                  ButtonSegment(
                    value: ShareImageStyle.dark,
                    label: Text(tr('share_image.style_dark')),
                  ),
                  ButtonSegment(
                    value: ShareImageStyle.panel,
                    label: Text(tr('share_image.style_panel')),
                  ),
                ],
                selected: {_style},
                onSelectionChanged: (st) => _setStyle(st.first),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 64,
              width: width,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _Thumb(
                    label: tr('share_image.own_photo'),
                    selected: false,
                    onTap: _pickOwn,
                    child: ColoredBox(
                      color: HomeV2.primary.withValues(alpha: 0.12),
                      child: Icon(
                        Icons.add_photo_alternate_outlined,
                        color: HomeV2.primary,
                      ),
                    ),
                  ),
                  if (_own != null)
                    _Thumb(
                      label: tr('share_image.own_photo'),
                      selected: _selected == -2,
                      onTap: () => _select(-2),
                      child: Image.file(
                        _own!,
                        fit: BoxFit.cover,
                        cacheWidth: 160,
                      ),
                    ),
                  for (var i = 0; i < _bgs.length; i++)
                    _Thumb(
                      label: tr('share_image.photo'),
                      selected: _selected == i,
                      onTap: () => _select(i),
                      child: CachedNetworkImage(
                        imageUrl: _bgs[i].thumbUrl,
                        fit: BoxFit.cover,
                        memCacheWidth: 160,
                        placeholder: (_, _) => ColoredBox(
                          color: HomeV2.primary.withValues(alpha: 0.15),
                        ),
                        errorWidget: (_, _, _) => ColoredBox(
                          color: HomeV2.primary.withValues(alpha: 0.15),
                        ),
                      ),
                    ),
                  // posledná dlaždica = brandový prechod bez fotky
                  _Thumb(
                    label: tr('share_image.no_photo'),
                    selected: _selected == -1,
                    onTap: () => _select(-1),
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [_navy2, _navy],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              width: width,
              child: _buildAdjust(
                bg != null || (_selected == -2 && _own != null),
              ),
            ),
            TextButton.icon(
              onPressed: _busy ? null : _editText,
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: Text(tr('share_image.edit')),
            ),
            const SizedBox(height: AppSpacing.sm),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: _busy || !_ready ? null : _share,
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.ios_share_rounded),
              label: Text(tr('share_image.share')),
            ),
          ],
        ),
      ),
    );
  }
}

/// Úprava textu na obrázku — rovnaký štýl ako editor kroku v lectiu.
class _EditTextSheet extends StatefulWidget {
  final String current;
  final String original;
  const _EditTextSheet({required this.current, required this.original});

  @override
  State<_EditTextSheet> createState() => _EditTextSheetState();
}

class _EditTextSheetState extends State<_EditTextSheet> {
  static const _max = 700;
  late final _controller = TextEditingController(text: widget.current);

  bool _closing = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Najprv zavrieť klávesnicu, až potom panel — zatváranie panelu počas
  /// animácie klávesnice zhadzovalo appku (`_dependents.isEmpty`, 6. 12.).
  Future<void> _close([String? value]) async {
    if (_closing) return;
    _closing = true;
    FocusManager.instance.primaryFocus?.unfocus();
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (mounted) Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final muted = HomeV2.textMuted(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.lg,
          AppSpacing.xl,
          bottom + AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    tr('share_image.edit'),
                    style: HomeV2.serifTitle(context, size: 20),
                  ),
                ),
                IconButton(
                  onPressed: () => _close(),
                  icon: Icon(Icons.close_rounded, color: muted),
                  tooltip: tr('cancel'),
                ),
              ],
            ),
            Text(
              tr('share_image.edit_hint'),
              style: TextStyle(fontSize: 13, height: 1.4, color: muted),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _controller,
              autofocus: true,
              minLines: 5,
              maxLines: 10,
              maxLength: _max,
              textCapitalization: TextCapitalization.sentences,
              style: TextStyle(
                fontSize: 16,
                height: 1.5,
                color: HomeV2.textDark(context),
              ),
              decoration: InputDecoration(
                filled: true,
                fillColor: HomeV2.background(context),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.all(AppSpacing.md),
                counterStyle: TextStyle(fontSize: 11, color: muted),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Flexible(
                  child: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _controller,
                    builder: (_, v, _) => v.text == widget.original
                        ? const SizedBox.shrink()
                        : TextButton(
                            onPressed: () => _controller.text = widget.original,
                            style: TextButton.styleFrom(
                              foregroundColor: HomeV2.primary,
                            ),
                            child: Text(
                              tr('share_image.restore'),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                FilledButton.icon(
                  onPressed: () => _close(_controller.text),
                  style: FilledButton.styleFrom(
                    backgroundColor: HomeV2.primary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xl,
                      vertical: AppSpacing.md,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                  ),
                  icon: const Icon(Icons.check_rounded, color: Colors.white),
                  label: Text(
                    tr('share_image.apply'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  const _Thumb({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: HomeV2.anim,
            width: 51,
            height: 64,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected ? HomeV2.primary : Colors.transparent,
                width: 2.5,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox.expand(child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// Samotný obrázok (4:5). Rozmery škáluje podľa [width] (360 = základ).
class ShareImageCard extends StatelessWidget {
  final String text;
  final String? label;
  final String? reference;
  final bool quoted;
  final String? backgroundUrl;

  /// Vlastná fotka z telefónu (má prednosť pred [backgroundUrl]).
  final File? backgroundFile;
  final double width;

  /// Sila stmavenia fotky 0–1 (0,5 = predvolené).
  final double overlay;

  /// Násobok veľkosti textu a citácie (1 = automatická veľkosť).
  final double textScale;
  final double referenceScale;
  final ShareImageStyle style;

  const ShareImageCard({
    super.key,
    required this.text,
    this.label,
    this.reference,
    this.quoted = false,
    this.backgroundUrl,
    this.backgroundFile,
    required this.width,
    this.overlay = 0.5,
    this.textScale = 1,
    this.referenceScale = 1,
    this.style = ShareImageStyle.dark,
  });

  Widget _background(bool photo) {
    if (backgroundFile != null) {
      return Image.file(
        backgroundFile!,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const ColoredBox(color: _navy),
      );
    }
    if (photo) {
      return CachedNetworkImage(
        imageUrl: backgroundUrl!,
        fit: BoxFit.cover,
        fadeInDuration: Duration.zero,
        placeholder: (_, _) => const ColoredBox(color: _navy),
        errorWidget: (_, _, _) => const ColoredBox(color: _navy),
      );
    }
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_navy2, _navy],
        ),
      ),
    );
  }

  /// Svetlý matný panel s tenkým rámikom (podľa príspevku, ktorý Dušan
  /// poslal 7. 12.): fotka ostáva svetlá, tmavý text, úvod tenkou kurzívou.
  Widget _buildPanel(String body, double size, double scale, bool photo) {
    final (intro, main) = splitIntro(body);
    // Bez fotky (tmavý prechod) by priesvitný panel bol sivý → krémový.
    final panelColor = photo
        ? Colors.white.withValues(
            alpha: (0.15 + 0.7 * overlay).clamp(0.0, 0.92),
          )
        : _cream.withValues(alpha: 0.94);
    const ink = Color(0xFF1A1D2E);
    final mainSize = size * 0.95;
    return Stack(
      fit: StackFit.expand,
      children: [
        _background(photo),
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 26 * scale,
            vertical: 34 * scale,
          ),
          child: Center(
            child: Container(
              padding: EdgeInsets.all(8 * scale),
              decoration: BoxDecoration(
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.95),
                  width: 1.6 * scale,
                ),
                borderRadius: BorderRadius.circular(6 * scale),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4 * scale),
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(
                    sigmaX: 10 * scale,
                    sigmaY: 10 * scale,
                  ),
                  child: ColoredBox(
                    color: panelColor,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        22 * scale,
                        30 * scale,
                        22 * scale,
                        20 * scale,
                      ),
                      // Zväčšený text sa nesmie vyliať → v núdzi sa zmenší.
                      child: LayoutBuilder(
                        builder: (_, box) => FittedBox(
                          fit: BoxFit.scaleDown,
                          child: SizedBox(
                            width: box.maxWidth,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (label != null && label!.isNotEmpty) ...[
                                  Text(
                                    label!.toUpperCase(),
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.playfairDisplay(
                                      fontSize: 11.5 * scale,
                                      letterSpacing: 3 * scale,
                                      fontWeight: FontWeight.w700,
                                      color: HomeV2.primary,
                                    ),
                                  ),
                                  SizedBox(height: 12 * scale),
                                ],
                                if (intro != null) ...[
                                  Text(
                                    intro,
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.playfairDisplay(
                                      fontSize: mainSize * 0.72,
                                      height: 1.3,
                                      fontStyle: FontStyle.italic,
                                      fontWeight: FontWeight.w400,
                                      color: ink,
                                    ),
                                  ),
                                  SizedBox(height: 6 * scale),
                                ],
                                Text(
                                  quoted ? '„$main“' : main,
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.playfairDisplay(
                                    fontSize: mainSize,
                                    height: 1.3,
                                    fontStyle: FontStyle.italic,
                                    fontWeight: FontWeight.w700,
                                    color: ink,
                                  ),
                                ),
                                if (reference != null &&
                                    reference!.isNotEmpty) ...[
                                  SizedBox(height: 22 * scale),
                                  Text(
                                    reference!,
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.playfairDisplay(
                                      fontSize: 15 * scale * referenceScale,
                                      letterSpacing: 0.5 * scale,
                                      fontWeight: FontWeight.w600,
                                      color: ink.withValues(alpha: 0.85),
                                    ),
                                  ),
                                ],
                                SizedBox(height: 18 * scale),
                                Image.asset(
                                  _logoAsset,
                                  height: 18 * scale,
                                  color: ink.withValues(alpha: 0.8),
                                  filterQuality: FilterQuality.high,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final raw = keepSingleLettersWithNext(text.trim());
    final body = raw.length > 700 ? '${raw.substring(0, 690).trim()}…' : raw;
    final len = body.length;
    final scale = width / 360;
    final size =
        (len < 90
            ? 26.0
            : len < 180
            ? 22.0
            : len < 320
            ? 19.0
            : len < 480
            ? 16.0
            : 14.0) *
        scale *
        textScale;
    final photo = backgroundFile != null || backgroundUrl != null;
    if (style == ShareImageStyle.panel) {
      return _buildPanel(body, size, scale, photo);
    }
    const shadow = [
      Shadow(color: Color(0x99000000), blurRadius: 12, offset: Offset(0, 1)),
    ];

    return Stack(
      fit: StackFit.expand,
      children: [
        if (backgroundFile != null)
          Image.file(
            backgroundFile!,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const ColoredBox(color: _navy),
          )
        else if (photo)
          CachedNetworkImage(
            imageUrl: backgroundUrl!,
            fit: BoxFit.cover,
            fadeInDuration: Duration.zero,
            placeholder: (_, _) => const ColoredBox(color: _navy),
            errorWidget: (_, _, _) => const ColoredBox(color: _navy),
          )
        else
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [_navy2, _navy],
              ),
            ),
          ),
        // Stmavenie, nech je biely text čitateľný na každej fotke.
        if (photo && overlay > 0)
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                // pri 0,5 = 40 % / 30 % / 60 % čiernej (pôvodné stmavenie)
                colors: [
                  Colors.black.withValues(alpha: min(0.8 * overlay, 0.85)),
                  Colors.black.withValues(alpha: min(0.6 * overlay, 0.85)),
                  Colors.black.withValues(alpha: min(1.2 * overlay, 0.9)),
                ],
                stops: const [0, 0.5, 1],
              ),
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            28 * scale,
            30 * scale,
            28 * scale,
            22 * scale,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (label != null && label!.isNotEmpty)
                Text(
                  label!.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 13 * scale,
                    letterSpacing: 3 * scale,
                    fontWeight: FontWeight.w700,
                    color: _gold,
                    shadows: shadow,
                  ),
                ),
              Expanded(
                // Zväčšený text sa nesmie vyliať z obrázka → v núdzi sa zmenší.
                child: LayoutBuilder(
                  builder: (_, box) => Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: box.maxWidth,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              quoted ? '„$body“' : body,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.playfairDisplay(
                                fontSize: size,
                                height: 1.35,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                shadows: shadow,
                              ),
                            ),
                            if (reference != null && reference!.isNotEmpty) ...[
                              SizedBox(height: 14 * scale),
                              Text(
                                reference!,
                                textAlign: TextAlign.center,
                                style: GoogleFonts.playfairDisplay(
                                  fontSize: 13 * scale * referenceScale,
                                  letterSpacing: 1 * scale * referenceScale,
                                  fontWeight: FontWeight.w500,
                                  color: photo ? _cream : _gold,
                                  shadows: shadow,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.bottomLeft,
                child: Image.asset(
                  _logoAsset,
                  height: 22 * scale,
                  filterQuality: FilterQuality.high,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
