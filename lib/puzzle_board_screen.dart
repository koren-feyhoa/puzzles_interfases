import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';

import 'game_data.dart';
import 'puzzle_art.dart' show PuzzleLogo, puzzleBackground;
import 'puzzle_board_painter.dart';
import 'puzzle_game_controller.dart';

class PuzzleBoardScreen extends StatefulWidget {
  const PuzzleBoardScreen({super.key, required this.assembly});

  final ArchiveEntry assembly;

  @override
  State<PuzzleBoardScreen> createState() => _PuzzleBoardScreenState();
}

class _PuzzleBoardScreenState extends State<PuzzleBoardScreen>
    with WidgetsBindingObserver {
  static const _trayHeight = 100.0;
  static const _placementSound = 'chponk.mp3';
  final _player = AudioPlayer()..audioCache = AudioCache(prefix: 'music/');
  final _fieldKey = GlobalKey();
  final _view = TransformationController();
  ui.Image? _image;
  PuzzleGameController? _game;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_player.audioCache.load(_placementSound));
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final codec = await ui.instantiateImageCodec(
        await widget.assembly.photo.readAsBytes(),
      );
      try {
        final image = (await codec.getNextFrame()).image;
        if (!mounted) {
          image.dispose();
          return;
        }
        final game = PuzzleGameController(
          widget.assembly,
          photoRatio: image.width / image.height,
          onPieceLocked: () => unawaited(_player.play(AssetSource(_placementSound))),
        )..addListener(_refresh);
        setState(() {
          _image = image;
          _game = game;
        });
        if (WidgetsBinding.instance.lifecycleState ==
            AppLifecycleState.resumed) {
          game.resume();
        }
      } finally {
        codec.dispose();
      }
    } on Exception {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  void _refresh() => setState(() {});

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final game = _game;
    if (game == null || game.board.isComplete) return;
    if (state == AppLifecycleState.resumed) {
      game.resume();
    } else {
      unawaited(game.pause());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _game?.removeListener(_refresh);
    _game?.dispose();
    unawaited(_player.dispose());
    _view.dispose();
    _image?.dispose();
    super.dispose();
  }

  Widget _tile(int id, double scale, Rect photo, {bool locked = false}) {
    final grid = _game!.board.grid;
    final size =
        Size(photo.width / grid.columns, photo.height / grid.rows) * scale;
    final extent = size.longestSide * 1.52;
    return SizedBox.square(
      dimension: extent,
      child: CustomPaint(
        painter: PuzzleTilePainter(
          _image!,
          grid,
          id,
          size,
          _game!.board.pieceAt(id).rotation.index,
          locked,
        ),
      ),
    );
  }

  Widget _draggable(int id, double scale, Rect photo, Size field) {
    final tile = _tile(id, scale, photo);
    return LongPressDraggable<int>(
      data: id,
      maxSimultaneousDrags: 1,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: FractionalTranslation(
        translation: const Offset(-.5, -.5),
        child: ValueListenableBuilder(
          valueListenable: _view,
          builder: (context, transform, _) =>
              _tile(id, transform.getMaxScaleOnAxis(), photo),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0, child: tile),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onDoubleTap: () => _game!.rotatePiece(id, photo, field),
        child: tile,
      ),
    );
  }

  Widget _playArea(Size field) {
    final grid = _game!.board.grid;
    final image = _image!;
    final photo = const Alignment(0, -.28).inscribe(
      applyBoxFit(
        BoxFit.contain,
        Size(image.width.toDouble(), image.height.toDouble()),
        Size(field.width * .81, field.height * .82),
      ).destination,
      Offset.zero & field,
    );
    final board = _game!.board;
    final locked = board.pieces.where((piece) => piece.isLocked);
    final loose = board.pieces.where(
      (piece) => !piece.isLocked && piece.position != null,
    );
    final extent =
        math.max(photo.width / grid.columns, photo.height / grid.rows) * 1.52;
    final trayScale = math.min(1.0, 76 / extent);
    return Column(
      children: [
        Expanded(
          child: DragTarget<int>(
            onAcceptWithDetails: (details) {
              final box =
                  _fieldKey.currentContext!.findRenderObject()! as RenderBox;
              final point = _view.toScene(box.globalToLocal(details.offset));
              _game!.movePiece(
                details.data,
                Offset(
                  point.dx.clamp(0, field.width).toDouble(),
                  point.dy.clamp(0, field.height).toDouble(),
                ),
                photo,
                field,
              );
            },
            builder: (context, candidates, rejected) => SizedBox.expand(
              key: _fieldKey,
              child: InteractiveViewer(
                transformationController: _view,
                minScale: 1,
                maxScale: 4,
                boundaryMargin: const EdgeInsets.all(48),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned.fromRect(
                      rect: photo,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Opacity(
                          opacity: .24,
                          child: RawImage(image: image, fit: BoxFit.fill),
                        ),
                      ),
                    ),
                    for (final piece in [...locked, ...loose])
                      Positioned(
                        key: ValueKey(piece.id),
                        left:
                            (piece.slotId == null
                                ? piece.position!.dx * field.width
                                : grid
                                      .slotFor(piece.id)
                                      .center(photo, grid.cellSize(photo))
                                      .dx) -
                            extent / 2,
                        top:
                            (piece.slotId == null
                                ? piece.position!.dy * field.height
                                : grid
                                      .slotFor(piece.id)
                                      .center(photo, grid.cellSize(photo))
                                      .dy) -
                            extent / 2,
                        child: piece.slotId != null
                            ? IgnorePointer(
                                child: _tile(piece.id, 1, photo, locked: true),
                              )
                            : _draggable(piece.id, 1, photo, field),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        SizedBox(
          height: _trayHeight,
          child: ColoredBox(
            color: const Color(0xFFE3C8B3),
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              scrollDirection: Axis.horizontal,
              children: [
                for (var id = 0; id < widget.assembly.pieceCount; id++)
                  if (board.pieceAt(id).position == null &&
                      !board.pieceAt(id).isLocked)
                    Padding(
                      key: ValueKey(id),
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: Center(
                        child: _draggable(id, trayScale, photo, field),
                      ),
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _exit() async {
    await _game?.pause();
    if (mounted) Navigator.of(context).pop();
  }

  Widget _header(bool compact) => SizedBox(
    width: double.infinity,
    height: compact ? 76 : 150,
    child: Stack(
      alignment: Alignment.center,
      children: [
        PuzzleLogo(width: compact ? 88 : 170),
        Positioned(
          left: 36,
          child: IconButton.filled(
            tooltip: 'На главную',
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xFF78C5EB),
              foregroundColor: Colors.white,
            ),
            onPressed: _exit,
            icon: const Icon(Icons.home_outlined),
          ),
        ),
        if (_game?.saveFailed ?? false)
          Positioned(
            right: 12,
            child: IconButton(
              onPressed: _game!.save,
              tooltip: 'Повторить сохранение',
              icon: const Icon(Icons.save_outlined),
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: puzzleBackground,
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) => Column(
          children: [
            _header(constraints.maxHeight < 500),
            if (_game?.board.isComplete ?? false) const Text('Пазл собран'),
            Expanded(
              child: LayoutBuilder(
                builder: (context, play) {
                  if (_loadFailed) {
                    return const Center(
                      child: Text('Не удалось открыть фото.'),
                    );
                  }
                  if (_game == null) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (play.maxHeight <= _trayHeight) {
                    return const SizedBox.shrink();
                  }
                  return _playArea(
                    Size(play.maxWidth, play.maxHeight - _trayHeight),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
