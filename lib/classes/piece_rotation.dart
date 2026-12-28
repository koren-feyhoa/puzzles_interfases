enum PieceRotation {
  zero,
  clockwise90,
  clockwise180,
  clockwise270;

  PieceRotation get next => values[(index + 1) % values.length];
}
