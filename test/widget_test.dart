import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'package:puzzles/main.dart';
import 'package:puzzles/puzzle_settings_screen.dart';

void main() {
  testWidgets('Start opens the home screen', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text('Начать'));
    await tester.pumpAndSettle();

    expect(find.text('Собрать по своему фото'), findsOneWidget);
  });

  testWidgets('Settings show the selected photo and update the piece count', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 420));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final previewFinder = find.byWidgetPredicate(
      (widget) => widget is Image && widget.semanticLabel == 'Выбранное фото',
    );
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: PuzzleSettingsScreen(photo: XFile('maket/сердце.png')),
        ),
      );
      final deadline = DateTime.now().add(const Duration(seconds: 3));
      while (previewFinder.evaluate().isEmpty &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await tester.pump();
      }
    });
    final preview = tester.widget<Image>(previewFinder);
    expect((preview.image as FileImage).file.path, 'maket/сердце.png');
    expect(preview.fit, BoxFit.contain);
    expect(tester.getRect(previewFinder).center.dx, closeTo(180, 0.1));
    expect(find.byType(Scrollable), findsNothing);
    expect(tester.getRect(find.text('Играть')).bottom, lessThan(420));

    final slider = find.byType(Slider);
    final original = tester.widget<Slider>(slider);
    final selectedColor = tester.widget<Text>(find.text('24')).style!.color;
    final unselectedColor = tester.widget<Text>(find.text('64')).style!.color;
    expect(original.value, 0);
    expect(original.activeColor, original.inactiveColor);
    expect(selectedColor, const Color(0xFF134697));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getRect(slider).center);
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(slider).value, 2);
    expect(tester.widget<Text>(find.text('64')).style!.color, selectedColor);
    expect(tester.widget<Text>(find.text('24')).style!.color, unselectedColor);
  });
}
