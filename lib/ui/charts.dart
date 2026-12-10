import 'dart:math';

import 'package:flutter/material.dart';

import '../core/calc.dart';
import '../core/catalog.dart';
import '../core/money.dart';
import 'theme.dart';
import 'widgets.dart';

/// A brick wall that fills up as money is spent. Each colour is the share of
/// material, labour and other work. Empty bricks are the budget still left.
class BrickWall extends StatelessWidget {
  const BrickWall({super.key, required this.parts, required this.budget});
  final List<int> parts;
  final int budget;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 900),
    curve: Curves.easeOutCubic,
    builder: (c, t, _) => CustomPaint(
      size: const Size(double.infinity, 84),
      painter: _WallPainter(brickCounts(parts, budget, _rows * _cols), t),
    ),
  );
}

const _rows = 5, _cols = 12;

class _WallPainter extends CustomPainter {
  _WallPainter(this.counts, this.t);
  final List<int> counts;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 2.5;
    final w = (size.width + gap) / _cols, h = (size.height + gap) / _rows;
    const p = Palette.dark;
    final colors = [p.material, p.labour, p.other];
    final filled = counts.fold(0, (a, b) => a + b);
    final shown = (filled * t).ceil();
    var i = 0;
    canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(3)));
    for (var r = _rows - 1; r >= 0; r--) {
      final odd = (_rows - 1 - r).isOdd;
      for (var c = 0; c < _cols; c++, i++) {
        Color color = const Color(0xFF1C4D38);
        if (i < shown) {
          var k = 0, left = i;
          while (left >= counts[k]) {
            left -= counts[k++];
          }
          color = colors[k];
        }
        final paint = Paint()..color = color;
        void brick(double x, double width) => canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x, r * h, width, h - gap), const Radius.circular(2)),
          paint,
        );
        if (!odd) {
          brick(c * w, w - gap);
        } else if (c == 0) {
          // The first brick of every second row is cut in two, as on site.
          brick(0, w / 2 - gap);
          brick(size.width - w / 2 + gap, w / 2 - gap);
        } else {
          brick((c - .5) * w, w - gap);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_WallPainter o) => o.t != t || o.counts.join() != counts.join();
}

/// Column chart. Tap a column to read its exact amount.
class ColumnChart extends StatefulWidget {
  const ColumnChart({super.key, required this.data, required this.color, required this.period});
  final List<Bucket> data;
  final Color color;
  final String period;
  @override
  State<ColumnChart> createState() => _ColumnChartState();
}

class _ColumnChartState extends State<ColumnChart> {
  int? picked;

