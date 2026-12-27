import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'game_data.dart';
import 'puzzle_art.dart';
import 'puzzle_board_screen.dart';

class PuzzleSettingsScreen extends StatefulWidget {
  const PuzzleSettingsScreen({
    super.key,
    required this.photo,
    this.lives = 5,
    this.defaultPieceCount = 24,
    this.onStart,
    this.archivedAssembly,
    this.palette = PuzzlePalette.mint,
  });

  final XFile photo;
  final int lives;
  final int defaultPieceCount;
  final Future<ArchiveEntry> Function(int)? onStart;
  final ArchiveEntry? archivedAssembly;
  final PuzzlePalette palette;

  @override
  State<PuzzleSettingsScreen> createState() => _PuzzleSettingsScreenState();
}

class _PuzzleSettingsScreenState extends State<PuzzleSettingsScreen> {
  static const _pieceCounts = [24, 32, 64, 128, 256];
  static const _sliderGray = Color(0xFF6C7373);
  static const _sliderTrack = Color(0x2E000000);
  static const _headingStyle = TextStyle(
    color: Color(0xFF134697),
    fontFamily: 'Advaken Sans',
  );
  late final _availableCounts = _pieceCounts.contains(widget.archivedAssembly?.pieceCount)
      || widget.archivedAssembly == null
      ? _pieceCounts
      : ([..._pieceCounts, widget.archivedAssembly!.pieceCount]..sort());
  int get _savedCount => widget.archivedAssembly?.pieceCount ?? widget.defaultPieceCount;
  late int _pieceCountIndex = _availableCounts.contains(_savedCount)
      ? _availableCounts.indexOf(_savedCount)
      : 0;
  late Future<double> _photoRatio = _readAspectRatio(widget.photo);
  bool _isStarting = false;

