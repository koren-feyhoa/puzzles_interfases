import 'dart:collection';
import 'dart:ui' show Offset, Rect, Size;

import 'grid.dart';
import 'piece.dart';
import 'piece_rotation.dart';

class Board {
  Board({
    required this.grid,
    required this.seed,
    required Iterable<Piece> savedPieces,
    this.wasCompleted = false,
  }) : _pieces = {for (final piece in savedPieces) piece.id: piece};

  final Grid grid;
  final int seed;
  final bool wasCompleted;
  final Map<int, Piece> _pieces;

  Iterable<Piece> get pieces => UnmodifiableMapView(_pieces).values;

  bool get isComplete =>
      wasCompleted ||
      _pieces.values.where((piece) => piece.isLocked).length == grid.pieceCount;

  Piece pieceAt(int id) =>
      _pieces[id] ??
      Piece(
        id: id,
        rotation: PieceRotation.values[(seed ^ (id * 2654435761)) % 4],
      );

  bool movePiece(int id, Offset center, Rect photo, Size field) {
    final piece = pieceAt(id);
    if (piece.isLocked || isComplete) return false;
    _place(piece, center, piece.rotation, photo, field);
    return true;
  }

  bool rotatePiece(int id, Rect photo, Size field) {
    final piece = pieceAt(id);
    if (piece.isLocked || isComplete) return false;
    final rotation = piece.rotation.next;
    final position = piece.position;
    if (position == null) {
      _pieces[id] = Piece(id: id, rotation: rotation);
    } else {
      _place(
        piece,
        Offset(position.dx * field.width, position.dy * field.height),
        rotation,
        photo,
        field,
      );
    }
    return true;
  }

  void _place(
    Piece piece,
    Offset center,
    PieceRotation rotation,
    Rect photo,
    Size field,
  ) {
    final cell = grid.cellSize(photo);
    final target = grid.slotFor(piece.id).center(photo, cell);
    final snapped =
        rotation == PieceRotation.zero &&
        (center - target).distance <= cell.shortestSide * .28;
    final placedCenter = snapped ? target : center;
    _pieces.remove(piece.id);
    _pieces[piece.id] = Piece(
      id: piece.id,
      rotation: rotation,
      position: Offset(
        placedCenter.dx / field.width,
        placedCenter.dy / field.height,
      ),
      slotId: snapped ? piece.id : null,
    );
  }
}
