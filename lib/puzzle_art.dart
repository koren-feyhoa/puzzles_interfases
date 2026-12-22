import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

const puzzleBackground = Color(0xFFFDF1E7);
const puzzleScreenWidth = 384.0;
const puzzleScreenHorizontalPadding = 20.0;
const puzzleHeaderTopPadding = 24.0;
const puzzleHeaderCompactTopPadding = 8.0;

bool isCompactPuzzleScreen(double height) => height < 480;

enum PuzzlePalette {
  purple(Color(0xFFD4D3FF), Color(0xFF9997FF)),
  mint(Color(0xFFA4EBD6), Color(0xFF48D5A8)),
  pink(Color(0xFFFFC9C9), Color(0xFFFF9797)),
  yellow(Color(0xFFFFE79F), Color(0xFFFFCF3B));

  const PuzzlePalette(this.panel, this.button);

  final Color panel;
  final Color button;
}

const _homeMockup = 'maket/Экран - _Главное окно_.png';

class PuzzleHeader extends StatelessWidget {
  const PuzzleHeader({
    super.key,
    required this.leading,
    this.lives = 5,
    this.compact = false,
  });

  final Widget leading;
  final int lives;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        SizedBox.square(dimension: 48, child: leading),
        Flexible(
          child: Semantics(
            label: 'Пазлы',
            child: PuzzleLogo(width: compact ? 75 : 170),
          ),
        ),
        Semantics(
          label: 'Запас жизней $lives из 5',
          excludeSemantics: true,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Image.asset(
                'maket/сердце.png',
                width: 48,
                height: 48,
                filterQuality: FilterQuality.none,
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '$lives',
                  style: const TextStyle(
                    color: Colors.white,
                    fontFamily: 'Advaken Sans',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class PuzzleLogo extends StatelessWidget {
  const PuzzleLogo({super.key, required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      'maket/Логотип.svg',
      width: width,
      height: width * 222 / 300,
      excludeFromSemantics: true,
    );
  }
}

// The exported frames include the illustrations. Clip to the artwork so the
// surrounding controls and text can be laid out independently.
class PuzzleArt extends StatelessWidget {
  const PuzzleArt.cat({super.key, required this.width});

  final double width;
  static const crop = Rect.fromLTWH(146, 226, 150, 196);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: width * crop.height / crop.width,
      child: FittedBox(
        child: SizedBox(
          width: crop.width,
          height: crop.height,
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: 430,
              maxWidth: 430,
              minHeight: 932,
              maxHeight: 932,
              child: Transform.translate(
                offset: -crop.topLeft,
                child: Image.asset(_homeMockup, excludeFromSemantics: true),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
