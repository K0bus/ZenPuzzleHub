import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/board_semantics.dart';
import '../../../core/widgets/effects_clock.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../../../core/widgets/zen_ui.dart';
import '../engine/mahjong_engine.dart';
import '../state/mahjong_controller.dart';
import 'mahjong_effects.dart';
import 'tile_face_painter.dart';

class MahjongScreen extends StatelessWidget {
  const MahjongScreen({super.key, required this.session});

  final GameSession session;

  @override
  Widget build(BuildContext context) => PuzzleLoader<MahjongPuzzle>(
    session: session,
    generate: MahjongEngine.generate,
    builder: (context, p) => _MahjongGame(session: session, puzzle: p),
  );
}

class _MahjongGame extends StatefulWidget {
  const _MahjongGame({required this.session, required this.puzzle});

  final GameSession session;
  final MahjongPuzzle puzzle;

  @override
  State<_MahjongGame> createState() => _MahjongGameState();
}

class _MahjongGameState extends State<_MahjongGame>
    with SingleTickerProviderStateMixin {
  late final MahjongController _c = MahjongController(
    widget.puzzle,
    widget.session.seed,
  )..resume(widget.session.saved);
  late final EffectsClock _clock = EffectsClock(this)
    ..continuous = () => _c.hint != null || _fx.liftBusy;
  late final MahjongEffects _fx = MahjongEffects(_clock, _c);
  int _beltMoves = 0;
  int _removeSeq = 0, _errorSeq = 0, _shuffleSeq = 0;
  bool _introPlayed = false;

  @override
  void initState() {
    super.initState();
    _c.addListener(_onChange);
    _clock.addListener(_fx.step);
  }

  void _onChange() {
    if (_c.beltMoves != _beltMoves) {
      _beltMoves = _c.beltMoves;
      _fx.belt();
    }
    if (_c.removeSeq != _removeSeq) {
      _removeSeq = _c.removeSeq;
      _fx.remove(_c.lastPair);
    }
    if (_c.errorSeq != _errorSeq) {
      _errorSeq = _c.errorSeq;
      _fx.error(_c.errorTile);
    }
    if (_c.shuffleSeq != _shuffleSeq) {
      _shuffleSeq = _c.shuffleSeq;
      _fx.intro(quick: true);
    }
    _clock.wake();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _clock.enabled = !MediaQuery.disableAnimationsOf(context);
    if (!_introPlayed) {
      _introPlayed = true;
      // Une partie reprise s'affiche telle quelle, sans rejouer la donne.
      if (!_c.resumed) _fx.intro();
    }
    _clock.wake();
  }

  @override
  void dispose() {
    _c.removeListener(_onChange);
    _clock.removeListener(_fx.step);
    _clock.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GameScaffold(
    session: widget.session,
    controller: _c,
    frame: BoardFrame.fill,
    winDelay: const Duration(milliseconds: 1100),
    progress: (_) => ProgressLine(
      label: '${_c.left ~/ 2} paires',
      value: 1 - _c.left / _c.present.length,
    ),
    board: _Board(c: _c, clock: _clock, fx: _fx),
    actions: () => [
      GameAction(
        icon: Icons.shuffle_rounded,
        label: 'Mélanger',
        active: _c.noMoves,
        onTap: _c.shuffle,
      ),
    ],
  );
}

/// Géométrie de l'affichage : position écran de chaque tuile.
class _Geometry {
  _Geometry(List<TileSlot> slots, Size box) {
    minX = slots.map((s) => s.x).reduce(math.min);
    minY = slots.map((s) => s.y).reduce(math.min);
    final spanX = (slots.map((s) => s.x).reduce(math.max) - minX) / 2 + 1;
    final spanY = (slots.map((s) => s.y).reduce(math.max) - minY) / 2 + 1;
    maxZ = slots.map((s) => s.z).reduce(math.max);
    const ratio = 1.3, depthFactor = 0.14;
    tileW = math.min(
      88.0,
      math.min(
        box.width / (spanX + maxZ * depthFactor + 0.2),
        box.height / (spanY * ratio + maxZ * depthFactor + 0.2),
      ),
    );
    tileH = tileW * ratio;
    depth = tileW * depthFactor;
    size = Size(
      spanX * tileW + (maxZ + 1) * depth,
      spanY * tileH + (maxZ + 1) * depth,
    );
  }

  late final int minX, minY, maxZ;
  late final double tileW, tileH, depth;
  late final Size size;

  Rect rect(TileSlot s) => Rect.fromLTWH(
    (s.x - minX) / 2 * tileW + (maxZ - s.z) * depth,
    (s.y - minY) / 2 * tileH + (maxZ - s.z) * depth,
    tileW,
    tileH,
  );
}

class _Board extends StatelessWidget {
  const _Board({required this.c, required this.clock, required this.fx});

  final MahjongController c;
  final EffectsClock clock;
  final MahjongEffects fx;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final slots = fx.slots;
      final geo = _Geometry(slots, box.biggest);
      return GestureDetector(
        // Chaque tuile a sa propre action (semanticsBuilder du peintre).
        excludeFromSemantics: true,
        onTapUp: (d) {
          int? top;
          for (final i in fx.order.reversed) {
            if (c.present[i] && geo.rect(slots[i]).contains(d.localPosition)) {
              top ??= i;
              // Tuiles libérées : un second appui atteint celle du dessous.
              if (c.released && c.selected == i) continue;
              c.tap(i);
              return;
            }
          }
          if (top != null) c.tap(top);
        },
        child: RepaintBoundary(
          // Un nouveau peintre à chaque coup, pour que les libellés
          // d'accessibilité suivent l'état.
          child: ListenableBuilder(
            listenable: c,
            builder: (context, _) => CustomPaint(
              size: geo.size,
              painter: _MahjongPainter(c, geo, fx, clock),
            ),
          ),
        ),
      );
    },
  );
}

