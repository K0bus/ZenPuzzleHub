import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../engine/game_controller.dart';
import '../engine/game_session.dart';
import '../feedback/feedback_service.dart';
import '../progress/progress.dart';
import 'pebble.dart';
import 'reveal.dart';
import 'zen_ui.dart';

String formatDuration(Duration d) {
  final m = d.inMinutes;
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return '$m:$s';
}

/// Carte de fin de partie (victoire ou vies épuisées).
///
/// Les galets du logo tombent un à un ; à la victoire, les galets gagnés
/// s'envolent ensuite vers la pilule de [pillKey] et appellent [onLand] à
/// chaque arrivée avec la part de galets qu'ils apportent.
class GameOverlay extends StatefulWidget {
  const GameOverlay({
    super.key,
    required this.session,
    required this.controller,
    required this.reward,
    required this.onNext,
    required this.onRetry,
    required this.onHome,
    this.onNextDaily,
    this.pillKey,
    this.onLand,
  });

  final GameSession session;
  final GameController controller;
  final WinReward reward;
  final VoidCallback onNext;
  final VoidCallback onRetry;
  final VoidCallback onHome;

  /// Passe au défi du jour suivant ; `null` s'il n'en reste pas.
  final VoidCallback? onNextDaily;
  final GlobalKey? pillKey;
  final ValueChanged<int>? onLand;

  @override
  State<GameOverlay> createState() => _GameOverlayState();
}

