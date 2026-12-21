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
  Future<void> _pending = Future.value();

  Future<T> _run<T>(Future<T> Function(File file, _Json json, DateTime now) operation) {
    final result = _pending.then((_) async {
      final directory = await _directory();
      await directory.create(recursive: true);
      final file = File('${directory.path}/game_data.json');
      final exists = await file.exists();
      final json = exists ? jsonDecode(await file.readAsString()) as _Json : _initialData();
      if (json['schemaVersion'] != _schemaVersion) {
        throw const FormatException('Unsupported game_data.json schema version');
      }
      final now = _clock().toUtc();
      if (_restoreLives(json, now) || !exists) await _write(file, json);
      return operation(file, json, now);
    });
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<GameData> load() => _run((file, json, _) async {
    final lives = json['lives'] as _Json;
    final images = {
      for (final image in (json['images'] as List).cast<_Json>())
        image['id']: image['path'],
    };
    final archive = [
      for (final assembly in (json['assemblies'] as List).cast<_Json>())
        ArchiveEntry._(
          assembly,
          File('${file.parent.path}/${images[assembly['imageId']]}'),
        ),
    ]..sort((a, b) {
      final order = b.updatedAt.compareTo(a.updatedAt);
      return order == 0 ? b.id.compareTo(a.id) : order;
    });
    return GameData(
      lives: lives['current'] as int,
      maxLives: lives['max'] as int,
      nextRefillAt: _date(lives['nextRefillAt']),
      defaultPieceCount: (json['settings'] as _Json)['defaultPieceCount'] as int,
      archive: List.unmodifiable(archive),
    );
  });

  Future<void> startPhotoAssembly(XFile photo, int pieceCount) {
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
        (json['images'] as List).add({
          'id': imageId, 'source': 'userPhoto', 'path': relativePath,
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
    'lives': {'current': _maxLives, 'max': _maxLives, 'nextRefillAt': null},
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
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(const JsonEncoder.withIndent('  ').convert(json), flush: true);
    await temporary.rename(file.path);
  }
}
