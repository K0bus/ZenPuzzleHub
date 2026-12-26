import 'package:material_ui/material_ui.dart';

import '../feedback/feedback_service.dart';
import '../progress/game_kind.dart';
import '../widgets/zen_ui.dart';
import 'demo_kit.dart';
import 'game_tutorial.dart';
import 'tutorial_registry.dart';

/// Ouvre le tutoriel du jeu dans une feuille du bas.
Future<void> showTutorial(BuildContext context, GameKind kind) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => SafeArea(child: TutorialPager(kind: kind)),
    );

/// Pager d'étapes : démo, titre, texte, pastilles, Précédent / Suivant /
/// Passer, puis « Compris » à la dernière étape.
///
/// Un seul [AnimationController] (en boucle) pilote toutes les démos ; il ne
/// tourne pas quand l'utilisateur réduit les animations.
class TutorialPager extends StatefulWidget {
  const TutorialPager({
    super.key,
    required this.kind,
    this.tutorial,
    this.onDone,
  });

  final GameKind kind;

  /// Surcharge pour les tests ; sinon `tutorialFor(kind)`.
  final GameTutorial? tutorial;

  /// Appelé par « Compris » et « Passer » ; par défaut ferme la feuille.
  final VoidCallback? onDone;

  @override
  State<TutorialPager> createState() => _TutorialPagerState();
}

class _TutorialPagerState extends State<TutorialPager>
    with SingleTickerProviderStateMixin {
  late final GameTutorial _tutorial =
      widget.tutorial ?? tutorialFor(widget.kind);
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: _tutorial.loop,
  );
  final _pages = PageController();
  int _page = 0;
  bool? _reduced;

  int get _last => _tutorial.steps.length - 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced == _reduced) return;
    _reduced = reduced;
    if (reduced) {
      _loop.stop();
    } else {
      _loop.repeat();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    _pages.dispose();
    super.dispose();
  }

  // Les boutons (Pressable) donnent déjà le retour haptique de toucher.
  void _go(int page) {
    final target = page.clamp(0, _last);
    if (_reduced ?? false) {
      _pages.jumpToPage(target);
    } else {
      _pages.animateToPage(
        target,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _done() {
    Haptics.tick();
    if (widget.onDone != null) {
      widget.onDone!();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reduced = _reduced ?? false;
    final isLast = _page == _last;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Comment jouer ?',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(widget.kind.title, style: theme.textTheme.headlineMedium),
          const SizedBox(height: 16),
          SizedBox(
            height: (MediaQuery.sizeOf(context).height * 0.42).clamp(
              200.0,
              340.0,
            ),
            child: PageView.builder(
              controller: _pages,
              itemCount: _tutorial.steps.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (context, i) {
                final step = _tutorial.steps[i];
                return SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (step.demo != null) ...[
                        DemoStage(
                          child: reduced
                              ? Builder(
                                  builder: (c) => step.demo!(c, step.restAt),
                                )
                              : AnimatedBuilder(
                                  animation: _loop,
                                  builder: (c, _) => step.demo!(c, _loop.value),
                                ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      Text(step.title, style: theme.textTheme.headlineSmall),
                      const SizedBox(height: 8),
                      Text(
                        step.text,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          _Dots(count: _tutorial.steps.length, index: _page),
          const SizedBox(height: 18),
          Row(
            children: [
              if (_page > 0) ...[
                Expanded(
                  child: SecondaryButton(
                    label: 'Précédent',
                    onTap: () => _go(_page - 1),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                flex: 2,
                child: PrimaryButton(
                  label: isLast ? 'Compris' : 'Suivant',
                  onTap: isLast ? _done : () => _go(_page + 1),
                ),
              ),
            ],
          ),
          if (!isLast)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: TextButton(onPressed: _done, child: const Text('Passer')),
            ),
        ],
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    final colors = DemoColors.of(context);
    return Semantics(
      label: 'Étape ${index + 1} sur $count',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: i == index ? 22 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: i == index ? colors.accent : colors.line,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
        ],
      ),
    );
  }
}
