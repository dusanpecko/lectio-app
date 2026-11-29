import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import '../../services/audio_exclusive.dart';
import '../../services/umami_analytics_service.dart';
import '../../utils/app_logger.dart';
import 'in_app_video.dart';

/// Video k obrazovke „Čo je nové“ cez celú obrazovku (11.3, Dušan 29. 11.):
/// natáča Dušan, efekty Dominik, hosting Vimeo Pro (koncová obrazovka sa
/// vypína vo Vimeo nastaveniach). Pred spustením sa appka opýta, či so zvukom
/// ([muted]); zvuk sa dá zapnúť aj v prehrávači.
class WhatsNewVideoScreen extends StatefulWidget {
  final String url;
  final bool muted;
  const WhatsNewVideoScreen({super.key, required this.url, required this.muted});

  @override
  State<WhatsNewVideoScreen> createState() => _WhatsNewVideoScreenState();
}

class _WhatsNewVideoScreenState extends State<WhatsNewVideoScreen> {
  late final VideoSource _src = VideoSource.parse(widget.url);
  WebViewController? _web;
  VideoPlayerController? _file;
  bool _failed = false;
  final _opened = DateTime.now();

  @override
  void initState() {
    super.initState();
    // Hrajúce audio (lectio, Biblia) stíchne — video má prednosť.
    unawaited(AudioExclusive.stopCurrent());
    if (_src.isEmbed) {
      _initWeb();
    } else {
      _initFile();
    }
  }

  void _initWeb() {
    try {
      final params = WebViewPlatform.instance is WebKitWebViewPlatform
          ? WebKitWebViewControllerCreationParams(
              allowsInlineMediaPlayback: true,
              mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
            )
          : const PlatformWebViewControllerCreationParams();
      final c = WebViewController.fromPlatformCreationParams(params)
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.black)
        ..setNavigationDelegate(
          NavigationDelegate(
            onWebResourceError: (e) {
              if (e.isForMainFrame ?? true) {
                appLogger.w('WhatsNewVideo: embed zlyhal (${e.errorCode}) ${e.description}');
                if (mounted) setState(() => _failed = true);
              }
            },
          ),
        );
      if (c.platform is AndroidWebViewController) {
        (c.platform as AndroidWebViewController).setMediaPlaybackRequiresUserGesture(false);
      }
      c.loadHtmlString(
        _src.iframeHtmlFor(_src.embedUrlFor(muted: widget.muted, clean: true)),
        baseUrl: kEmbedBaseUrl,
      );
      _web = c;
    } catch (e) {
      appLogger.e('WhatsNewVideo: init webview zlyhal', error: e);
      _failed = true;
    }
  }

  Future<void> _initFile() async {
    try {
      final c = VideoPlayerController.networkUrl(Uri.parse(_src.url));
      await c.initialize();
      if (widget.muted) await c.setVolume(0);
      await c.play();
      _file = c;
      if (mounted) setState(() {});
    } catch (e) {
      appLogger.w('WhatsNewVideo: súbor sa nepodarilo prehrať: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    // Ako dlho mal človek video otvorené (sekundy, zaokrúhlené na 5 s).
    final secs = DateTime.now().difference(_opened).inSeconds;
    UmamiAnalyticsService().trackEvent(
      'whats_new_video',
      eventData: {'action': 'close', 'seconds': (secs ~/ 5) * 5},
    );
    _file?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget player;
    if (_failed) {
      player = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            tr('onboarding_update.video_error'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 15),
          ),
        ),
      );
    } else if (_web != null) {
      player = WebViewWidget(controller: _web!);
    } else if (_file != null && _file!.value.isInitialized) {
      player = Center(
        child: AspectRatio(
          aspectRatio: _file!.value.aspectRatio,
          child: VideoPlayer(_file!),
        ),
      );
    } else {
      player = const Center(child: CircularProgressIndicator(color: Colors.white));
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(child: player),
            Positioned(
              top: 8,
              right: 8,
              child: Material(
                color: Colors.black54,
                shape: const CircleBorder(),
                child: IconButton(
                  tooltip: tr('onboarding_update.video_close'),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
