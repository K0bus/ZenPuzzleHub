import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../engine/pipes_engine.dart';
import '../state/pipes_controller.dart';
import '../state/pipes_flow.dart';
import 'pipes_effects.dart';

/// Dessine tout le plateau en un seul passage, à plat : tuyaux pâles de
/// largeur constante, liquide uni qui épouse exactement le tuyau, et vague de
/// lumière sur le chemin gagnant. Aucun fond de case.
class PipesBoardPainter extends CustomPainter {
  PipesBoardPainter({
    required this.c,
    required this.fx,
    required this.flow,
    required this.scheme,
    this.onTapCell,
  }) : super(repaint: Listenable.merge([c, fx.clock]));

  /// Masques, indice et étapes : relus à chaque image.
  final PipesController c;

  /// Dates des effets (rotation des tuiles, vague de victoire).
  final PipesEffects fx;
  final PipesFlowModel flow;
  final ColorScheme scheme;

  /// Action du lecteur d'écran sur une tuile.
  final ValueChanged<int>? onTapCell;

  int get size => c.size;
  int get sourceRow => c.puzzle.sourceRow;
  int get sinkRow => c.puzzle.sinkRow;

  static const _width = 0.34;
  // Léger débord sur les côtés raccordés : pas de couture entre les tuiles.
  static const _overlap = 0.6;

  late final Color _empty = Color.alphaBlend(
    ZenColors.jade.withValues(alpha: 0.2),
    scheme.surface,
  );
  late final Color _hint = Color.alphaBlend(
    ZenColors.amber.withValues(alpha: 0.4),
    scheme.surface,
  );
  late final Color _glow = Color.lerp(ZenColors.jade, Colors.white, 0.6)!;

  late double _cs;
  late double _pw;
  late Offset _center;
  late List<int> _masks;
  List<int>? _hinted;
  Map<int, int>? _wave;

  @override
  void paint(Canvas canvas, Size box) {
    final n = size;
    _cs = box.width / (n + 1);
    _pw = _cs * _width;
    _center = Offset(_cs / 2, _cs / 2);
    _masks = c.masks;
    _hinted = c.hint?.cells;
    _wave = fx.waveIndex;

    for (final pass in const [0, 1]) {
      for (var i = 0; i < n * n; i++) {
        canvas.save();
        canvas.translate(_cs / 2 + (i % n) * _cs, (i ~/ n) * _cs);
        _rotate(canvas, i);
        pass == 0 ? _drawPipe(canvas, i) : _drawLiquid(canvas, i);
        canvas.restore();
      }
    }
    _drawStubs(canvas);
    for (final i in fx.checkpoints) {
      canvas.save();
      canvas.translate(_cs / 2 + (i % n) * _cs, (i ~/ n) * _cs);
      _drawCheckpoint(canvas, i);
      canvas.restore();
    }
  }

  /// Quart de tour animé : le tuyau arrive depuis 90° en arrière (en avant
  /// pour une annulation).
  void _rotate(Canvas canvas, int i) {
    final k = fx.clock.phase(fx.turnAt[i], pipesTurnSeconds);
    if (k >= 1) return;
    canvas.translate(_center.dx, _center.dy);
    final from = fx.turnBack[i] ? math.pi / 2 : -math.pi / 2;
    canvas.rotate(from * (1 - Curves.easeOutCubic.transform(k)));
    canvas.translate(-_center.dx, -_center.dy);
  }

  Offset _unit(int d) => switch (d) {
    Dir.n => const Offset(0, -1),
    Dir.e => const Offset(1, 0),
    Dir.s => const Offset(0, 1),
    _ => const Offset(-1, 0),
  };

  /// Le côté [d] de la tuile [i] débouche-t-il sur un autre tuyau ?
  bool _linked(int i, int d) {
    final j = PipesEngine.neighbor(size, i, d);
    if (j >= 0) return _masks[j] & Dir.opposite(d) != 0;
    return (i == sourceRow * size && d == Dir.w) ||
        (i == flow.sinkCell && d == Dir.e);
  }

  Paint _stroke(Color color, {bool round = false}) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = _pw
    ..strokeCap = round ? StrokeCap.round : StrokeCap.butt;

  /// Point d'un bras à la distance [len] du centre, avec bout arrondi.
  Offset _along(int d, double len) => _center + _unit(d) * len;

