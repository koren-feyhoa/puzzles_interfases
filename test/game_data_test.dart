import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:puzzles/game_data.dart';

void main() {
  test('Ignores partial writes and restores the previous committed state', () async {
    final directory = await Directory.systemTemp.createTemp();
    addTearDown(() => directory.delete(recursive: true));
    final now = DateTime.utc(2026, 12, 1);
    final first = GameDataRepository(directory: () async => directory, clock: () => now);
    final second = GameDataRepository(directory: () async => directory, clock: () => now);
    final photo = XFile('maket/сердце.png');
    final primary = File('${directory.path}/game_data.json');
    final backup = File('${primary.path}.bak');

    await Future.wait([
      first.startPhotoAssembly(photo, 24),
      second.startPhotoAssembly(photo, 32),
    ]);
    final committed = await primary.readAsString();
    final previous = await backup.readAsString();
    await File('${primary.path}.tmp').writeAsString('{"schemaVersion":');
    await File('${backup.path}.tmp').writeAsString('{"schemaVersion":');
    expect((await second.load()).lives, 3);
    expect(await primary.readAsString(), committed);

    await primary.writeAsString('{"schemaVersion":1,"lives":null}');
    final recovered = await second.load();
    expect(recovered.lives, 4);
    expect(recovered.archive.single.pieceCount, 24);
    expect(await recovered.archive.single.photo.exists(), isTrue);
    expect(await primary.readAsString(), previous);
    expect(await backup.readAsString(), previous);

    await primary.writeAsString('{');
    await backup.writeAsString('{');
    await expectLater(first.load(), throwsFormatException);
    expect(await primary.readAsString(), '{');
    expect(await backup.readAsString(), '{');
  });

  test('Persists progress and restores lives across repository instances', () async {
    final directory = await Directory.systemTemp.createTemp();
    addTearDown(() => directory.delete(recursive: true));
    var now = DateTime.utc(2026, 12, 1);
    final repository = GameDataRepository(directory: () async => directory, clock: () => now);
    final photo = XFile('maket/сердце.png');
    final jsonFile = File('${directory.path}/game_data.json');
    expect(await jsonFile.exists(), isFalse);
    expect((await repository.load()).lives, 5);
    final initial = jsonDecode(await jsonFile.readAsString()) as Map<String, dynamic>;
    expect(initial, {
      'schemaVersion': 1,
      'lives': {'current': 5, 'max': 5, 'nextRefillAt': null},
      'settings': {'defaultPieceCount': 24},
      'images': [],
      'assemblies': [],
    });

    await repository.startPhotoAssembly(photo, 4);
    final first = (await repository.load()).archive.single;
    await repository.saveProgress(first.id, [
      const PiecePosition(pieceId: 0, x: 0.1, y: 0.2, quarterTurns: 0, slotId: 0),
      const PiecePosition(pieceId: 1, x: 0.6, y: 0.8, quarterTurns: 2),
    ], const Duration(seconds: 30));

    now = now.add(const Duration(minutes: 3));
    await repository.startPhotoAssembly(photo, 1);
    final second = (await repository.load()).archive.first;
    await repository.saveProgress(second.id, [
      const PiecePosition(pieceId: 0, x: 0, y: 0, quarterTurns: 0, slotId: 0),
    ], const Duration(seconds: 5));

    now = now.add(const Duration(minutes: 7));
    final reopened = GameDataRepository(directory: () async => directory, clock: () => now);
    final data = await reopened.load();
    expect(data.lives, 4);
    expect(data.defaultPieceCount, 1);
    expect(data.archive.map((entry) => entry.progress), [100, 25]);
    expect(data.archive.first.completed, isTrue);
    expect(data.archive.last.pieces.last.x, 0.6);
    expect(data.archive.last.pieces.last.quarterTurns, 2);
    final stored = jsonDecode(await jsonFile.readAsString()) as Map<String, dynamic>;
    final paths = (stored['images'] as List)
        .map((image) => (image as Map<String, dynamic>)['path'] as String);
    for (final path in paths) {
      expect(path, startsWith('images/'));
      expect(await File('${directory.path}/$path').readAsBytes(), await photo.readAsBytes());
    }

    now = now.add(const Duration(minutes: 10));
    final full = await reopened.load();
    expect(full.lives, 5);
    expect(full.nextRefillAt, isNull);
  });
}
