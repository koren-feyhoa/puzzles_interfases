import 'dart:ui' show Offset;

import 'piece_rotation.dart';

class Piece {
  const Piece({
    required this.id,
    required this.rotation,
    this.position,
    this.slotId,
  });

  final int id;
  final PieceRotation rotation;

  /// Center as a fraction of the field size. Null means the piece is in the tray.
  final Offset? position;
  final int? slotId;

  bool get isLocked => slotId != null;
}
