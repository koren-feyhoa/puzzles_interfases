import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

typedef _Json = Map<String, dynamic>;

class PiecePosition {
  const PiecePosition({
    required this.pieceId,
    required this.x,
    required this.y,
    required this.quarterTurns,
    this.slotId,
  });

  final int pieceId;
  final double x;
  final double y;
  final int quarterTurns;
  final int? slotId;

  factory PiecePosition._fromJson(_Json json) => PiecePosition(
    pieceId: json['pieceId'] as int,
    x: (json['x'] as num).toDouble(),
    y: (json['y'] as num).toDouble(),
    quarterTurns: json['quarterTurns'] as int,
    slotId: json['slotId'] as int?,
  );

  _Json _toJson() => {
    'pieceId': pieceId,
    'x': x,
    'y': y,
    'quarterTurns': quarterTurns,
    'slotId': slotId,
  };
}

class ArchiveEntry {
  ArchiveEntry._(_Json json, this.photo)
    : id = json['id'] as String,
      pieceCount = json['pieceCount'] as int,
      updatedAt = DateTime.parse(json['updatedAt'] as String),
      layoutSeed = json['layoutSeed'] as int,
      layoutVersion = json['layoutVersion'] as int,
      elapsedSeconds = json['elapsedSeconds'] as int,
      completed = json['status'] == 'completed',
      pieces = List.unmodifiable(
        (json['pieces'] as List).cast<_Json>().map(PiecePosition._fromJson),
      );

  final String id;
  final File photo;
  final int pieceCount;
  final DateTime updatedAt;
  final int layoutSeed;
  final int layoutVersion;
  final int elapsedSeconds;
  final bool completed;
  final List<PiecePosition> pieces;

  int get progress => completed
      ? 100
      : pieces.where((piece) => piece.slotId != null).length * 100 ~/ pieceCount;
}

class GameData {
  const GameData({
    required this.lives,
    required this.maxLives,
    required this.nextRefillAt,
    required this.defaultPieceCount,
    required this.archive,
  });

  final int lives;
  final int maxLives;
  final DateTime? nextRefillAt;
  final int defaultPieceCount;
  final List<ArchiveEntry> archive;
}

class NoLivesException implements Exception {
  const NoLivesException();
}

enum PuzzleImageSource { userPhoto, catApi }

class _UnsupportedGameDataVersion implements Exception {
  const _UnsupportedGameDataVersion();
}

class GameDataRepository {
  GameDataRepository({Future<Directory> Function()? directory, DateTime Function()? clock})
    : _directory = directory ?? getApplicationSupportDirectory,
      _clock = clock ?? DateTime.now;

  static final instance = GameDataRepository();
  static const _refillInterval = Duration(minutes: 10);
  static const _maxLives = 5;
  static const _schemaVersion = 1;
  final Future<Directory> Function() _directory;
  final DateTime Function() _clock;
  final Random _random = Random.secure();
  static Future<void> _pending = Future.value();

