import 'dart:async';
import 'dart:ui' show Offset, Rect, Size;

import 'package:flutter/foundation.dart';

import 'classes/board.dart';
import 'classes/grid.dart';
import 'classes/piece.dart';
import 'classes/piece_rotation.dart';
import 'game_data.dart';

class PuzzleGameController extends ChangeNotifier {
  PuzzleGameController(
    this._assembly, {
    required double photoRatio,
    this.onPieceLocked,
  })
    : board = Board(
        grid: Grid(_assembly.pieceCount, photoRatio, _assembly.layoutSeed),
        seed: _assembly.layoutSeed,
        wasCompleted: _assembly.completed,
        savedPieces: _assembly.pieces.map(
          (entry) => Piece(
            id: entry.pieceId,
            rotation: PieceRotation.values[entry.quarterTurns],
            position: entry.x < 0 ? null : Offset(entry.x, entry.y),
            slotId: entry.slotId,
          ),
        ),
      );

  final ArchiveEntry _assembly;
  final Board board;
  final VoidCallback? onPieceLocked;
  final Stopwatch _clock = Stopwatch();
  bool _saveFailed = false;
  bool _disposed = false;

  bool get saveFailed => _saveFailed;

  void resume() {
    if (!board.isComplete) _clock.start();
  }

  Future<void> pause() {
    _clock.stop();
    return save();
  }

  void movePiece(int id, Offset center, Rect photo, Size field) {
    if (board.movePiece(id, center, photo, field)) _pieceChanged(id);
  }

  void rotatePiece(int id, Rect photo, Size field) {
    if (board.rotatePiece(id, photo, field)) _pieceChanged(id);
  }

  void _pieceChanged(int id) {
    if (board.pieceAt(id).isLocked) onPieceLocked?.call();
    if (board.isComplete) _clock.stop();
    notifyListeners();
    unawaited(save());
  }

  Future<void> save() async {
    var failed = false;
    try {
      await GameDataRepository.instance.saveProgress(_assembly.id, [
        for (final piece in board.pieces)
          PiecePosition(
            pieceId: piece.id,
            x: piece.position?.dx ?? -1,
            y: piece.position?.dy ?? -1,
            quarterTurns: piece.rotation.index,
            slotId: piece.slotId,
          ),
      ], Duration(seconds: _assembly.elapsedSeconds) + _clock.elapsed);
    } on Exception {
      failed = true;
    }
    if (!_disposed && failed != _saveFailed) {
      _saveFailed = failed;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    if (_clock.isRunning) unawaited(pause());
    super.dispose();
  }
}
