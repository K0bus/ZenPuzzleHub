import 'dart:async';
import 'dart:math' as math;
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/hub/game_routes.dart';
import '../engine/game_controller.dart';
import '../engine/game_session.dart';
import '../engine/saved_games.dart';
import '../feedback/feedback_service.dart';
import '../progress/progress.dart';
import '../progress/stats.dart';
import '../theme/app_theme.dart';
import '../tutorial/tutorial_button.dart';
import 'badge_toast.dart';
import 'game_overlay.dart';
import 'pebble.dart';
import 'zen_ui.dart';

/// Un outil propre au jeu, affiché sous le plateau.
class GameAction {
  const GameAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool active;
}

/// Habillage du plateau.
enum BoardFrame {
  /// Une carte qui occupe tout l'espace disponible.
  fill,

  /// Une carte ajustée au plateau.
  tight,

  /// Le plateau seul.
  none,
}

/// Affichage des vies.
enum LivesStyle { dots, bar, errors }

/// Écran de jeu commun : en-tête, vies, plateau, outils, fin de partie.
class GameScaffold extends ConsumerStatefulWidget {
  const GameScaffold({
    super.key,
    required this.session,
    required this.controller,
    required this.board,
    this.progress,
    this.help,
    this.actions,
    this.hintFirst = true,
    this.showRestart = true,
    this.bottom,
    this.frame = BoardFrame.tight,
    this.livesStyle = LivesStyle.dots,
    this.winDelay = Duration.zero,
  });

  final GameSession session;
  final GameController controller;
  final Widget board;

  /// Lignes de progression sous les vies, reconstruites à chaque coup.
  final WidgetBuilder? progress;

  /// Rappel discret de la manipulation, sous le plateau.
  final String? help;

  /// Outils propres au jeu, reconstruits à chaque coup.
  final List<GameAction> Function()? actions;

  /// Indice avant les outils du jeu (sinon après).
  final bool hintFirst;
  final bool showRestart;

  /// Commandes sous les outils (pavé numérique).
  final Widget? bottom;
  final BoardFrame frame;
  final LivesStyle livesStyle;

  /// Temps laissé au plateau pour sa célébration avant la carte de victoire
  /// (ignoré quand l'utilisateur réduit les animations).
  final Duration winDelay;

  @override
  ConsumerState<GameScaffold> createState() => _GameScaffoldState();
}

