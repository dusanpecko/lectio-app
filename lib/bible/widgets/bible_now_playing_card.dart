import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

import '../../services/media_player_bus.dart';
import '../../shared/app_spacing.dart';
import '../../widgets/home_v2/home_v2_tokens.dart';
import '../bible_audio_queue.dart';
import '../bible_repository.dart';
import '../screens/bible_reader_screen.dart';
import 'bible_book_picker.dart';

/// Počúva sa Biblia? (ID `bible:<preklad>:<kniha>:<kapitola>`) Áno, kým
/// kapitola nedohrala, alebo kým fronta načítava ďalšiu kapitolu.
bool isBibleAudioActive(MediaPlayerBus bus) =>
    (bus.currentId?.startsWith('bible:') ?? false) &&
    (!bus.currentFinished || BibleAudioQueue.instance.advancing);

/// Karta „Počúvate Písmo“ na home namiesto karty lectia (Dušan 29. 11. 2026):
/// audio kapitoly hrá ďalej aj po odchode z čítačky, ale jej lišta zmizne —
/// tu sa dá pozastaviť, zastaviť a vrátiť do kapitoly. Kapitoly idú za sebou
/// ([BibleAudioQueue]); karta lectia sa vráti po ✕ alebo keď ďalšia kapitola
/// audio nemá (rozhoduje [isBibleAudioActive]).
class BibleNowPlayingCard extends StatelessWidget {
  final EdgeInsetsGeometry margin;
  const BibleNowPlayingCard({super.key, this.margin = EdgeInsets.zero});

  static String _fmt(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  // Karta sama počúva prehrávač: na home je vložená ako `const`, takže by ju
  // rodič pri prechode na ďalšiu kapitolu neprekreslil (29. 11.: názov ostal
  // „1. kapitola“, kým hrala tretia).
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: MediaPlayerBus.instance,
    builder: (context, _) => _buildCard(context),
  );

  Widget _buildCard(BuildContext context) {
    final bus = MediaPlayerBus.instance;
    final id = bus.currentId ?? '';
    final parts = id.split(':');
    if (parts.length < 4) return const SizedBox.shrink();
    final translation = parts[1];
    final bookCode = parts[2];
    final chapter = int.tryParse(parts[3]) ?? 0;
    final bookName =
        BibleRepository.instance.meta?.book(bookCode)?.name ?? bookCode;
    final title = '$bookName ${bibleChapterLabel(chapter)}';

    void openChapter() {
      HapticFeedback.lightImpact();
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => BibleReaderScreen(
            book: bookCode,
            chapter: chapter,
            translation: translation,
          ),
          settings: const RouteSettings(name: '/bible/reader'),
        ),
      );
    }

    return Container(
      margin: margin,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: HomeV2.card(context),
        borderRadius: BorderRadius.circular(HomeV2.radius),
        boxShadow: HomeV2.softShadow(context),
      ),
      child: StreamBuilder<PlayerState>(
        stream: bus.playerStateStream,
        initialData: bus.playerState,
        builder: (context, stateSnap) {
          final st = stateSnap.data;
          final isPlaying =
              (st?.playing ?? false) &&
              st?.processingState != ProcessingState.completed;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.menu_book_rounded,
                    size: 16,
                    color: HomeV2.primary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      tr('bible_module.now_playing').toUpperCase(),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                        color: HomeV2.primary,
                      ),
                    ),
                  ),
                  // Zastaviť = koniec, vráti sa karta lectia.
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: tr('bible_module.stop_audio'),
                    icon: Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: HomeV2.textMuted(context),
                    ),
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      BibleAudioQueue.instance.stop();
                    },
                  ),
                ],
              ),
              Row(
                children: [
                  Material(
                    color: HomeV2.primary,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () {
                        HapticFeedback.lightImpact();
                        bus.togglePlayPause();
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Icon(
                          isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: InkWell(
                      onTap: openChapter,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: HomeV2.serifTitle(context, size: 18),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              tr('bible_module.open_chapter'),
                              style: TextStyle(
                                fontSize: 13,
                                color: HomeV2.textMuted(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: HomeV2.textMuted(context),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              StreamBuilder<Duration>(
                stream: bus.positionStream,
                builder: (context, posSnap) {
                  final pos = posSnap.data ?? bus.position;
                  final dur = bus.duration ?? Duration.zero;
                  final max = dur.inMilliseconds.toDouble();
                  final value = max > 0
                      ? pos.inMilliseconds
                            .clamp(0, dur.inMilliseconds)
                            .toDouble()
                      : 0.0;
                  return Row(
                    children: [
                      Text(
                        _fmt(pos),
                        style: TextStyle(
                          fontSize: 12,
                          color: HomeV2.textMuted(context),
                        ),
                      ),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 3,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 6,
                            ),
                            overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 14,
                            ),
                          ),
                          child: Slider(
                            value: value,
                            max: max > 0 ? max : 1,
                            activeColor: HomeV2.primary,
                            onChanged: max > 0
                                ? (v) => bus.seek(
                                    Duration(milliseconds: v.round()),
                                  )
                                : null,
                          ),
                        ),
                      ),
                      Text(
                        _fmt(dur),
                        style: TextStyle(
                          fontSize: 12,
                          color: HomeV2.textMuted(context),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}
