import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'cat_photo_service.dart';
import 'game_data.dart';
import 'puzzle_art.dart';
import 'puzzle_settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.recoveredPhoto});

  final XFile? recoveredPhoto;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _repository = GameDataRepository.instance;
  bool _isPickingPhoto = false;
  bool _isLoadingCat = false;
  GameData? _data;
  Timer? _refillTimer;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) _refresh();
    final photo = widget.recoveredPhoto;
    if (photo != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openSettings(photo);
      });
    }
  }

  @override
  void dispose() {
    _refillTimer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final data = await _repository.load();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loadFailed = false;
      });
      _refillTimer?.cancel();
      final next = data.nextRefillAt;
      if (next != null) {
        _refillTimer = Timer(next.difference(DateTime.now()), _refresh);
      }
    } on Exception {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  Future<void> _openSettings(
    XFile photo, {
    PuzzleImageSource source = PuzzleImageSource.userPhoto,
  }) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => PuzzleSettingsScreen(
          photo: photo,
          lives: _data?.lives ?? 5,
          defaultPieceCount: _data?.defaultPieceCount ?? 24,
          onStart: kIsWeb
              ? null
              : (pieceCount) =>
                  _repository.startPhotoAssembly(photo, pieceCount, source: source),
        ),
      ),
    );
    if (mounted && !kIsWeb) await _refresh();
  }

  Future<void> _loadCat() async {
    if (_isLoadingCat) return;
    setState(() => _isLoadingCat = true);
    File? photo;
    try {
      photo = await CatPhotoService().fetchRandomPhoto();
      if (!mounted) return;
      await _openSettings(XFile(photo.path), source: PuzzleImageSource.catApi);
    } on Exception {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось загрузить котика. Попробуйте ещё раз.')),
      );
    } finally {
      if (mounted) setState(() => _isLoadingCat = false);
      if (photo != null) {
        try {
          await photo.delete();
          await photo.parent.delete();
        } on FileSystemException {
          // Temporary files can already have been removed by the system.
        }
      }
    }
  }

  Future<void> _pickPhoto() async {
    if (_isPickingPhoto) return;
    setState(() => _isPickingPhoto = true);
    try {
      final photo = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        requestFullMetadata: false,
      );
      if (mounted && photo != null) await _openSettings(photo);
    } on PlatformException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Не удалось выбрать фото. Попробуйте ещё раз.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isPickingPhoto = false);
    }
  }

  void _showUnavailable() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Пока недоступно')));
  }

  Future<void> _showRules(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.transparent,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xED8F7F72),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(48)),
        constraints: const BoxConstraints(maxWidth: 340),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        title: const Text(
          'Правила игры «Пазлы»',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white, fontSize: 21),
        ),
        scrollable: true,
        content: const Text(
          'Цель игры — положить все детали пазла на свои места.\n\n'
          'Жёлтая граница — деталь выбрана.\n'
          'Чёрная граница — деталь ещё не на своём месте.\n'
          'Без границы — деталь на своём месте.\n\n'
          '1. Используйте два пальца, чтобы изменить масштаб поля.\n'
          '2. Нажмите на деталь дважды, чтобы повернуть её на 90°.',
          style: TextStyle(color: Colors.white, fontSize: 16),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF796A5D),
              minimumSize: const Size(155, 44),
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Понятно'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: puzzleBackground,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = isCompactPuzzleScreen(constraints.maxHeight);
            return Center(
          child: SizedBox(
            width: puzzleScreenWidth,
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                puzzleScreenHorizontalPadding,
                compact
                    ? puzzleHeaderCompactTopPadding
                    : puzzleHeaderTopPadding,
                puzzleScreenHorizontalPadding,
                24,
              ),
              children: [
                PuzzleHeader(
                  compact: compact,
                  lives: _data?.lives ?? 5,
                  leading: IconButton(
                    tooltip: 'Правила игры',
                    style: IconButton.styleFrom(
                      backgroundColor: PuzzlePalette.yellow.button,
                      foregroundColor: Colors.white,
                      fixedSize: const Size.square(48),
                      shape: const CircleBorder(),
                    ),
                    onPressed: () => _showRules(context),
                    icon: const Text(
                      '?',
                      style: TextStyle(
                        color: Colors.white,
                        fontFamily: 'Unbounded',
                        fontSize: 22,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: PuzzlePalette.mint.panel,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: const Color(0xFFFCFCFC),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: Center(child: PuzzleArt.cat(width: 150)),
                          ),
                        ),
                        const SizedBox(height: 6),
                        _PuzzleButton(
                          color: PuzzlePalette.mint.button,
                          label: _isLoadingCat ? 'Загружаем котика…' : 'Собрать пазл с котиком',
                          onPressed: kIsWeb || _isLoadingCat ? null : _loadCat,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _PuzzleButton(
                        color: PuzzlePalette.purple.button,
                        label: 'Библиотека пазлов',
                        onPressed: _showUnavailable,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _PuzzleButton(
                        color: PuzzlePalette.yellow.button,
                        label: 'Собрать по своему фото',
                        onPressed: _isPickingPhoto ? null : _pickPhoto,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                _Archive(
                  entries: _data?.archive,
                  loadFailed: _loadFailed,
                  onOpen: (entry, palette) async {
                    await Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => PuzzleSettingsScreen(
                          photo: XFile(entry.photo.path),
                          lives: _data?.lives ?? 5,
                          archivedAssembly: entry,
                          palette: palette,
                        ),
                      ),
                    );
                    if (mounted) await _refresh();
                  },
                ),
              ],
            ),
          ),
            );
          },
        ),
      ),
    );
  }
}