class _GameScaffoldState extends ConsumerState<GameScaffold>
    with WidgetsBindingObserver {
  /// Hauteur réservée au message (deux lignes de texte et ses marges).
  static const _bannerSlot = 84.0;

  GameStatus _lastStatus = GameStatus.playing;
  WinReward _reward = const WinReward();
  bool _endVisible = false;
  Timer? _endTimer;
  Timer? _badgeTimer;

  /// Pilule de galets de l'en-tête : cible des galets gagnés.
  final _pillKey = GlobalKey();

  /// Galets gagnés mais pas encore arrivés dans la pilule.
  int _pendingGain = 0;

  /// État à l'ouverture : une grille où rien n'a été joué n'est pas gardée.
  late final String _untouched;

  /// Dernière sauvegarde écrite : passer en arrière-plan puis revenir demande
  /// trois fois de suite la même.
  Map<String, dynamic>? _saved;
  String? _savedJson;

  bool _foreground = true;

  /// Vrai une fois « Recommencer » touché : cet écran reste monté le temps de
  /// la transition, mais sa partie ne doit plus être gardée.
  bool _restarted = false;

  @override
  void initState() {
    super.initState();
    _untouched = _stateOf(widget.controller);
    widget.controller.addListener(_onChange);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncClock();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncClock();
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _save();
    }
  }

  /// Le chrono ne compte que le temps passé devant le plateau : ni
  /// l'arrière-plan, ni un écran posé par-dessus (tutoriel).
  void _syncClock() {
    final visible = ModalRoute.isCurrentOf(context) ?? true;
    if (_foreground && visible) {
      widget.controller.resumeClock();
    } else {
      widget.controller.pauseClock();
    }
  }

  /// Ce que le joueur a fait, erreurs comprises : sinon quitter la partie
  /// rendrait les vies perdues.
  static String _stateOf(GameController c) =>
      jsonEncode([c.snapshot()['state'], c.mistakes, c.hintsUsed]);

  /// Garde la partie en cours, pour la reprendre plus tard.
  void _save() {
    final c = widget.controller;
    if (c.isOver || _restarted) return;
    final saves = ref.read(savedGamesProvider.notifier);
    if (c.resumed || _stateOf(c) != _untouched) {
      final game = c.snapshot();
      final json = jsonEncode(game);
      final slot = SavedGamesController.slot(
        widget.session.kind,
        widget.session.type,
      );
      final kept = ref.read(savedGamesProvider)[slot]?.session.saved;
      if (json == _savedJson && identical(kept, _saved)) return;
      _saved = game;
      _savedJson = json;
      saves.save(widget.session, game);
    } else if (widget.session.saved != null || _saved != null) {
      // Sauvegarde refusée (générateur modifié, données abîmées) : proposer
      // encore de la reprendre repartirait de zéro à chaque fois. Ou coups
      // gardés en arrière-plan, puis tous annulés.
      saves.discard(widget.session);
      _saved = null;
      _savedJson = null;
    }
  }

  /// Défi suivant de la même journée, après une victoire au défi du jour.
  VoidCallback? _nextDaily(Progress progress) {
    final date = widget.session.date;
    if (widget.session.type != SessionType.daily || date == null) return null;
    final kind = progress.nextDaily(widget.session.kind, date);
    if (kind == null) return null;
    return () => openNextDaily(context, GameSession.daily(kind, date));
  }

  void _restart() {
    // Grille gagnée, carte de victoire pas encore affichée : la rejouer
    // verserait ses récompenses une seconde fois.
    if (widget.controller.status == GameStatus.won) return;
    _restarted = true;
    ref.read(savedGamesProvider.notifier).discard(widget.session);
    replaceGame(context, widget.session.withSave(null));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _endTimer?.cancel();
    _badgeTimer?.cancel();
    widget.controller.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    final c = widget.controller;
    if (c.status == _lastStatus) return;
    _lastStatus = c.status;
    _endVisible = true;
    if (c.isOver) {
      ref.read(savedGamesProvider.notifier).discard(widget.session);
    }
    if (c.status == GameStatus.won) {
      Haptics.success();
      _reward = ref
          .read(progressProvider.notifier)
          .recordWin(
            widget.session,
            c.elapsed,
            perfect: c.perfect,
            hints: c.hintsUsed,
          );
      if (!MediaQuery.disableAnimationsOf(context)) {
        _pendingGain = _reward.pebbles + _reward.bonus;
      }
      if (widget.winDelay > Duration.zero &&
          !MediaQuery.disableAnimationsOf(context)) {
        _endVisible = false;
        _endTimer = Timer(widget.winDelay, () {
          if (mounted) setState(() => _endVisible = true);
        });
      }
      if (_reward.badges.isNotEmpty) {
        final ids = _reward.badges;
        _badgeTimer = Timer(const Duration(milliseconds: 1400), () {
          if (mounted) showBadgeToast(context, ids);
        });
      }
    } else if (c.status == GameStatus.lost) {
      Haptics.error();
      ref
          .read(statsProvider.notifier)
          .recordLoss(widget.session.kind, c.elapsed);
    }
  }

  void _onPebblesLanded(int amount) {
    if (!mounted) return;
    setState(() {
      _pendingGain = amount >= _pendingGain ? 0 : _pendingGain - amount;
    });
  }

  /// Copie de la pilule d'en-tête, placée à l'identique au-dessus du voile.
  List<Widget> _pillCopy(int count) {
    final box = _pillKey.currentContext?.findRenderObject();
    final mine = context.findRenderObject();
    if (box is! RenderBox || mine is! RenderBox || !box.attached) {
      return const [];
    }
    final at = mine.globalToLocal(box.localToGlobal(Offset.zero));
    return [
      Positioned(
        left: at.dx,
        top: at.dy,
        child: IgnorePointer(child: PebblePill(count: count)),
      ),
    ];
  }

  void _askHint() {
    final c = widget.controller;
    if (c.isOver) return;
    if (ref.read(progressProvider.notifier).spendHint()) {
      c.showHint();
    } else {
      Haptics.error();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Plus d'indice offert aujourd'hui, et pas assez de "
            'galets. Termine une grille pour en gagner.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(progressProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Construits une seule fois, hors du ListenableBuilder : un coup ne change
    // ni l'en-tête, ni l'aide, ni les cadres du plateau et du pavé.
    final helpLine = widget.help == null
        ? null
        : Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
            child: Text(
              widget.help!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          );
    // Le mode s'affiche en vert au-dessus du plateau, à côté des vies.
    final variantTag =
        widget.session.modeLabel.isNotEmpty &&
            widget.frame == BoardFrame.fill &&
            widget.livesStyle == LivesStyle.dots
        ? widget.session.modeLabel
        : null;
    // Le texte du plateau et du pavé suit la taille des cases, pas celle
    // des réglages d'accessibilité : sinon il déborde de ses cases.
    final board = MediaQuery.withNoTextScaling(child: widget.board);
    final header = ZenHeader(
      title: widget.session.kind.title,
      subtitle: variantTag == null
          ? widget.session.subtitle
          : widget.session.shortSubtitle,
      pebbles: progress.pebbles - _pendingGain,
      pillKey: _pillKey,
      action: TutorialButton(kind: widget.session.kind),
    );
    final bottom = widget.bottom == null
        ? null
        : MediaQuery.withNoTextScaling(child: widget.bottom!);
    final page = ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        final banner = c.hint?.message ?? c.message;
        final free = progress.freeHintsLeft;
        final hint = ToolButton(
          icon: Icons.lightbulb_outline_rounded,
          label: 'Indice',
          onTap: c.isOver ? null : _askHint,
          badge: CountBadge(
            child: free > 0
                ? Text('$free')
                : const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('$hintCost'),
                      SizedBox(width: 3),
                      Pebble(size: 10),
                    ],
                  ),
          ),
        );
        final tools = <ToolButton>[
          if (widget.hintFirst) hint,
          for (final a in widget.actions?.call() ?? const <GameAction>[])
            ToolButton(
              icon: a.icon,
              label: a.label,
              onTap: c.isOver ? null : a.onTap,
              active: a.active,
            ),
          if (!widget.hintFirst) hint,
          if (widget.showRestart)
            ToolButton(
              icon: Icons.refresh_rounded,
              label: 'Recommencer',
              onTap: _restart,
            ),
        ];
        final lives = c.maxLives == null
            ? null
            : switch (widget.livesStyle) {
                LivesStyle.bar => null,
                LivesStyle.dots => LivesDots(lives: c.lives!, max: c.maxLives!),
                LivesStyle.errors => LivesDots(
                  lives: c.lives!,
                  max: c.maxLives!,
                  label: 'Erreurs',
                  errors: true,
                ),
              };
        return Stack(
          children: [
            Scaffold(
              body: SafeArea(
                child: _MinHeight(
                  child: Column(
                    children: [
                      header,
                      Padding(
                        padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
                        child: Column(
                          children: [
                            if (lives != null || variantTag != null)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: Row(
                                  children: [
                                    if (variantTag != null)
                                      Flexible(
                                        child: Text(
                                          variantTag,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodyLarge
                                              ?.copyWith(
                                                color: scheme.secondary,
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                      ),
                                    const Spacer(),
                                    ?lives,
                                  ],
                                ),
                              ),
                            if (widget.progress != null)
                              widget.progress!(context),
                            if (c.maxLives != null &&
                                widget.livesStyle == LivesStyle.bar)
                              Padding(
                                padding: const EdgeInsets.only(top: 14),
                                child: ProgressLine(
                                  label: 'Vies',
                                  value: c.lives! / c.maxLives!,
                                  color: ZenColors.jade,
                                  trailing: '${c.lives}',
                                ),
                              ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 16, 14, 8),
                          child: switch (widget.frame) {
                            BoardFrame.fill => ZenCard(
                              padding: const EdgeInsets.all(14),
                              child: Center(child: board),
                            ),
                            BoardFrame.tight => Center(
                              child: ZenCard(
                                padding: const EdgeInsets.all(12),
                                child: board,
                              ),
                            ),
                            BoardFrame.none => Center(child: board),
                          },
                        ),
                      ),
                      // Place toujours réservée : le plateau ne bouge pas quand
                      // un message ou un indice apparaît.
                      SizedBox(
                        height: _bannerSlot,
                        child: Center(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            switchInCurve: Curves.easeOutCubic,
                            transitionBuilder: (child, animation) =>
                                FadeTransition(
                                  opacity: animation,
                                  child: SlideTransition(
                                    position: Tween(
                                      begin: const Offset(0, 0.15),
                                      end: Offset.zero,
                                    ).animate(animation),
                                    child: child,
                                  ),
                                ),
                            child: banner == null
                                ? KeyedSubtree(
                                    key: const ValueKey('help'),
                                    child: helpLine ?? const SizedBox.shrink(),
                                  )
                                : _Banner(
                                    key: ValueKey(banner),
                                    text: banner,
                                    isHint: c.hint != null,
                                    onClose: c.clearHint,
                                  ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
                        // Toujours une seule rangée, pour laisser la place au
                        // plateau : les outils rétrécissent sur un petit écran,
                        // les libellés longs gardant la plus large part.
                        child: _ToolRow(tools),
                      ),
                      if (bottom != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(10, 4, 10, 12),
                          child: bottom,
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                ignoring: !(c.isOver && _endVisible),
                child: AnimatedOpacity(
                  opacity: c.isOver && _endVisible ? 1 : 0,
                  duration: const Duration(milliseconds: 260),
                  child: c.isOver && _endVisible
                      ? Material(
                          type: MaterialType.transparency,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              GameOverlay(
                                session: widget.session,
                                controller: c,
                                reward: _reward,
                                pillKey: _pillKey,
                                onLand: _onPebblesLanded,
                                onNext: () =>
                                    replaceGame(context, widget.session.next()),
                                onNextDaily: _nextDaily(progress),
                                onRetry: _restart,
                                onHome: () => Navigator.of(context).pop(),
                              ),
                              // La pilule reste nette au-dessus du voile pour
                              // qu'on voie le compteur monter.
                              if (c.status == GameStatus.won)
                                ..._pillCopy(progress.pebbles - _pendingGain),
                            ],
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ),
          ],
        );
      },
    );
    return PopScope<Object?>(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _save();
      },
      child: page,
    );
  }
}

/// Les outils sous le plateau, tous de la même taille.
class _ToolRow extends StatelessWidget {
  const _ToolRow(this.tools);

  final List<ToolButton> tools;

  static const _gap = 6.0;

  static int _flex(ToolButton t) => math.max(7, t.label.length);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final room = box.maxWidth - _gap * (tools.length - 1);
      final parts = tools.fold(0, (sum, t) => sum + _flex(t));
      final size = math.min(56.0, room * 7 / parts);
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: _gap,
        children: [
          for (final t in tools) Flexible(flex: _flex(t), child: t.sized(size)),
        ],
      );
    },
  );
}

/// Hauteur minimale de l'écran de jeu : en dessous (paysage), la page défile
/// plutôt que de déborder.
class _MinHeight extends StatelessWidget {
  const _MinHeight({required this.child});

  final Widget child;

  static const _min = 520.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (!box.hasBoundedHeight || box.maxHeight >= _min) return child;
      return SingleChildScrollView(
        child: SizedBox(height: _min, child: child),
      );
    },
  );
}

class _Banner extends StatelessWidget {
  const _Banner({
    super.key,
    required this.text,
    required this.isHint,
    required this.onClose,
  });

  final String text;
  final bool isHint;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ZenCard(
        radius: 20,
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        color: isHint ? scheme.primaryContainer : scheme.surfaceContainer,
        borderColor: isHint ? scheme.primary.withValues(alpha: 0.5) : null,
        child: Row(
          children: [
            Icon(
              isHint ? Icons.lightbulb_rounded : Icons.spa_outlined,
              size: 20,
              color: isHint ? scheme.primary : scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 12),
            // Lu dès qu'il apparaît par un lecteur d'écran.
            Expanded(child: Semantics(liveRegion: true, child: Text(text))),
            if (isHint)
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
                onPressed: () {
                  Haptics.tap();
                  onClose();
                },
              )
            else
              const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}
