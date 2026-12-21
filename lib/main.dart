import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'game_data.dart';
import 'start_screen.dart';

void main() {
  runApp(const MyApp());
  if (!kIsWeb) unawaited(_initializeGameData());
}

Future<void> _initializeGameData() async {
  try {
    await GameDataRepository.instance.load();
  } on Exception catch (error) {
    debugPrint('Could not initialize game data: ${error.runtimeType}');
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Котопазлы',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
      ),
      home: const StartScreen(),
    );
  }
}