  void _drawPipe(Canvas canvas, int i) {
    final mask = _masks[i];
    final color = (_hinted?.contains(i) ?? false) ? _hint : _empty;
    final half = _cs / 2;
    for (final d in Dir.all) {
      if (mask & d == 0) continue;
      final linked = _linked(i, d);
      final tip = _along(d, linked ? half + _overlap : half - _pw / 2);
      canvas.drawLine(_center, tip, _stroke(color, round: !linked));
    }
    canvas.drawCircle(_center, _pw / 2, Paint()..color = color);
  }

  /// Vague de lumière : 0 (couleur franche) à 1 (éclaircie) selon la
  /// distance [dist] le long du chemin, mesurée en tuiles depuis la source.
  Color _liquid(double dist) {
    final w = _wave;
    if (w == null) return ZenColors.jade;
    final total = PipesFlowModel.stubLength * 2 + w.length;
    const reach = 3.5;
    final p = fx.clock.phase(fx.wonAt, pipesWaveSeconds);
    final front = Curves.easeInOut.transform(p) * (total + 2 * reach) - reach;
    final k = (1 - (dist - front).abs() / reach).clamp(0.0, 1.0);
    return Color.lerp(ZenColors.jade, _glow, Curves.easeInOut.transform(k))!;
  }

