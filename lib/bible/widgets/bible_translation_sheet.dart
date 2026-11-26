import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../shared/app_spacing.dart';
import '../../widgets/home_v2/home_v2_tokens.dart';
import '../bible_repository.dart';

/// Panel výberu prekladu so stavom offline balíka (stiahnuť / odstrániť).
/// [compare] != null → zobrazí aj prepínač porovnania prekladov (čítačka).
Future<void> showBibleTranslationSheet(
  BuildContext context, {
  bool? compare,
  ValueChanged<bool>? onCompare,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: HomeV2.card(context),
    shape: RoundedRectangleBorder(borderRadius: AppRadius.bottomSheet),
    builder: (_) => _TranslationSheet(compare: compare, onCompare: onCompare),
  );
}

class _TranslationSheet extends StatefulWidget {
  final bool? compare;
  final ValueChanged<bool>? onCompare;
  const _TranslationSheet({this.compare, this.onCompare});

  @override
  State<_TranslationSheet> createState() => _TranslationSheetState();
}

class _TranslationSheetState extends State<_TranslationSheet> {
  final _repo = BibleRepository.instance;

  @override
  void initState() {
    super.initState();
    _repo.addListener(_changed);
  }

  @override
  void dispose() {
    _repo.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _download(String code) async {
    final ok = await _repo.download(code);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('bible_module.download_failed'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final meta = _repo.meta;
    if (meta == null) return const SizedBox(height: 120);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: AppSpacing.md),
                decoration: BoxDecoration(
                  color: HomeV2.textMuted(context).withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text(
              tr('bible_module.translation'),
              style: HomeV2.serifTitle(context, size: 20),
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final t in meta.translations) _row(context, t.code, t.name),
            if (widget.compare != null) ...[
              const Divider(height: AppSpacing.xl),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: widget.compare!,
                title: Text(tr('bible_module.compare')),
                onChanged: (v) {
                  widget.onCompare?.call(v);
                  Navigator.pop(context);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, String code, String name) {
    final selected = _repo.translation == code;
    final downloaded = _repo.isDownloaded(code);
    final dl = _repo.downloadOf(code);
    final bytes = _repo.meta?.translation(code)?.bundleBytes;
    final mb = bytes != null ? (bytes / 1024 / 1024).toStringAsFixed(1) : '?';

    Widget status;
    if (dl != null) {
      status = Row(
        children: [
          Expanded(
            child: LinearProgressIndicator(
              value: dl.progress,
              minHeight: 3,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            tr('bible_module.downloading'),
            style: const TextStyle(fontSize: 12),
          ),
        ],
      );
    } else if (downloaded) {
      status = Row(
        children: [
          Icon(
            Icons.offline_pin_rounded,
            size: 16,
            color: HomeV2.iconAccent(context),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              tr('bible_module.offline_ready'),
              style: TextStyle(fontSize: 12, color: HomeV2.textMuted(context)),
            ),
          ),
          // Predvolený preklad nechávame vždy v zariadení.
          if (code != BibleRepository.defaultTranslation)
            TextButton(
              onPressed: () => _repo.deleteDownload(code),
              child: Text(
                tr('bible_module.delete_download'),
                style: const TextStyle(fontSize: 12),
              ),
            ),
        ],
      );
    } else {
      status = Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
          icon: const Icon(Icons.download_rounded, size: 18),
          label: Text(tr('bible_module.download', args: [mb])),
          onPressed: () => _download(code),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Material(
        color: selected
            ? HomeV2.primary.withValues(alpha: 0.10)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () async {
            await _repo.setTranslation(code);
            if (context.mounted) Navigator.pop(context);
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      selected
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      size: 20,
                      color: selected
                          ? HomeV2.primary
                          : HomeV2.textMuted(context),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        name,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: HomeV2.textDark(context),
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 30),
                  child: status,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
