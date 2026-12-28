import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'classes/grid.dart';

Path _outline(Grid grid, int id, Size size) {
  final width = size.width;
  final height = size.height;
  final depth = size.shortestSide * .20;
  final corners = [
    Offset.zero,
    Offset(width, 0),
    Offset(width, height),
    Offset(0, height),
  ];
  final directions = grid.edgeDirections(id);
  final path = Path()..moveTo(0, 0);
  for (var side = 0; side < 4; side++) {
    final start = corners[side];
    final end = corners[(side + 1) % 4];
    final vector = end - start;
    final normal = Offset(vector.dy, -vector.dx) / vector.distance;
    final shift = normal * (depth * directions[side]);
    Offset point(double fraction, double offset) =>
        start + vector * fraction + shift * offset;
    if (directions[side] != 0) {
      final left = point(.36, 0);
      final mid = point(.5, 1);
      final right = point(.64, 0);
      final a = point(.47, 0);
      final b = point(.25, 1);
      final c = point(.75, 1);
      final d = point(.53, 0);
      path.lineTo(left.dx, left.dy);
      path.cubicTo(a.dx, a.dy, b.dx, b.dy, mid.dx, mid.dy);
      path.cubicTo(c.dx, c.dy, d.dx, d.dy, right.dx, right.dy);
    }
    path.lineTo(end.dx, end.dy);
  }
  return path..close();
}

class PuzzleTilePainter extends CustomPainter {
  const PuzzleTilePainter(
    this.image,
    this.grid,
    this.id,
    this.cell,
    this.turns,
    this.locked,
  );

  final ui.Image image;
  final Grid grid;
  final int id;
  final Size cell;
  final int turns;
  final bool locked;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(turns * math.pi / 2);
    canvas.translate(-cell.width / 2, -cell.height / 2);
    final outline = _outline(grid, id, cell);
    canvas.save();
    canvas.clipPath(outline);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromLTWH(
        -id.remainder(grid.columns) * cell.width,
        -(id ~/ grid.columns) * cell.height,
        grid.columns * cell.width,
        grid.rows * cell.height,
      ),
      Paint()..filterQuality = FilterQuality.medium,
    );
    canvas.restore();
    canvas.drawPath(
      outline,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = locked ? .65 : 1.15
        ..color = locked ? const Color(0x5065574A) : const Color(0xCC42342B),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(PuzzleTilePainter old) =>
      old.image != image ||
      old.grid != grid ||
      old.id != id ||
      old.cell != cell ||
      old.turns != turns ||
      old.locked != locked;
}
