import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../shared/app_spacing.dart';
import '../../widgets/home_v2/home_v2_tokens.dart';
import '../potulky_models.dart';
import 'potulky_ui.dart';

/// Osemsmerovka s milosrdným režimom (stratégia v4, kap. 1):
/// 3. neúspešný pokus → nápoveda 1, 4. → nápoveda 2, 5. → odomkne sa aj tak.
/// Ťahanie prstom, alebo ťuknutie na prvé a posledné písmeno (pre menšie deti).
class WordsearchGame extends StatefulWidget {
  final WordsearchConfig config;
  final VoidCallback onSolved;
  const WordsearchGame({
    super.key,
    required this.config,
    required this.onSolved,
  });

  @override
  State<WordsearchGame> createState() => _WordsearchGameState();
}

typedef _Cell = (int, int);

class _WordsearchGameState extends State<WordsearchGame> {
  static const _maxAttempts = 5;

  final List<String> _found = [];
  _Cell? _start;
  List<_Cell> _path = const [];
  bool _dragging = false;
  int _attempts = 0;
  bool _mercy = false;
  String? _message;

  WordsearchConfig get _cfg => widget.config;
  bool get _targetFound => _found.contains(_cfg.targetWord);
  bool get _done => _targetFound || _mercy;

  late final Map<String, List<_Cell>> _placementCells = {
    for (final p in _cfg.placements) p.word: p.cells,
  };

  List<_Cell>? _cellsBetween(_Cell a, _Cell b) {
    final dr = b.$1 - a.$1;
    final dc = b.$2 - a.$2;
    WordDir? dir;
    if (dr == 0 && dc >= 0) {
      dir = WordDir.right;
    } else if (dc == 0 && dr > 0) {
      dir = WordDir.down;
    } else if (dr == dc && dr > 0) {
      dir = WordDir.downRight;
    }
    if (dir == null || !_cfg.directions.contains(dir)) return null;
    final len = math.max(dr.abs(), dc.abs()) + 1;
    final (sr, sc) = switch (dir) {
      WordDir.right => (0, 1),
      WordDir.down => (1, 0),
      WordDir.downRight => (1, 1),
    };
    return [for (var i = 0; i < len; i++) (a.$1 + i * sr, a.$2 + i * sc)];
  }

  void _evaluate(List<_Cell> cells) {
    if (cells.length < 2 || _done) return;
    final word = cells.map((c) => _cfg.grid[c.$1][c.$2]).join();
    WordPlacement? hit;
    for (final p in _cfg.placements) {
      final pc = _placementCells[p.word]!;
      if (p.word == word && pc.first == cells.first) {
        hit = p;
        break;
      }
    }
    setState(() {
      if (hit != null && !_found.contains(hit.word)) {
        _found.add(hit.word);
        HapticFeedback.mediumImpact();
        _message = hit.word == _cfg.targetWord
            ? _cfg.targetFoundText
            : _cfg.foundText.replaceAll(
                '{n}',
                '${_cfg.words.length - _found.length}',
              );
      } else if (hit == null) {
        _attempts++;
        HapticFeedback.lightImpact();
        if (_attempts >= _maxAttempts) {
          _mercy = true;
          _message = _cfg.mercyText;
        } else {
          _message = null;
        }
      }
    });
  }

  _Cell? _cellAt(Offset p, double cellSize) {
    final r = (p.dy / cellSize).floor();
    final c = (p.dx / cellSize).floor();
    if (r < 0 || c < 0 || r >= _cfg.grid.length || c >= _cfg.gridSize) {
      return null;
    }
    return (r, c);
  }

  void _down(Offset p, double cs) {
    final cell = _cellAt(p, cs);
    if (cell == null || _done) return;
    // Druhé ťuknutie = koniec slova (prvé ťuknutie označilo začiatok).
    if (_start != null && !_dragging) {
      final cells = _cellsBetween(_start!, cell);
      if (cells != null && cells.length > 1) {
        _evaluate(cells);
        setState(() {
          _start = null;
          _path = const [];
        });
        return;
      }
    }
    setState(() {
      _dragging = true;
      _start = cell;
      _path = [cell];
    });
  }