  void _drawLiquid(Canvas canvas, int i) {
    final lvl = flow.level[i];
    if (lvl <= 0) return;
    final mask = _masks[i];
    final half = _cs / 2;
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, _cs, _cs).inflate(_overlap));
    var entry = flow.entry[i];
    if (mask & entry == 0) entry = Dir.all.firstWhere((d) => mask & d != 0);
    // Rang sur le chemin gagnant et bras qui le prolonge.
    final rank = _wave?[i];
    final onPath = rank != null;
    final base = PipesFlowModel.stubLength + (rank ?? 0);
    final next = onPath ? (i == flow.sinkCell ? Dir.e : _nextDir(i)) : 0;

    // Bras d'entrée : du bord vers le centre.
    final inFill = (lvl * 2).clamp(0.0, 1.0);
    _arm(
      canvas,
      from: _along(entry, half + _overlap),
      dir: -_unit(entry),
      reach: half + _overlap,
      full: half + _overlap,
      frac: inFill,
      round: false,
      color: _liquid(onPath ? base + 0.25 : -9),
      span: onPath ? (base, base + 0.5) : null,
    );
    if (inFill < 1) {
      canvas.restore();
      return;
    }
    canvas.drawCircle(
      _center,
      _pw / 2,
      Paint()..color = _liquid(onPath ? base + 0.5 : -9),
    );
    final outFill = (lvl * 2 - 1).clamp(0.0, 1.0);
    if (outFill > 0) {
      for (final d in Dir.all) {
        if (mask & d == 0 || d == entry) continue;
        final linked = _linked(i, d);
        _arm(
          canvas,
          from: _center,
          dir: _unit(d),
          reach: half,
          full: linked ? half + _overlap : half - _pw / 2,
          frac: outFill,
          round: !linked,
          color: _liquid(onPath && d == next ? base + 0.75 : -9),
          span: onPath && d == next ? (base + 0.5, base + 1) : null,
        );
      }
    }
    canvas.restore();
  }

  /// Bras de liquide partant de [from] dans la direction [dir]. À [frac] = 1
  /// il va jusqu'à [full] ; avant, son front est arrondi et s'arrête à
  /// `frac * reach` du départ.
  void _arm(
    Canvas canvas, {
    required Offset from,
    required Offset dir,
    required double reach,
    required double full,
    required double frac,
    required bool round,
    required Color color,
    (double, double)? span,
  }) {
    if (frac <= 0) return;
    if (frac >= 1) {
      final w = _wave;
      if (span == null || w == null) {
        canvas.drawLine(from, from + dir * full, _stroke(color, round: round));
        return;
      }
      // Sur le chemin gagnant : petits tronçons pour une teinte fluide.
      const parts = 4;
      for (var k = 0; k < parts; k++) {
        final a = full * k / parts, b = full * (k + 1) / parts;
        final mid = span.$1 + (span.$2 - span.$1) * (k + 0.5) / parts;
        final last = k == parts - 1;
        canvas.drawLine(
          from + dir * a,
          from + dir * (last ? b : b + 0.8),
          _stroke(_liquid(mid), round: last && round),
        );
      }
      return;
    }
    final head = math.max(0.0, frac * reach - _pw / 2);
    canvas.drawLine(from, from + dir * head, _stroke(color, round: true));
  }

  int _nextDir(int i) {
    final w = _wave!;
    final rank = w[i]!;
    for (final d in Dir.all) {
      final j = PipesEngine.neighbor(size, i, d);
      if (j >= 0 && w[j] == rank + 1) return d;
    }
    return 0;
  }

  void _drawCheckpoint(Canvas canvas, int i) {
    final done = flow.level[i] >= 0.5;
    canvas.drawCircle(
      _center,
      _pw * 0.78,
      Paint()..color = done ? _liquidAt(i) : _empty,
    );
    canvas.drawCircle(_center, _pw * 0.3, Paint()..color = scheme.surface);
  }

  Color _liquidAt(int i) {
    final r = _wave?[i];
    return r == null
        ? ZenColors.jade
        : _liquid(PipesFlowModel.stubLength + r + 0.5);
  }

  /// Tuyaux d'amenée et de sortie, dans les demi-colonnes du plateau.
  void _drawStubs(Canvas canvas) {
    final len = PipesFlowModel.stubLength * _cs;
    final total = _wave == null
        ? 0.0
        : PipesFlowModel.stubLength * 2 + _wave!.length;

    // Source : toujours pleine.
    final sy = sourceRow * _cs + _cs / 2;
    final sa = Offset(len, sy), sb = Offset(_cs / 2 + _overlap, sy);
    canvas.drawLine(sa, sb, _stroke(_empty));
    canvas.drawLine(sa, sb, _stroke(_liquid(0.125)));
    canvas.drawCircle(sa, _pw * 0.8, Paint()..color = _liquid(0));

    // Arrivée : le tuyau se remplit, puis le losange passe au jade.
    final ey = sinkRow * _cs + _cs / 2;
    final x0 = _cs / 2 + size * _cs;
    final ea = Offset(x0 - _overlap, ey), eb = Offset(x0 + len, ey);
    final f = flow.sinkLevel;
    canvas.drawLine(ea, eb, _stroke(_empty));
    if (f > 0) {
      final head = f >= 1
          ? eb
          : Offset(math.max(x0, x0 + f * len - _pw / 2), ey);
      canvas.drawLine(ea, head, _stroke(_liquid(total - 0.125), round: f < 1));
    }
    final d = _pw * 0.95;
    final diamond = Path()
      ..moveTo(eb.dx, ey - d)
      ..lineTo(eb.dx + d, ey)
      ..lineTo(eb.dx, ey + d)
      ..lineTo(eb.dx - d, ey)
      ..close();
    canvas.drawPath(
      diamond,
      Paint()..color = Color.lerp(ZenColors.amber, _liquid(total), f)!,
    );
  }

  /// Ce que le lecteur d'écran annonce pour la tuile [i].
  @visibleForTesting
  static String label(PipesController c, int i) {
    final n = c.size, mask = c.masks[i];
    const names = ['haut', 'droite', 'bas', 'gauche'];
    final open = [
      for (var k = 0; k < 4; k++)
        if (mask & Dir.all[k] != 0) names[k],
    ];
    return [
      'Ligne ${i ~/ n + 1}, colonne ${i % n + 1}',
      'ouvert ${open.join(', ')}',
      if (i == c.puzzle.sourceCell) 'source à gauche',
      if (i == c.puzzle.sinkCell) 'arrivée à droite',
      if (c.puzzle.checkpoints.contains(i)) 'étape obligatoire',
      if (c.wet.contains(i)) 'en eau',
      if (c.hint?.cells.contains(i) ?? false) 'indice',
    ].join(', ');
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder => (box) {
    final n = size, cs = box.width / (n + 1);
    return [
      for (var i = 0; i < n * n; i++)
        CustomPainterSemantics(
          key: ValueKey(i),
          rect: Rect.fromLTWH(cs / 2 + (i % n) * cs, (i ~/ n) * cs, cs, cs),
          properties: SemanticsProperties(
            label: label(c, i),
            button: true,
            textDirection: TextDirection.ltr,
            onTap: onTapCell == null ? null : () => onTapCell!(i),
          ),
        ),
    ];
  };

  /// Le plateau est reconstruit à chaque coup : les libellés suivent.
  @override
  bool shouldRebuildSemantics(PipesBoardPainter old) => true;

  @override
  bool shouldRepaint(PipesBoardPainter old) =>
      old.c != c || old.fx != fx || old.flow != flow || old.scheme != scheme;
}
