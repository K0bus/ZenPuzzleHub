import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../engine/game_session.dart';
import 'pebble.dart';
import 'zen_ui.dart';

/// Génère la grille hors du fil d'affichage, puis construit le jeu.
class PuzzleLoader<T> extends StatefulWidget {
  const PuzzleLoader({
    super.key,
    required this.session,
    required this.generate,
    required this.builder,
  });

  final GameSession session;

  /// Fonction de génération : doit être statique ou de premier niveau.
  final T Function(GameSession session) generate;
  final Widget Function(BuildContext context, T puzzle) builder;

  @override
  State<PuzzleLoader<T>> createState() => _PuzzleLoaderState<T>();
}

class _PuzzleLoaderState<T> extends State<PuzzleLoader<T>> {
  late final Future<T> _future = compute(widget.generate, widget.session);

  Widget _frame(BuildContext context, Widget child) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                SquareButton(
                  icon: Icons.chevron_left_rounded,
                  tooltip: 'Retour',
                  onTap: () => Navigator.of(context).maybePop(),
                ),
                const SizedBox(width: 18),
                Text(
                  widget.session.kind.title,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ],
            ),
          ),
          Expanded(child: Center(child: child)),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: _future,
    builder: (context, snap) {
      if (snap.hasData) return widget.builder(context, snap.data as T);
      if (snap.hasError) {
        return _frame(
          context,
          const Padding(
            padding: EdgeInsets.all(32),
            child: Text(
              'Impossible de générer ce plateau. Reviens en arrière et relance.',
              textAlign: TextAlign.center,
            ),
          ),
        );
      }
      return _frame(
        context,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const PebbleStack(size: 56),
            const SizedBox(height: 16),
            Text(
              'Préparation de la grille…',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    },
  );
}