  @override
  void didUpdateWidget(covariant PuzzleSettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.photo != oldWidget.photo) _photoRatio = _readAspectRatio(widget.photo);
  }

  Future<void> _start() async {
    if (_isStarting) return;
    setState(() => _isStarting = true);
    try {
      await _photoRatio;
      final assembly = widget.archivedAssembly ??
          await widget.onStart!(_availableCounts[_pieceCountIndex]);
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(builder: (_) => PuzzleBoardScreen(assembly: assembly)),
      );
      if (mounted) Navigator.of(context).pop();
    } on NoLivesException {
      if (mounted) _showMessage('Новая жизнь восстановится в течение 10 минут.');
    } on Exception {
      if (mounted) _showMessage('Не удалось создать сборку.');
    } finally {
      if (mounted) setState(() => _isStarting = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  String _formatUpdatedAt(DateTime timestamp) {
    final local = timestamp.toLocal();
    String twoDigits(int value) => value.toString().padLeft(2, '0');
    final date = '${twoDigits(local.day)}.${twoDigits(local.month)}.'
        '${twoDigits(local.year % 100)}';
    return '$date ${twoDigits(local.hour)}:${twoDigits(local.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: puzzleBackground,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: puzzleScreenWidth,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = isCompactPuzzleScreen(constraints.maxHeight);
                return Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: puzzleScreenHorizontalPadding,
                    vertical: compact
                        ? puzzleHeaderCompactTopPadding
                        : puzzleHeaderTopPadding,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: compact ? 56 : 126,
                        ),
                        child: PuzzleHeader(
                          compact: compact,
                          lives: widget.lives,
                          leading: IconButton(
                            tooltip: 'Домой',
                            onPressed: () => Navigator.of(context).pop(),
                            icon: Image.asset('maket/Кнопка Домой.png', width: 44),
                            padding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                      SizedBox(height: compact ? 8 : 24),
                      Flexible(child: _buildSettingsCard(context, compact)),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsCard(BuildContext context, bool compact) {
    final spacing = compact ? 4.0 : 10.0;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: widget.palette.panel,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Настройки',
              style: _headingStyle.copyWith(fontSize: 30),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: spacing),
            Flexible(
              child: Center(
                heightFactor: 1,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                child: _PhotoPreview(photo: widget.photo, aspectRatio: _photoRatio),
                ),
              ),
            ),
            SizedBox(height: spacing),
            Text(
              'Количество элементов',
              style: _headingStyle.copyWith(fontSize: 20),
              textAlign: TextAlign.center,
            ),
            LayoutBuilder(
              builder: (context, constraints) {
                final halfLabelWidth =
                    constraints.maxWidth / (2 * _availableCounts.length);
                return Column(
                  children: [
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackGap: 0,
                        trackHeight: 6,
                        trackShape: const RectangularSliderTrackShape(),
                        activeTrackColor: _sliderTrack,
                        inactiveTrackColor: _sliderTrack,
                        disabledActiveTrackColor: _sliderTrack,
                        disabledInactiveTrackColor: _sliderTrack,
                        disabledThumbColor: const Color(0x806C7373),
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 9,
                          disabledThumbRadius: 3,
                          elevation: 1,
                          pressedElevation: 1,
                        ),
                        overlayShape: SliderComponentShape.noOverlay,
                        tickMarkShape: SliderTickMarkShape.noTickMark,
                      ),
                      child: Slider(
                        padding: EdgeInsets.symmetric(
                          horizontal: halfLabelWidth,
                          vertical: 12,
                        ),
                        thumbColor: Colors.white,
                        min: 0,
                        max: (_availableCounts.length - 1).toDouble(),
                        divisions: _availableCounts.length - 1,
                        value: _pieceCountIndex.toDouble(),
                        semanticFormatterCallback: (value) =>
                            'Деталей: ${_availableCounts[value.round()]}',
                        onChanged: widget.archivedAssembly != null
                            ? null
                            : (value) {
                                setState(() => _pieceCountIndex = value.round());
                              },
                      ),
                    ),
                    Row(
                      children: [
                        for (final (index, count) in _availableCounts.indexed)
                          Expanded(
                            child: Text(
                              '$count',
                              textAlign: TextAlign.center,
                              style: _headingStyle.copyWith(
                                fontSize: index == _pieceCountIndex ? 24 : 20,
                                color: index == _pieceCountIndex
                                    ? const Color(0xFF134697)
                                    : _sliderGray,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
            SizedBox(height: spacing),
            if (widget.archivedAssembly case final assembly?) ...[
              Text(
                'Собрано: ${assembly.progress}%',
                style: _headingStyle.copyWith(fontSize: 13),
                textAlign: TextAlign.center,
              ),
              Text(
                'Последнее изменение: ${_formatUpdatedAt(assembly.updatedAt)}',
                style: _headingStyle.copyWith(fontSize: 12),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: spacing),
            ],
            FilledButton(
              onPressed: (widget.onStart == null && widget.archivedAssembly == null) || _isStarting ? null : _start,
              style: FilledButton.styleFrom(
                backgroundColor: widget.palette.button,
                foregroundColor: Colors.white,
                disabledBackgroundColor: widget.palette.button,
                disabledForegroundColor: Colors.white,
                minimumSize: const Size(176, 44),
                textStyle: const TextStyle(
                  fontFamily: 'Futura Now Headline',
                ),
              ),
              child: const Text('Играть'),
            ),
          ],
        ),
      ),
    );
  }
}

Future<double> _readAspectRatio(XFile photo) async {
    final buffer = kIsWeb
        ? await ui.ImmutableBuffer.fromUint8List(await photo.readAsBytes())
        : await ui.ImmutableBuffer.fromFilePath(photo.path);
    try {
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      try {
        return descriptor.width / descriptor.height;
      } finally {
        descriptor.dispose();
      }
    } finally {
      buffer.dispose();
    }
}

class _PhotoPreview extends StatelessWidget {
  const _PhotoPreview({required this.photo, required this.aspectRatio});

  final XFile photo;
  final Future<double> aspectRatio;

  Widget _message(String message) => Padding(
    padding: const EdgeInsets.all(16),
    child: Text(message, textAlign: TextAlign.center),
  );

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<double>(
      future: aspectRatio,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const AspectRatio(
            aspectRatio: 1,
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final ratio = snapshot.data;
        if (ratio == null) {
          return _message('Не удалось открыть выбранное фото.');
        }

        return AspectRatio(
          aspectRatio: ratio,
          child: Image(
            image: kIsWeb
                ? NetworkImage(photo.path)
                : FileImage(File(photo.path)),
            fit: BoxFit.contain,
            semanticLabel: 'Выбранное фото',
            errorBuilder: (_, _, _) =>
                _message('Не удалось открыть выбранное фото.'),
          ),
        );
      },
    );
  }
}
