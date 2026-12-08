import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../services/umami_analytics_service.dart';
import '../../shared/app_spacing.dart';
import '../../widgets/home_v2/home_v2_tokens.dart';
import '../bible_audio_offline.dart';
import '../bible_repository.dart';

String _mb(int bytes) =>
    (bytes / (1024 * 1024)).toStringAsFixed(bytes < 10 * 1024 * 1024 ? 1 : 0);

/// Počúvanie Biblie bez internetu (11.3.1): stiahnuť / odstrániť audio
/// knihy [book] a prehľad stiahnutých kníh. [onNeedsAccess] — server odmietol
/// (true = treba prihlásenie, false = len pre podporovateľov); čítačka
/// ukáže svoje okno s darčekom.
Future<void> showBibleAudioOfflineSheet(
  BuildContext context, {
  required String translation,
  required String book,
  required void Function(bool needsLogin) onNeedsAccess,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: HomeV2.card(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _OfflineSheet(
      translation: translation,
      book: book,
      onNeedsAccess: onNeedsAccess,
    ),
  );
}

class _OfflineSheet extends StatefulWidget {
  const _OfflineSheet({
    required this.translation,
    required this.book,
    required this.onNeedsAccess,
  });
  final String translation;
  final String book;
  final void Function(bool needsLogin) onNeedsAccess;

  @override
  State<_OfflineSheet> createState() => _OfflineSheetState();
}

class _OfflineSheetState extends State<_OfflineSheet> {
  final _off = BibleAudioOffline.instance;
  String? _message;

  @override
  void initState() {
    super.initState();
    _off.init().then((_) {
      if (mounted) setState(() {});
    });
  }

  String _bookName(String code) =>
      BibleRepository.instance.meta?.book(code)?.name ?? code;

  Future<void> _download() async {
    setState(() => _message = null);
    final t = widget.translation, b = widget.book;
    final status = await _off.downloadBook(t, b);
    UmamiAnalyticsService().trackEvent(
      'bible_audio_download',
      eventData: {'book': b, 'status': status.name},
    );
    if (!mounted) return;
    switch (status) {
      case BookDownloadStatus.done:
      case BookDownloadStatus.cancelled:
        setState(() => _message = null);
      case BookDownloadStatus.needsLogin:
      case BookDownloadStatus.supportersOnly:
        Navigator.of(context).pop();
        widget.onNeedsAccess(status == BookDownloadStatus.needsLogin);
      case BookDownloadStatus.nothing:
        setState(() => _message = tr('bible_module.offline_audio_nothing'));
      case BookDownloadStatus.offline:
        setState(() => _message = tr('bible_module.offline_audio_no_internet'));
      case BookDownloadStatus.error:
        setState(() => _message = tr('bible_module.download_failed'));
    }
  }

  Future<void> _delete(String t, String b) async {
    await _off.deleteBook(t, b);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _off,
      builder: (context, _) {
        final t = widget.translation, b = widget.book;
        final progress = _off.progressOf(t, b);
        final have = _off.downloadedChapters(t, b);
        final others = _off.books
            .where((x) => !(x.$1 == t.toUpperCase() && x.$2 == b))
            .toList();
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.lg,
              AppSpacing.xl,
              AppSpacing.xl + MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: HomeV2.textMuted(context).withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  tr('bible_module.offline_audio_title'),
                  style: HomeV2.serifTitle(context, size: 20),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  tr('bible_module.offline_audio_hint'),
                  style: TextStyle(
                    fontSize: 13,
                    color: HomeV2.textMuted(context),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                _BookTile(
                  name: _bookName(b),
                  subtitle: progress != null
                      ? (progress.total == 0
                            ? tr('bible_module.downloading')
                            : tr(
                                'bible_module.offline_audio_progress',
                                args: ['${progress.done}', '${progress.total}'],
                              ))
                      : have > 0
                      ? tr(
                          'bible_module.offline_audio_have',
                          args: ['$have', _mb(_off.bookBytes(t, b))],
                        )
                      : tr('bible_module.offline_audio_not_yet'),
                  progress: progress == null
                      ? null
                      : (progress.total == 0
                            ? null
                            : progress.done / progress.total),
                  busy: progress != null,
                  trailing: progress != null
                      ? TextButton(
                          onPressed: () => _off.cancel(t, b),
                          child: Text(tr('bible_module.offline_audio_cancel')),
                        )
                      : have > 0
                      ? IconButton(
                          tooltip: tr('bible_module.delete_download'),
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            color: HomeV2.textMuted(context),
                          ),
                          onPressed: () => _delete(t, b),
                        )
                      : null,
                ),
                const SizedBox(height: AppSpacing.md),
                if (progress == null)
                  FilledButton.icon(
                    onPressed: _download,
                    style: FilledButton.styleFrom(
                      backgroundColor: HomeV2.primary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: Icon(
                      have > 0 ? Icons.sync_rounded : Icons.download_rounded,
                    ),
                    label: Text(
                      have > 0
                          ? tr('bible_module.offline_audio_update')
                          : tr(
                              'bible_module.offline_audio_download',
                              args: [_bookName(b)],
                            ),
                    ),
                  ),
                if (_message != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    _message!,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFFC0392B),
                    ),
                  ),
                ],
                if (others.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xl),
                  Text(
                    tr(
                      'bible_module.offline_audio_downloaded',
                      args: [_mb(_off.totalBytes)],
                    ),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: HomeV2.textDark(context),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  for (final (bt, bb, count, bytes) in others)
                    _BookTile(
                      name: '${_bookName(bb)} · $bt',
                      subtitle: tr(
                        'bible_module.offline_audio_have',
                        args: ['$count', _mb(bytes)],
                      ),
                      trailing: IconButton(
                        tooltip: tr('bible_module.delete_download'),
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          color: HomeV2.textMuted(context),
                        ),
                        onPressed: () => _delete(bt, bb),
                      ),
                    ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BookTile extends StatelessWidget {
  const _BookTile({
    required this.name,
    required this.subtitle,
    this.trailing,
    this.progress,
    this.busy = false,
  });
  final String name;
  final String subtitle;
  final Widget? trailing;
  final double? progress;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.xs,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: HomeV2.background(context),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.headphones_rounded, color: HomeV2.iconAccent(context)),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: HomeV2.textDark(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: HomeV2.textMuted(context),
                  ),
                ),
                if (busy) ...[
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: progress,
                    minHeight: 4,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ],
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