class _MahjongPainter extends CustomPainter {
  _MahjongPainter(this.c, this.geo, this.fx, this.clock)
    : _spoken = [...c.present, ...c.faces, c.selected, c.released, c.hint],
      super(repaint: Listenable.merge([c, clock]));

  final MahjongController c;
  final _Geometry geo;
  final MahjongEffects fx;
  final EffectsClock clock;

  /// État lu par le lecteur d'écran : les libellés ne sont refaits que s'il
  /// change, jamais pendant une animation.
  final List<Object?> _spoken;

  @override
  void paint(Canvas canvas, Size size) {
    final slots = fx.slots;
    final hinted = c.hint?.cells ?? const <int>[];
    // Respiration douce des tuiles de l'indice.
    final breath = fx.hintBreath();
    // Avancée du glissement des tapis (1 : au repos).
    final slide = Curves.easeOutCubic.transform(fx.beltPhase());
    for (final i in fx.order) {
      if (!c.present[i]) continue;
      final intro = Curves.easeOutCubic.transform(fx.introProgress(i));
      if (intro <= 0) continue;
      final lift = fx.lift(i);
      var r = geo.rect(slots[i]);
      // Apparition : la tuile monte doucement à sa place.
      r = r.translate(0, (1 - intro) * geo.tileH * 0.22);
      // Erreur douce : une petite oscillation amortie.
      var warm = 0.0;
      final et = fx.errorPhase(i);
      if (et < 1) {
        r = r.translate(
          math.sin(et * math.pi * 5) * (1 - et) * geo.tileW * 0.05,
          0,
        );
        warm = 1 - et;
      }
      var faceColor = c.isFree(i)
          ? const Color(0xFFFBF7EE)
          : const Color(0xFFD9D3C4);
      if (hinted.contains(i)) {
        faceColor = Color.lerp(
          const Color(0xFFFFEFC2),
          const Color(0xFFFFDE8A),
          breath,
        )!;
      }
      faceColor = Color.lerp(faceColor, const Color(0xFFCDEFD9), lift)!;
      faceColor = Color.lerp(faceColor, const Color(0xFFF3D9C6), warm * 0.8)!;
      _tile(
        canvas,
        i,
        r,
        faceColor: faceColor,
        lift: lift,
        opacity: intro,
        selected: lift,
        slide: slide,
      );
    }
    _paintRemovals(canvas, slots, slide);
  }

  /// Les tuiles d'une paire retirée se rapprochent, s'illuminent et s'effacent.
  void _paintRemovals(Canvas canvas, List<TileSlot> slots, double slide) {
    for (final rm in fx.removals) {
      final t = clock.phase(rm.start, mahjongRemoveDur);
      final glow = Curves.easeOut.transform((t / 0.35).clamp(0.0, 1.0));
      final fade =
          1 - Curves.easeInCubic.transform(((t - 0.3) / 0.7).clamp(0.0, 1.0));
      final from = geo.rect(slots[rm.tile]);
      final to = geo.rect(slots[rm.toward]);
      final move = Curves.easeInOut.transform(t) * 0.35;
      var r = Rect.lerp(from, to, move)!;
      r = r.translate(0, -t * geo.tileH * 0.18);
      final scale = 1 + 0.06 * Curves.easeOut.transform(t);
      r = Rect.fromCenter(
        center: r.center,
        width: r.width * scale,
        height: r.height * scale,
      );
      _tile(
        canvas,
        rm.tile,
        r,
        faceColor: Color.lerp(
          const Color(0xFFFBF7EE),
          const Color(0xFFCDEFD9),
          glow,
        )!,
        lift: 1,
        opacity: fade.clamp(0.0, 1.0),
        selected: glow,
        slide: slide,
      );
    }
  }

