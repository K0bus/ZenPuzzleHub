import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/engine/game_session.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/game_scaffold.dart';
import '../../../core/widgets/puzzle_loader.dart';
import '../../../core/widgets/zen_ui.dart';
import '../engine/mahjong_engine.dart';
import '../state/mahjong_controller.dart';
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
    with TickerProviderStateMixin {
  late final MahjongController _c = MahjongController(
    widget.puzzle,
    widget.session.seed,
  );
  late final _Anim _anim = _Anim(_c, this);

  /// Glissement des tapis roulants après chaque paire.
  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    value: 1,
  );
  int _beltMoves = 0;
  int _removeSeq = 0, _errorSeq = 0, _shuffleSeq = 0;
  bool _reduceMotion = false;
  bool _introPlayed = false;

  @override
  void initState() {
    super.initState();
    _c.addListener(_onChange);
  }

  void _onChange() {
    if (_c.beltMoves != _beltMoves) {
      _beltMoves = _c.beltMoves;
      if (!_reduceMotion) _slide.forward(from: 0);
    }
    if (_c.removeSeq != _removeSeq) {
      _removeSeq = _c.removeSeq;
      _anim.remove(_c.lastPair);
    }
    if (_c.errorSeq != _errorSeq) {
      _errorSeq = _c.errorSeq;
      _anim.error(_c.errorTile);
    }
    if (_c.shuffleSeq != _shuffleSeq) {
      _shuffleSeq = _c.shuffleSeq;
      _anim.intro(quick: true);
    }
    _anim.wake();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _anim.reduceMotion = _reduceMotion;
    if (!_introPlayed) {
      _introPlayed = true;
      _anim.intro();
    }
    if (_reduceMotion) _anim.wake();
  }

  @override
  void dispose() {
    _c.removeListener(_onChange);
    _anim.dispose();
    _slide.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GameScaffold(
    session: widget.session,
    controller: _c,
    frame: BoardFrame.fill,
    progress: (_) => ProgressLine(
      label: '${_c.left ~/ 2} paires',
      value: 1 - _c.left / _c.present.length,
    ),
    board: _Board(c: _c, slide: _slide, anim: _anim),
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

/// Une paire en train de disparaître.
class _Removal {
  _Removal(this.tile, this.toward, this.start);

  final int tile;

  /// Tuile partenaire, vers laquelle celle-ci se rapproche en s'effaçant.
  final int toward;
  final double start;
}

/// Anime le plateau : apparition, sélection, retrait d'une paire, erreur
/// douce. Tout est piloté par un seul ticker, arrêté dès que tout est calme.
class _Anim extends ChangeNotifier {
  _Anim(this.c, TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }

  static const introDelay = 0.5, introDur = 0.45;
  static const removeDur = 0.5, errorDur = 0.42;

  final MahjongController c;
  late final Ticker _ticker;
  bool reduceMotion = false;

  /// Temps écoulé, en secondes.
  double now = 0;
  double _last = 0;

  double introStart = -10;
  double introSpan = introDelay;
  final Map<int, double> level = {};
  final List<_Removal> removals = [];
  int? errorTile;
  double errorStart = -10;

  /// Respiration de l'indice : durée (3 périodes) puis repos.
  static const hintDur = 6 * math.pi / 3.2;
  double? hintStart;

  /// Rang d'apparition (0..1) de chaque tuile : du bas vers le haut.
  late final Map<int, double> introRank = () {
    final slots = c.slots;
    final order = List.generate(slots.length, (i) => i)
      ..sort((a, b) {
        final sa = slots[a], sb = slots[b];
        if (sa.z != sb.z) return sa.z - sb.z;
        if (sa.y != sb.y) return sa.y - sb.y;
        return sa.x - sb.x;
      });
    return {for (var k = 0; k < order.length; k++) order[k]: k / order.length};
  }();

  void intro({bool quick = false}) {
    if (reduceMotion) return;
    introStart = now;
    introSpan = quick ? introDelay * 0.4 : introDelay;
    wake();
  }

  /// Opacité d'apparition d'une tuile (1 : en place).
  double introProgress(int i) {
    final t =
        (now - introStart - introRank[i]! * introSpan) /
        (introSpan == introDelay ? introDur : introDur * 0.6);
    return Curves.easeOutCubic.transform(t.clamp(0.0, 1.0));
  }

  void remove(List<int> pair) {
    if (reduceMotion || pair.length < 2) return;
    removals
      ..add(_Removal(pair[0], pair[1], now))
      ..add(_Removal(pair[1], pair[0], now));
  }

  void error(int? tile) {
    if (reduceMotion || tile == null) return;
    errorTile = tile;
    errorStart = now;
  }

  bool get _busy =>
      now - introStart < introSpan + introDur ||
      removals.isNotEmpty ||
      now - errorStart < errorDur ||
      (hintStart != null && now - hintStart! < hintDur) ||
      level.entries.any((e) {
        final target = c.selected == e.key ? 1.0 : 0.0;
        return (e.value - target).abs() > 0.003;
      }) ||
      (c.selected != null && !(level[c.selected!] == 1.0));

  void wake() {
    if (c.hint == null) {
      hintStart = null;
    } else {
      hintStart ??= now;
    }
    if (reduceMotion) {
      // Sans animation : on place directement chaque chose à son état final.
      level.clear();
      if (c.selected != null) level[c.selected!] = 1;
      removals.clear();
      introStart = -10;
      notifyListeners();
      return;
    }
    if (_busy && !_ticker.isActive) {
      _last = 0;
      _ticker.start();
    }
  }

  void _tick(Duration elapsed) {
    final t = elapsed.inMicroseconds / 1e6;
    final dt = math.min(t - _last, 0.05);
    _last = t;
    now += dt;
    // Lissage exponentiel du soulèvement des tuiles (sélection).
    final k = 1 - math.exp(-dt * 16);
    final sel = c.selected;
    if (sel != null) level.putIfAbsent(sel, () => 0);
    for (final key in level.keys.toList()) {
      final target = key == sel ? 1.0 : 0.0;
      final v = level[key]! + (target - level[key]!) * k;
      if (target == 0 && v < 0.003) {
        level.remove(key);
      } else {
        level[key] = (target - v).abs() < 0.003 ? target : v;
      }
    }
    removals.removeWhere((r) => now - r.start > removeDur);
    if (!_busy) _ticker.stop();
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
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
  const _Board({required this.c, required this.slide, required this.anim});

  final MahjongController c;
  final Animation<double> slide;
  final _Anim anim;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final slots = c.slots;
      final geo = _Geometry(slots, box.biggest);
      final order = List.generate(slots.length, (i) => i)
        ..sort((a, b) {
          final sa = slots[a], sb = slots[b];
          if (sa.z != sb.z) return sa.z - sb.z;
          if (sa.y != sb.y) return sa.y - sb.y;
          return sa.x - sb.x;
        });
      return GestureDetector(
        onTapUp: (d) {
          for (final i in order.reversed) {
            if (c.present[i] && geo.rect(slots[i]).contains(d.localPosition)) {
              c.tap(i);
              return;
            }
          }
        },
        child: ListenableBuilder(
          listenable: Listenable.merge([c, slide, anim]),
          builder: (context, _) => CustomPaint(
            size: geo.size,
            painter: _MahjongPainter(
              c,
              geo,
              order,
              Curves.easeOutCubic.transform(slide.value),
              anim,
            ),
          ),
        ),
      );
    },
  );
}

class _MahjongPainter extends CustomPainter {
  _MahjongPainter(this.c, this.geo, this.order, this.slide, this.anim);

  final MahjongController c;
  final _Geometry geo;
  final List<int> order;
  final _Anim anim;

  /// Avancée du glissement des tapis (1 : au repos).
  final double slide;

  @override
  void paint(Canvas canvas, Size size) {
    final slots = c.slots;
    final hinted = c.hint?.cells.toSet() ?? const <int>{};
    // Respiration douce des tuiles de l'indice.
    final hintT = anim.hintStart == null
        ? 0.0
        : math.min(anim.now - anim.hintStart!, _Anim.hintDur);
    final breath = 0.5 + 0.5 * math.sin(hintT * 3.2);
    for (final i in order) {
      if (!c.present[i]) continue;
      final intro = anim.introProgress(i);
      if (intro <= 0) continue;
      final lift = anim.level[i] ?? 0;
      var r = geo.rect(slots[i]);
      // Apparition : la tuile monte doucement à sa place.
      r = r.translate(0, (1 - intro) * geo.tileH * 0.22);
      // Erreur douce : une petite oscillation amortie.
      var warm = 0.0;
      final et = (anim.now - anim.errorStart) / _Anim.errorDur;
      if (anim.errorTile == i && et >= 0 && et < 1) {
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
      );
    }
    _paintRemovals(canvas, slots);
  }

  /// Les tuiles d'une paire retirée se rapprochent, s'illuminent et s'effacent.
  void _paintRemovals(Canvas canvas, List<TileSlot> slots) {
    for (final rm in anim.removals) {
      final t = ((anim.now - rm.start) / _Anim.removeDur).clamp(0.0, 1.0);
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
  bool shouldRepaint(_MahjongPainter old) => true;
}
