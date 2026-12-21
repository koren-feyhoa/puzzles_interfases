import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'home_screen.dart';
import 'puzzle_art.dart';

class StartScreen extends StatefulWidget {
  const StartScreen({super.key});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  bool _isRestoringPhoto =
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    if (_isRestoringPhoto) _restorePhoto();
  }

  Future<void> _restorePhoto() async {
    try {
      final result = await ImagePicker().retrieveLostData();
      if (!mounted) return;
      final photo = result.files?.firstOrNull;
      if (photo != null) {
        _openHome(recoveredPhoto: photo);
      } else if (result.exception != null) {
        _showRestoreError();
      }
    } on PlatformException {
      if (mounted) _showRestoreError();
    } finally {
      if (mounted) setState(() => _isRestoringPhoto = false);
    }
  }

  void _showRestoreError() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Не удалось восстановить выбранное фото.')),
    );
  }

  void _openHome({XFile? recoveredPhoto}) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => HomeScreen(recoveredPhoto: recoveredPhoto),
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
            final width = constraints.maxWidth.clamp(0, 430).toDouble();

            return SingleChildScrollView(
              padding: EdgeInsets.only(
                top: constraints.maxHeight * 0.16,
                bottom: 24,
              ),
              child: Center(
                child: Column(
                  children: [
                    Semantics(
                      label: 'Пазлы',
                      child: PuzzleLogo(width: width * 0.7),
                    ),
                    SizedBox(height: constraints.maxHeight * 0.19),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: PuzzlePalette.purple.button,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(170, 56),
                        elevation: 3,
                        textStyle: const TextStyle(fontSize: 21),
                      ),
                      onPressed: _isRestoringPhoto ? null : () => _openHome(),
                      child: const Text('Начать'),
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
