import 'package:material_ui/material_ui.dart';

import '../feedback/feedback_service.dart';
import '../progress/game_kind.dart';
import '../widgets/zen_ui.dart';
import 'tutorial_screen.dart';

/// Bouton « ? » carré qui ouvre le tutoriel du jeu.
class TutorialButton extends StatelessWidget {
  const TutorialButton({super.key, required this.kind, this.size = 48});

  final GameKind kind;
  final double size;

  @override
  Widget build(BuildContext context) => SquareButton(
    icon: Icons.help_outline_rounded,
    tooltip: 'Comment jouer ?',
    size: size,
    onTap: () {
      Haptics.tap();
      showTutorial(context, kind);
    },
  );
}
