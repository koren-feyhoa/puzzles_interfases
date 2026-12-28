import 'dart:ui' show Offset, Rect, Size;

class Slot {
  const Slot(this.id, this.row, this.column);

  final int id;
  final int row;
  final int column;

  Offset center(Rect photo, Size cell) => Offset(
    photo.left + (column + .5) * cell.width,
    photo.top + (row + .5) * cell.height,
  );
}