  void _tile(
    Canvas canvas,
    int i,
    Rect r, {
    required Color faceColor,
    required double lift,
    required double opacity,
    required double selected,
    required double slide,
  }) {
    final radius = Radius.circular(geo.tileW * 0.14);
    final up = lift * geo.tileW * 0.06;
    final bounds = r.inflate(geo.tileW * 0.3);
    if (opacity < 1) {
      canvas.saveLayer(
        bounds,
        Paint()..color = Color.fromRGBO(0, 0, 0, opacity),
      );
    }
    if (lift > 0) {
      // Ombre portée douce sous la tuile soulevée.
      canvas.drawRRect(
        RRect.fromRectAndRadius(r.translate(0, up + geo.depth), radius),
        Paint()
          ..color = Color.fromRGBO(60, 50, 30, 0.22 * lift)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, geo.tileW * 0.08),
      );
    }
    r = r.translate(0, -up);
    final side = r.translate(geo.depth * 0.8, geo.depth * 0.8);
    canvas.drawRRect(
      RRect.fromRectAndRadius(side, radius),
      Paint()..color = const Color(0xFFB9A27A),
    );
    final face = RRect.fromRectAndRadius(r, radius);
    canvas.drawRRect(face, Paint()..color = faceColor);
    canvas.drawRRect(
      face,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xFFCDBB98),
    );
    final belt = c.beltOf[i];
    if (belt != null && slide < 1) {
      // La face arrive de la tuile voisine, en glissant.
      canvas.save();
      canvas.clipRRect(face);
      final dx = (1 - slide) * geo.tileW * (belt ? -1 : 1);
      paintTileFace(canvas, r.translate(dx, 0), c.faces[i]);
      canvas.restore();
    } else {
      paintTileFace(canvas, r, c.faces[i]);
    }
    if (belt != null) {
      canvas.drawRRect(
        face.deflate(1),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = ZenColors.jade,
      );
      final s = geo.tileW * 0.09;
      final o = r.topLeft + Offset(geo.tileW * 0.16, geo.tileW * 0.16);
      canvas.drawPath(
        Path()
          ..moveTo(o.dx + (belt ? 0 : s), o.dy - s)
          ..lineTo(o.dx + (belt ? s : 0), o.dy)
          ..lineTo(o.dx + (belt ? 0 : s), o.dy + s),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..color = ZenColors.jadeDark,
      );
    }
    if (selected > 0) {
      canvas.drawRRect(
        face,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = ZenColors.jadeDark.withValues(alpha: selected),
      );
    }
    if (opacity < 1) canvas.restore();
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) {
    final slots = fx.slots;
    final hinted = c.hint?.cells ?? const <int>[];
    // Les tuiles se posent à la demi-case près : « ligne 2,5 ».
    String at(int half) => '${half ~/ 2 + 1}${half.isOdd ? ',5' : ''}';
    return [
      // Dans l'ordre du dessin : la tuile du dessus reçoit le toucher.
      for (final i in fx.order)
        if (c.present[i])
          boardNode(
            geo.rect(slots[i]),
            [
              tileFaceName(c.faces[i]),
              c.isFree(i) ? 'libre' : 'bloquée',
              if (c.beltOf[i] case final toRight?)
                'tapis vers la ${toRight ? 'droite' : 'gauche'}',
              'ligne ${at(slots[i].y - geo.minY)}',
              'colonne ${at(slots[i].x - geo.minX)}',
              if (geo.maxZ > 0) 'étage ${slots[i].z + 1}',
              if (hinted.contains(i)) 'indice',
            ].join(', '),
            selected: c.selected == i,
            onTap: () => c.tap(i),
          ),
    ];
  };

  @override
  bool shouldRebuildSemantics(_MahjongPainter old) =>
      old.c != c ||
      old.geo.size != geo.size ||
      !listEquals(old._spoken, _spoken);

  @override
  bool shouldRepaint(_MahjongPainter old) =>
      old.c != c ||
      old.fx != fx ||
      old.clock != clock ||
      old.geo.tileW != geo.tileW ||
      old.geo.size != geo.size;
}
