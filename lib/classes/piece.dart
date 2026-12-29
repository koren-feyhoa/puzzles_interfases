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


  final Offset? position;
  final int? slotId;

  bool get isLocked => slotId != null;
}
