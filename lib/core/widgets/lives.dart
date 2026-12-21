import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'pebble.dart';

/// Vies restantes, sous forme de galets jade.
class LivesView extends StatelessWidget {
  const LivesView({super.key, required this.lives, required this.max});

  final int lives;
  final int max;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$lives vies sur $max',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < max; i++)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: AnimatedScale(
              scale: i < lives ? 1 : 0.8,
              duration: const Duration(milliseconds: 250),
              child: Pebble(
                size: 18,
                color: ZenColors.jade,
                edge: ZenColors.jadeDark,
                filled: i < lives,
              ),
            ),
          ),
      ],
    ),
  );
}