class _GameOverlayState extends State<GameOverlay>
    with SingleTickerProviderStateMixin {
  /// Décalage des stats : après la chute des trois galets du logo.
  static const _statsDelay = Duration(milliseconds: 850);
  static const _flyDelay = Duration(milliseconds: 1600);
  static const _flyTime = Duration(milliseconds: 1000);
  static const _maxFlying = 6;

  final _tagKey = GlobalKey();
  final _timers = <Timer>[];
  late final AnimationController _fly;
  bool _reduced = false;
  bool _started = false;
  List<_Flight> _flights = const [];

  @override
  void initState() {
    super.initState();
    _fly = AnimationController(vsync: this, duration: _flyTime);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (_started) return;
    _started = true;
    if (!_reduced && widget.controller.status == GameStatus.won) {
      _timers.add(Timer(_flyDelay, _launch));
    }
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _fly.dispose();
    super.dispose();
  }

  Offset? _centerOf(GlobalKey? key, {double dx = 0}) {
    final box = key?.currentContext?.findRenderObject();
    final mine = context.findRenderObject();
    if (box is! RenderBox || mine is! RenderBox || !box.attached) return null;
    final global = box.localToGlobal(box.size.center(Offset.zero));
    return mine.globalToLocal(global) + Offset(dx, 0);
  }

  void _launch() {
    if (!mounted) return;
    final total = widget.reward.pebbles + widget.reward.bonus;
    // Si la cible est introuvable, on crédite d'un coup plutôt que de perdre
    // les galets à l'écran.
    final from = _centerOf(_tagKey, dx: 24);
    final to = _centerOf(widget.pillKey, dx: -30);
    if (total <= 0) return;
    if (from == null || to == null) {
      widget.onLand?.call(total);
      return;
    }
    final n = math.min(total, _maxFlying);
    final share = total ~/ n;
    final flights = [
      for (var i = 0; i < n; i++)
        _Flight(
          from: from,
          to: to,
          start: i * 0.07,
          amount: i == n - 1 ? total - share * (n - 1) : share,
          sway: (i.isEven ? 1 : -1) * (24.0 + 8 * (i % 3)),
        ),
    ];
    setState(() => _flights = flights);
    _fly.forward(from: 0);
    for (final f in flights) {
      final at = _flyTime * (f.start + _Flight.span);
      _timers.add(
        Timer(at, () {
          Haptics.tick();
          widget.onLand?.call(f.amount);
        }),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final controller = widget.controller;
    final reward = widget.reward;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final won = controller.status == GameStatus.won;
    final kind = session.kind;
    final statsDelay = _reduced ? Duration.zero : _statsDelay;
    Duration after(int i) => statsDelay + Duration(milliseconds: 140 * i);
    final muted = theme.textTheme.bodyLarge?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final card = ColoredBox(
      color: scheme.surface.withValues(alpha: 0.88),
      // Défile si la carte dépasse (petit écran, texte agrandi).
      child: Center(
        child: SingleChildScrollView(
          child: Reveal(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ZenCard(
                padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PebbleStack(
                      size: 72,
                      animate: true,
                      delay: const Duration(milliseconds: 150),
                      onLand: (_) => Haptics.tick(),
                    ),
                    const SizedBox(height: 20),
                    Reveal(
                      delay: _reduced
                          ? Duration.zero
                          : const Duration(milliseconds: 600),
                      child: Text(
                        won ? 'Bien joué' : 'Une pause',
                        style: theme.textTheme.headlineMedium,
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Annonce la fin de partie au lecteur d'écran.
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        won
                            ? (controller.perfect
                                  ? 'Sans la moindre erreur. Respire.'
                                  : kind.winMessage)
                            : kind.loseMessage,
                        textAlign: TextAlign.center,
                        style: muted,
                      ),
                    ),
                    if (won) ...[
                      const SizedBox(height: 24),
                      Wrap(
                        alignment: WrapAlignment.spaceEvenly,
                        crossAxisAlignment: WrapCrossAlignment.start,
                        spacing: 16,
                        runSpacing: 12,
                        children: [
                          Reveal(
                            delay: after(0),
                            child: _Stat(
                              value: Text(
                                formatDuration(controller.elapsed),
                                style: theme.textTheme.titleLarge,
                              ),
                              label: reward.record
                                  ? 'Meilleur temps !'
                                  : 'Temps',
                              highlight: reward.record,
                            ),
                          ),
                          Reveal(
                            delay: after(1),
                            child: _Stat(
                              value: RewardTag(
                                reward.pebbles + reward.bonus,
                                key: _tagKey,
                              ),
                              label: reward.bonus > 0
                                  ? 'dont ${reward.bonus} de défis'
                                  : 'Galets',
                            ),
                          ),
                          Reveal(
                            delay: after(2),
                            child: _Stat(
                              value: Text(
                                '+${reward.xp}',
                                style: theme.textTheme.titleLarge,
                              ),
                              label: 'XP',
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 28),
                    if (won && session.type == SessionType.free)
                      PrimaryButton(
                        label: 'Nouvelle grille',
                        icon: Icons.play_arrow_rounded,
                        onTap: widget.onNext,
                      ),
                    if (won && widget.onNextDaily != null)
                      PrimaryButton(
                        label: 'Défi suivant',
                        icon: Icons.arrow_forward_rounded,
                        onTap: widget.onNextDaily,
                      ),
                    if (!won)
                      PrimaryButton(
                        label: 'Recommencer',
                        icon: Icons.refresh_rounded,
                        onTap: widget.onRetry,
                      ),
                    const SizedBox(height: 10),
                    SecondaryButton(label: 'Accueil', onTap: widget.onHome),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    // Même structure avant et pendant le vol : sinon la carte est reconstruite
    // et ses animations d'apparition repartent de zéro.
    return Stack(
      fit: StackFit.expand,
      children: [
        card,
        IgnorePointer(
          child: AnimatedBuilder(
            animation: _fly,
            builder: (context, _) => Stack(
              clipBehavior: Clip.none,
              children: [for (final f in _flights) f.build(_fly.value)],
            ),
          ),
        ),
      ],
    );
  }
}

/// Un galet qui voyage du récapitulatif vers la pilule du haut.
class _Flight {
  const _Flight({
    required this.from,
    required this.to,
    required this.start,
    required this.amount,
    required this.sway,
  });

  /// Part de la durée totale occupée par un vol.
  static const span = 0.6;

  final Offset from;
  final Offset to;
  final double start;
  final int amount;
  final double sway;

  Widget build(double progress) {
    final raw = ((progress - start) / span).clamp(0.0, 1.0);
    if (raw <= 0 || raw >= 1) return const SizedBox.shrink();
    final t = Curves.easeInOutCubic.transform(raw);
    final base = Offset.lerp(from, to, t)!;
    // Arc latéral qui s'efface à l'arrivée.
    final pos = base + Offset(sway * math.sin(math.pi * t), 0);
    final scale = 1 - 0.35 * t;
    const size = 20.0;
    return Positioned(
      left: pos.dx - size / 2,
      top: pos.dy - size * 0.36,
      child: Opacity(
        opacity: raw > 0.85 ? (1 - raw) / 0.15 : 1,
        child: Transform.scale(
          scale: scale,
          child: const Pebble(size: size),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.value,
    required this.label,
    this.highlight = false,
  });

  final Widget value;
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        // Même hauteur pour tous, pour aligner les libellés.
        Stack(
          alignment: Alignment.center,
          children: [
            ExcludeSemantics(
              child: Text(' ', style: theme.textTheme.titleLarge),
            ),
            value,
          ],
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: highlight ? theme.colorScheme.secondary : null,
            fontWeight: highlight ? FontWeight.w600 : null,
          ),
        ),
      ],
    );
  }
}