  void _move(Offset p, double cs) {
    if (!_dragging || _start == null) return;
    final cell = _cellAt(p, cs);
    if (cell == null) return;
    final cells = _cellsBetween(_start!, cell);
    if (cells != null && cells.length != _path.length) {
      HapticFeedback.selectionClick();
      setState(() => _path = cells);
    }
  }

  void _up() {
    if (!_dragging) return;
    _dragging = false;
    if (_path.length > 1) {
      _evaluate(_path);
      setState(() {
        _start = null;
        _path = const [];
      });
    }
    // jedna bunka → ostane označená ako začiatok, čaká na druhé ťuknutie
  }

  String? _stateOf(_Cell c) {
    String? s;
    for (final w in _found) {
      if (_placementCells[w]?.contains(c) ?? false) {
        if (w == _cfg.targetWord) return 'target';
        s = 'word';
      }
    }
    if (_mercy &&
        !_targetFound &&
        (_placementCells[_cfg.targetWord]?.contains(c) ?? false)) {
      return 'target';
    }
    return s;
  }

  @override
  Widget build(BuildContext context) {
    final hint = _done
        ? null
        : _attempts >= 4 && _cfg.hints.length > 1
        ? _cfg.hints[1]
        : _attempts >= 3 && _cfg.hints.isNotEmpty
        ? _cfg.hints[0]
        : null;
    final panel = PotulkyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionLabel(tr('potulky.activity_wordsearch')),
          const SizedBox(height: 6),
          Text(
            _cfg.intro,
            style: TextStyle(
              fontSize: 17,
              height: 1.45,
              color: PotulkyColors.text(context),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _words(context),
          if (hint != null) ...[
            const SizedBox(height: AppSpacing.md),
            _note(
              context,
              icon: Icons.lightbulb_rounded,
              text: hint,
              bg: _Hint.bg(context),
              fg: _Hint.fg(context),
            ),
          ],
          if (_message != null) ...[
            const SizedBox(height: AppSpacing.md),
            _note(
              context,
              icon: _done ? Icons.check_circle_rounded : Icons.star_rounded,
              text: _message!,
              bg: _done
                  ? PotulkyColors.successSoft(context)
                  : PotulkyColors.soft(context),
              fg: _done ? PotulkyColors.success : PotulkyColors.accent(context),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          if (!_done)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    tr('potulky.wordsearch_help'),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: PotulkyColors.muted(context),
                    ),
                  ),
                ),
                if (_attempts > 0)
                  Text(
                    tr(
                      'potulky.attempts',
                      args: ['${math.min(_attempts, _maxAttempts)}'],
                    ),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: PotulkyColors.muted(context),
                    ),
                  ),
              ],
            )
          else
            PotulkyButton(
              label: tr('potulky.open_event'),
              icon: Icons.auto_awesome_rounded,
              onPressed: widget.onSolved,
            ),
        ],
      ),
    );

    // Na ležato: mriežka vľavo (podľa výšky), slová a nápovedy vpravo.
    return LayoutBuilder(
      builder: (ctx, box) {
        if (box.maxWidth < TwoPane.minTwoPaneWidth || !box.hasBoundedHeight) {
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PotulkyCard(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: _grid(context, math.min(box.maxWidth - 16, 420)),
                ),
                const SizedBox(height: AppSpacing.md),
                panel,
              ],
            ),
          );
        }
        const pad = AppSpacing.sm;
        final side = math.min(box.maxHeight, box.maxWidth * 0.55);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: side,
              height: side,
              child: PotulkyCard(
                padding: const EdgeInsets.all(pad),
                child: _grid(context, side - 2 * pad),
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(child: ScrollCentered(child: panel)),
          ],
        );
      },
    );
  }

  Widget _grid(BuildContext context, double size) {
    final dark = HomeV2.isDark(context);
    return Builder(
      builder: (ctx) {
        final cs = size / math.max(_cfg.gridSize, _cfg.grid.length);
        final pathSet = _path.toSet();
        return Center(
          child: SizedBox(
            width: size,
            height: cs * _cfg.grid.length,
            // Ťah v mriežke musí vyhrať nad posúvaním obrazovky (inak by
            // slovo smerom nadol posunulo stránku) → pan prijatý hneď.
            child: RawGestureDetector(
              behavior: HitTestBehavior.opaque,
              gestures: {
                _ImmediatePan:
                    GestureRecognizerFactoryWithHandlers<_ImmediatePan>(
                      _ImmediatePan.new,
                      (g) => g
                        ..onDown = ((d) => _down(d.localPosition, cs))
                        ..onUpdate = ((d) => _move(d.localPosition, cs))
                        ..onEnd = ((_) => _up())
                        ..onCancel = _up,
                    ),
              },
              child: Column(
                children: [
                  for (var r = 0; r < _cfg.grid.length; r++)
                    Row(
                      children: [
                        for (var c = 0; c < _cfg.grid[r].length; c++)
                          _cellBox(
                            _cfg.grid[r][c],
                            cs,
                            inPath: pathSet.contains((r, c)),
                            state: _stateOf((r, c)),
                            dark: dark,
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _cellBox(
    String ch,
    double cs, {
    required bool inPath,
    required String? state,
    required bool dark,
  }) {
    final bg = inPath
        ? (dark ? const Color(0xFF5A5F9A) : const Color(0xFFC7CBEA))
        : state == 'target'
        ? PotulkyColors.gold
        : state == 'word'
        ? (dark ? const Color(0xFF454A7E) : const Color(0xFFB9BEE6))
        : (dark ? const Color(0xFF382C52) : const Color(0xFFF3F0FA));
    final fg = state == 'target'
        ? Colors.white
        : (dark ? const Color(0xFFF1ECE2) : const Color(0xFF2A2D4A));
    return Padding(
      padding: EdgeInsets.all(cs * 0.05),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: cs * 0.9,
        height: cs * 0.9,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(cs * 0.2),
        ),
        child: Text(
          ch,
          // Veľkosť je viazaná na bunku — systémové zväčšenie by pretieklo.
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: cs * 0.46,
            fontWeight: FontWeight.w800,
            color: fg,
          ),
        ),
      ),
    );
  }

  Widget _words(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final w in _cfg.words)
          Builder(
            builder: (context) {
              final isTarget = w == _cfg.targetWord;
              final isFound = _found.contains(w) || (_mercy && isTarget);
              return AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: isFound
                      ? (isTarget
                            ? PotulkyColors.gold
                            : PotulkyColors.soft(context))
                      : PotulkyColors.card(context),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isTarget
                        ? PotulkyColors.gold
                        : PotulkyColors.muted(context).withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  isTarget ? '★ $w' : w,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: isFound
                        ? (isTarget
                              ? Colors.white
                              : PotulkyColors.accent(context))
                        : PotulkyColors.muted(context),
                    decoration: isFound && !isTarget
                        ? TextDecoration.lineThrough
                        : null,
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _note(
    BuildContext context, {
    required IconData icon,
    required String text,
    required Color bg,
    required Color fg,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fg, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: fg,
                fontSize: 15,
                height: 1.4,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Farby nápovedy (teplá žltá) pre svetlý aj tmavý režim.
class _Hint {
  static Color bg(BuildContext c) =>
      HomeV2.isDark(c) ? const Color(0xFF3D3320) : const Color(0xFFFFF7E6);
  static Color fg(BuildContext c) =>
      HomeV2.isDark(c) ? const Color(0xFFF0D08A) : const Color(0xFF7A5A12);
}

/// Pan, ktorý sa prihlási hneď pri dotyku (pred posúvaním rodiča).
class _ImmediatePan extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}
