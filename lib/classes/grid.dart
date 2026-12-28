import 'dart:math' as math;
import 'dart:ui' show Rect, Size;

import 'slot.dart';

class Grid {
  Grid(int count, double ratio, int seed) {
    var best = double.infinity;
    for (var height = 1; height <= count; height++) {
      if (count % height != 0) continue;
      final width = count ~/ height;
      if (count >= 4 &&
          (height == 1 || width == 1) &&
          Iterable<int>.generate(
            math.sqrt(count).floor() - 1,
            (i) => i + 2,
          ).any((divisor) => count % divisor == 0)) {
        continue;
      }
      final score = math.log(ratio * height / width).abs();
      if (score < best) {
        best = score;
        rows = height;
        columns = width;
      }
    }
    final random = math.Random(seed);
    _vertical = List.generate(
      rows * (columns - 1),
      (_) => random.nextBool() ? 1 : -1,
    );
    _horizontal = List.generate(
      (rows - 1) * columns,
      (_) => random.nextBool() ? 1 : -1,
    );
  }

  late final List<int> _vertical;
  late final List<int> _horizontal;
  int rows = 1;
  int columns = 1;

  int get pieceCount => rows * columns;

  Slot slotFor(int id) => Slot(id, id ~/ columns, id % columns);

  Size cellSize(Rect photo) => Size(photo.width / columns, photo.height / rows);

  List<int> edgeDirections(int id) {
    final slot = slotFor(id);
    final row = slot.row;
    final col = slot.column;
    return [
      row == 0 ? 0 : _horizontal[(row - 1) * columns + col],
      col == columns - 1 ? 0 : _vertical[row * (columns - 1) + col],
      row == rows - 1 ? 0 : -_horizontal[row * columns + col],
      col == 0 ? 0 : -_vertical[row * (columns - 1) + col - 1],
    ];
  }
}