  Future<T> _run<T>(Future<T> Function(File file, _Json json, DateTime now) operation) {
    final result = _pending.then((_) async {
      final directory = await _directory();
      await directory.create(recursive: true);
      final file = File('${directory.path}/game_data.json');
      final json = await _readOrRecover(file);
      final now = _clock().toUtc();
      if (_restoreLives(json, now)) await _write(file, json);
      return operation(file, json, now);
    });
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<GameData> load() =>
      _run((file, json, _) async => _decodeState(file, json));

  static GameData _decodeState(File file, _Json json) {
    final lives = json['lives'] as _Json;
    final current = lives['current'] as int;
    final maximum = lives['max'] as int;
    final nextRefillAt = _date(lives['nextRefillAt']);
    final defaultPieceCount = (json['settings'] as _Json)['defaultPieceCount'] as int;
    if (maximum <= 0 || current < 0 || current > maximum ||
        (current < maximum && nextRefillAt == null) || defaultPieceCount <= 0) {
      throw const FormatException('Invalid game settings or lives');
    }
    final images = {
      for (final image in (json['images'] as List).cast<_Json>())
        image['id'] as String: image['path'] as String,
    };
    final archive = [
      for (final assembly in (json['assemblies'] as List).cast<_Json>())
        ArchiveEntry._(
          assembly,
          File('${file.parent.path}/${images[assembly['imageId'] as String]!}'),
        ),
    ]..sort((a, b) {
      final order = b.updatedAt.compareTo(a.updatedAt);
      return order == 0 ? b.id.compareTo(a.id) : order;
    });
    if (archive.any((entry) => entry.pieceCount <= 0)) {
      throw const FormatException('Invalid piece count');
    }
    return GameData(
      lives: current,
      maxLives: maximum,
      nextRefillAt: nextRefillAt,
      defaultPieceCount: defaultPieceCount,
      archive: List.unmodifiable(archive),
    );
  }

  Future<ArchiveEntry> startPhotoAssembly(
    XFile photo,
    int pieceCount, {
    PuzzleImageSource source = PuzzleImageSource.userPhoto,
  }) {
    if (pieceCount <= 0) throw ArgumentError.value(pieceCount, 'pieceCount');
    return _run((file, json, now) async {
      final lives = json['lives'] as _Json;
      final current = lives['current'] as int;
      if (current == 0) throw const NoLivesException();
      final id = '${now.microsecondsSinceEpoch}-${_random.nextInt(1 << 32)}';
      final imageId = 'photo:$id';
      final relativePath = 'images/$id';
      final saved = File('${file.parent.path}/$relativePath');
      await saved.parent.create(recursive: true);
      try {
        await photo.saveTo(saved.path);
        final imageFile = await saved.open(mode: FileMode.append);
        try {
          await imageFile.flush();
        } finally {
          await imageFile.close();
        }
        (json['images'] as List).add({
          'id': imageId, 'source': source.name, 'path': relativePath,
        });
        (json['assemblies'] as List).add({
          'id': 'assembly:$id',
          'imageId': imageId,
          'pieceCount': pieceCount,
          'layoutVersion': 1,
          'layoutSeed': _random.nextInt(1 << 32),
          'updatedAt': now.toIso8601String(),
          'status': 'inProgress',
          'elapsedSeconds': 0,
          'pieces': <_Json>[],
        });
        lives['current'] = current - 1;
        lives['nextRefillAt'] ??= now.add(_refillInterval).toIso8601String();
        (json['settings'] as _Json)['defaultPieceCount'] = pieceCount;
        await _write(file, json);
        return _decodeState(file, json).archive.firstWhere(
          (entry) => entry.id == 'assembly:$id',
        );
      } catch (_) {
        if (await saved.exists()) await saved.delete();
        rethrow;
      }
    });
  }

  // Coordinates use the game board's coordinate system, independent of screen size.
  Future<void> saveProgress(String id, List<PiecePosition> pieces, Duration elapsed) {
    return _run((file, json, now) async {
      final assembly = (json['assemblies'] as List).cast<_Json>().firstWhere(
        (assembly) => assembly['id'] == id,
      );
      if (assembly['status'] == 'completed') return;
      final count = assembly['pieceCount'] as int;
      final pieceIds = <int>{};
      final slots = <int>{};
      for (final piece in pieces) {
        final slot = piece.slotId;
        if (piece.pieceId < 0 || piece.pieceId >= count ||
            !pieceIds.add(piece.pieceId) || !piece.x.isFinite || !piece.y.isFinite ||
            piece.quarterTurns < 0 || piece.quarterTurns > 3 ||
            (slot != null && (slot != piece.pieceId || !slots.add(slot)))) {
          throw ArgumentError('Invalid piece position');
        }
      }
      assembly['pieces'] = pieces.map((piece) => piece._toJson()).toList();
      assembly['elapsedSeconds'] = max(0, elapsed.inSeconds);
      assembly['updatedAt'] = now.toIso8601String();
      if (slots.length == count) {
        assembly['status'] = 'completed';
        assembly['completedAt'] = now.toIso8601String();
      }
      await _write(file, json);
    });
  }

  static _Json _initialData() => {
    'schemaVersion': _schemaVersion,
    'lives': <String, dynamic>{
      'current': _maxLives,
      'max': _maxLives,
      'nextRefillAt': null,
    },
    'settings': {'defaultPieceCount': 24},
    'images': <_Json>[],
    'assemblies': <_Json>[],
  };

  static DateTime? _date(Object? value) =>
      value == null ? null : DateTime.parse(value as String);

  static bool _restoreLives(_Json json, DateTime now) {
    final lives = json['lives'] as _Json;
    final next = _date(lives['nextRefillAt']);
    if (next == null || now.isBefore(next)) return false;
    final intervals = now.difference(next).inSeconds ~/ _refillInterval.inSeconds + 1;
    final maximum = lives['max'] as int;
    final restored = min(maximum, (lives['current'] as int) + intervals);
    lives['current'] = restored;
    lives['nextRefillAt'] = restored == maximum
        ? null
        : next.add(_refillInterval * intervals).toIso8601String();
    return true;
  }

  static Future<void> _write(File file, _Json json) async {
    final previous = await _readText(file);
    _decodeDocument(file, previous);
    final next = _encode(json);
    _decodeDocument(file, next);
    // Keep the last committed version before replacing the primary file.
    await _replace(_backup(file), previous);
    await _replace(file, next);
  }

  static File _backup(File file) => File('${file.path}.bak');

  static String _encode(_Json json) =>
      const JsonEncoder.withIndent('  ').convert(json);

  static _Json _decodeDocument(File file, String contents) {
    try {
      final json = jsonDecode(contents) as _Json;
      final version = json['schemaVersion'] as int;
      if (version != _schemaVersion) throw const _UnsupportedGameDataVersion();
      _decodeState(file, json);
      return json;
    } on TypeError {
      throw const FormatException('Invalid game data structure');
    }
  }

  static Future<_Json> _readOrRecover(File file) async {
    final backup = _backup(file);
    if (await file.exists()) {
      try {
        final contents = await _readText(file);
        final json = _decodeDocument(file, contents);
        if (!await backup.exists()) await _replace(backup, contents);
        return json;
      } on FormatException {
        // Keep the damaged primary in place until the backup is validated.
        if (!await backup.exists()) rethrow;
      }
    } else if (!await backup.exists()) {
      final initial = _initialData();
      final contents = _encode(initial);
      await _replace(backup, contents);
      await _replace(file, contents);
      return initial;
    }

    final contents = await _readText(backup);
    final restored = _decodeDocument(backup, contents);
    await _replace(file, contents);
    return restored;
  }

  static Future<String> _readText(File file) async =>
      utf8.decode(await file.readAsBytes());

  static Future<void> _replace(File file, String contents) async {
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(contents, flush: true);
    await temporary.rename(file.path);
  }
}
