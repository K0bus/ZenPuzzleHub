import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../progress/game_kind.dart';
import '../storage/prefs_store.dart';
import 'tutorial_prefs.dart';
import 'tutorial_screen.dart';

/// Enveloppe un écran de jeu : à la toute première partie de ce jeu, ouvre le
/// tutoriel une fois (mémorisé en local, jamais envoyé). Il reste accessible
/// ensuite via « ? » ou « Comment jouer ? ».
class TutorialAutoOpen extends ConsumerStatefulWidget {
  const TutorialAutoOpen({super.key, required this.kind, required this.child});

  final GameKind kind;
  final Widget child;

  @override
  ConsumerState<TutorialAutoOpen> createState() => _TutorialAutoOpenState();
}

class _TutorialAutoOpenState extends ConsumerState<TutorialAutoOpen> {
  @override
  void initState() {
    super.initState();
    final store = ref.read(prefsStoreProvider);
    if (TutorialPrefs.seen(store, widget.kind)) return;
    TutorialPrefs.markSeen(store, widget.kind);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showTutorial(context, widget.kind);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