class _PuzzleButton extends StatelessWidget {
  const _PuzzleButton({
    required this.color,
    required this.label,
    required this.onPressed,
  });

  final Color color;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        textStyle: const TextStyle(fontFamily: 'Futura Now Headline'),
        minimumSize: const Size(0, 52),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      ),
      child: Text(label, textAlign: TextAlign.center),
    );
  }
}

class _Archive extends StatelessWidget {
  const _Archive({
    required this.entries,
    required this.loadFailed,
    required this.onOpen,
  });

  final List<ArchiveEntry>? entries;
  final bool loadFailed;
  final void Function(ArchiveEntry, PuzzlePalette) onOpen;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Архив',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Color(0xFF134697),
            fontFamily: 'Advaken Sans',
            fontSize: 30,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        if (entries case final archive? when archive.isNotEmpty)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _archiveColumn(archive, 0)),
              const SizedBox(width: 10),
              Expanded(child: _archiveColumn(archive, 1)),
            ],
          )
        else
          DecoratedBox(
          decoration: BoxDecoration(
            color: PuzzlePalette.pink.panel,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              loadFailed ? 'Не удалось открыть архив.' :
                  entries == null && !kIsWeb ? 'Загрузка архива…' : 'В архиве пока нет пазлов.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ],
    );
  }

  Widget _archiveColumn(List<ArchiveEntry> entries, int firstIndex) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        for (var index = firstIndex; index < entries.length; index += 2)
          _tile(entries[index], PuzzlePalette.values[index % PuzzlePalette.values.length]),
      ],
    );
  }

  Widget _tile(ArchiveEntry entry, PuzzlePalette palette) {
    return _ArchiveTile(
      entry: entry,
      palette: palette,
      onTap: entry.completed ? null : () => onOpen(entry, palette),
    );
  }
}

class _ArchiveTile extends StatelessWidget {
  const _ArchiveTile({required this.entry, required this.palette, this.onTap});

  static const _grayscale = ColorFilter.matrix([
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0, 0, 0, 1, 0,
  ]);

  final ArchiveEntry entry;
  final PuzzlePalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final photo = Image.file(
      entry.photo,
      width: double.infinity,
      fit: BoxFit.fitWidth,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => const SizedBox(
        height: 72,
        child: Icon(Icons.image_not_supported_outlined),
      ),
    );
    return Semantics(
      label: entry.completed ? 'Пазл собран' : 'Собрано ${entry.progress}%',
      button: onTap != null,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: palette.panel,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
          padding: const EdgeInsets.all(5),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: entry.completed
                ? photo
                : Stack(
                    alignment: Alignment.center,
                    children: [
                      ColorFiltered(colorFilter: _grayscale, child: photo),
                      const Positioned.fill(
                        child: ColoredBox(color: Color(0xCFFFFFFF)),
                      ),
                      Text(
                        '${entry.progress}%',
                        style: const TextStyle(
                          color: Color(0xFF606060),
                          fontFamily: 'Advaken Sans',
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
          ),
          ),
        ),
      ),
    );
  }
}