  @override
  void didUpdateWidget(ColumnChart old) {
    super.didUpdateWidget(old);
    if (old.data.length != widget.data.length || old.data.first.longLabel != widget.data.first.longLabel) picked = null;
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data, p = Palette.of(context);
    final sum = d.fold(0, (a, b) => a + b.value);
    final top = niceMax(d.fold(0, (a, b) => max(a, b.value)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Amount(picked == null ? sum : d[picked!].value, size: 26),
        Text(picked == null ? widget.period : d[picked!].longLabel, style: TextStyle(color: p.muted, fontSize: 14.5)),
        const SizedBox(height: 12),
        SizedBox(
          height: 150,
          child: LayoutBuilder(
            builder: (context, box) {
              const axis = 44.0, foot = 24.0;
              final slot = (box.maxWidth - axis) / d.length, plot = box.maxHeight - foot - 8;
              return Stack(
                children: [
                  for (var i = 0; i <= 2; i++) ...[
                    Positioned(
                      left: axis,
                      right: 0,
                      top: 8 + plot * i / 2,
                      child: Container(height: 1, color: p.line),
                    ),
                    Positioned(
                      left: 0,
                      width: axis - 6,
                      top: plot * i / 2 - 1,
                      child: Text(
                        i == 2 || top > 0 ? rupeesShort(top * (2 - i) ~/ 2) : '',
                        textAlign: TextAlign.right,
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(fontSize: 12, color: p.muted, height: 1.3),
                      ),
                    ),
                  ],
                  for (final (i, b) in d.indexed)
                    Positioned(
                      left: axis + slot * i,
                      width: slot,
                      top: 8,
                      bottom: 0,
                      child: Semantics(
                        button: true,
                        label: '${b.longLabel}: ${rupees(b.value)}',
                        excludeSemantics: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setState(() => picked = picked == i ? null : i),
                          child: Column(
                            children: [
                              SizedBox(
                                height: plot,
                                child: Align(
                                  alignment: Alignment.bottomCenter,
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 250),
                                    curve: Curves.easeOut,
                                    width: min(24, slot * .6),
                                    height: top == 0 || b.value == 0 ? 0 : max(3, plot * b.value / top),
                                    decoration: BoxDecoration(
                                      color: picked == null || picked == i
                                          ? widget.color
                                          : widget.color.withValues(alpha: .35),
                                      borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(
                                height: foot,
                                child: Center(
                                  child: Text(
                                    b.label,
                                    textScaler: TextScaler.noScaling,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: picked == i ? null : p.muted,
                                      fontWeight: picked == i ? FontWeight.w700 : FontWeight.w400,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Rounds up to an easy-to-read axis maximum.
int niceMax(int v) {
  if (v <= 0) return 0;
  var unit = 100;
  while (unit * 10 < v) {
    unit *= 10;
  }
  for (final m in const [1, 2, 3, 4, 6, 8, 10]) {
    if (unit * m >= v) return unit * m;
  }
  return unit * 10;
}

/// Category names with a bar and an amount each.
class CategoryBars extends StatelessWidget {
  const CategoryBars({super.key, required this.rows, required this.kind, this.max});
  final List<MapEntry<String, int>> rows;
  final Kind kind;
  final int? max;
  @override
  Widget build(BuildContext context) {
    var list = rows;
    if (max != null && rows.length > max! + 1) {
      final rest = rows.skip(max!).fold(0, (a, r) => a + r.value);
      list = [...rows.take(max!), MapEntry('${rows.length - max!} more', rest)];
    }
    final top = list.fold(1, (a, r) => r.value > a ? r.value : a);
    final c = Palette.of(context).kind(kind);
    return Column(
      children: [
        for (final r in list)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Icon(iconFor(kind, r.key), size: 20, color: c),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(r.key, maxLines: 1, overflow: TextOverflow.ellipsis)),
                          const SizedBox(width: 8),
                          Text(
                            rupees(r.value),
                            style: const TextStyle(fontWeight: FontWeight.w600, fontFeatures: tabular),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      FractionallySizedBox(
                        widthFactor: (r.value / top).clamp(.01, 1),
                        child: Container(
                          height: 6,
                          decoration: BoxDecoration(
                            color: c,
                            borderRadius: const BorderRadius.horizontal(right: Radius.circular(3)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// One bar split between a few labelled parts.
class SplitBar extends StatelessWidget {
  const SplitBar({super.key, required this.parts});
  final List<(String, int, Color)> parts;
  @override
  Widget build(BuildContext context) {
    final sum = parts.fold(0, (a, p) => a + p.$2);
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: SizedBox(
            height: 18,
            child: LayoutBuilder(
              builder: (c, box) {
                final live = parts.where((p) => p.$2 > 0).toList();
                if (live.isEmpty) return Container(color: Palette.of(context).line);
                final room = box.maxWidth - 2 * (live.length - 1);
                return Row(
                  children: [
                    for (final (i, p) in live.indexed) ...[
                      if (i > 0) const SizedBox(width: 2),
                      Container(width: room * p.$2 / sum, color: p.$3),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 8),
        for (final p in parts)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(color: p.$3, borderRadius: BorderRadius.circular(3)),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(p.$1)),
                if (sum > 0) Text('${(p.$2 * 100 / sum).round()}%', style: TextStyle(color: Palette.of(context).muted)),
                const SizedBox(width: 14),
                Text(
                  rupees(p.$2),
                  style: const TextStyle(fontWeight: FontWeight.w600, fontFeatures: tabular),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
