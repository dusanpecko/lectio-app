import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../widgets/video/in_app_video.dart';
import '../../widgets/home_v2/home_v2_tokens.dart';

/// Otvorí video Potuliek na celú obrazovku (čierne pozadie, len zatvárací X,
/// skryté systémové lišty). Orientáciu necháva na ležato (Potulky ju držia).
Future<void> openPotulkyVideo(
  BuildContext context, {
  required String url,
  required String title,
  bool autoplay = true,
}) {
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: true,
      settings: const RouteSettings(name: '/potulky/video'),
      transitionDuration: const Duration(milliseconds: 220),
      reverseTransitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (_, _, _) =>
          _FullscreenVideo(url: url, title: title, autoplay: autoplay),
      transitionsBuilder: (_, anim, _, child) =>
          FadeTransition(opacity: anim, child: child),
    ),
  );
}

class _FullscreenVideo extends StatefulWidget {
  final String url;
  final String title;
  final bool autoplay;
  const _FullscreenVideo({
    required this.url,
    required this.title,
    required this.autoplay,
  });

  @override
  State<_FullscreenVideo> createState() => _FullscreenVideoState();
}

class _FullscreenVideoState extends State<_FullscreenVideo> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    // Späť na režim celej appky (main.dart: edgeToEdge).
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            Positioned.fill(
              child: SafeArea(
                child: LayoutBuilder(
                  builder: (_, box) {
                    // Najväčší 16:9 obdĺžnik, ktorý sa zmestí na obrazovku.
                    var w = box.maxWidth;
                    var h = w * 9 / 16;
                    if (h > box.maxHeight) {
                      h = box.maxHeight;
                      w = h * 16 / 9;
                    }
                    return Center(
                      child: SizedBox(
                        width: w,
                        height: h,
                        child: InAppVideo(
                          url: widget.url,
                          accent: HomeV2.primary,
                          title: widget.title,
                          // Na celú obrazovku sa video otvára ťuknutím → hneď hrá.
                          autoplay: widget.autoplay,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Material(
                    color: Colors.black.withValues(alpha: 0.55),
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: tr('potulky.close'),
                      icon: const Icon(Icons.close_rounded),
                      color: Colors.white,
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
