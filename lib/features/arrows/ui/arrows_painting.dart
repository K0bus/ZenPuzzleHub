import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../engine/arrows_engine.dart';

/// Projection du plateau à l'écran : à plat, ou en relief vu de biais.
class ArrowsView {
  ArrowsView(this.puzzle, Size box) {
    final n = puzzle.size;
    final top = puzzle.heights.fold(0, math.max).toDouble();
    var minX = double.infinity, minY = double.infinity;
    var maxX = -double.infinity, maxY = -double.infinity;
    for (var r = -0.6; r <= n - 0.4; r += 0.5) {
      for (var c = -0.6; c <= n - 0.4; c += 0.5) {
        for (final h in puzzle.relief ? [0.0, top] : [0.0]) {
          final p = _raw(r, c, h);
          minX = math.min(minX, p.dx);
          maxX = math.max(maxX, p.dx);
          minY = math.min(minY, p.dy);
          maxY = math.max(maxY, p.dy);
        }
      }
    }
    _scale = math.min(box.width / (maxX - minX), box.height / (maxY - minY));
    // En isométrie, un pas de grille mesure environ 0,56 losange à l'écran.
    cell = puzzle.relief ? _scale * 0.56 : _scale;
    size = Size((maxX - minX) * _scale, (maxY - minY) * _scale);
    _min = Offset(minX, minY);
  }

  final ArrowsPuzzle puzzle;

  /// Taille d'une case à l'écran.
  late final double cell;
  late final double _scale;
  late final Size size;
  late final Offset _min;

  /// Hauteur d'un cube, en largeur de losange : au-delà de 0,25, une
  /// marche cacherait le centre de la case juste derrière elle.
  static const _step = 0.24;

  Offset _raw(double r, double c, double h) => puzzle.relief
      ? Offset((c - r) * 0.5, (c + r) * 0.25 - h * _step)
      : Offset(c, r);

  Offset _at3(double r, double c, double h) => (_raw(r, c, h) - _min) * _scale;

  /// Point de la grille (ligne, colonne, au centre des cases) à l'écran.
  Offset at(double r, double c) => _at3(r, c, puzzle.height(r, c));

  Offset center(int i) =>
      at((i ~/ puzzle.size).toDouble(), (i % puzzle.size).toDouble());

  /// Case occupée la plus proche du doigt.
  int? cellAt(Offset p, List<int> occupied) {
    int? best;
    var bestD = cell * 0.75;
    for (var i = 0; i < occupied.length; i++) {
      if (occupied[i] == -1) continue;
      final d = (center(i) - p).distance;
      if (d < bestD) {
        bestD = d;
        best = i;
      }
    }
    return best;
  }

  /// Parcours d'une flèche en coordonnées de grille : un point avant la
  /// queue, le corps de la queue à la pointe, puis la route de sortie.
  List<Offset> _track(Arrow a) {
    final n = puzzle.size;
    Offset g(int i) => Offset((i ~/ n).toDouble(), (i % n).toDouble());
    final body = [for (final c in a.cells.reversed) g(c)];
    final (dr, dc) = arrowSteps[a.dir];
    final step = Offset(dr.toDouble(), dc.toDouble());
    final before = body.length > 1
        ? body[0] - (body[1] - body[0])
        : body[0] - step;
    return [
      before,
      ...body,
      for (var k = 1; k <= 2 * n + 2; k++) body.last + step * k.toDouble(),
    ];
  }

  Offset _grid(List<Offset> t, double s) {
    final i = s.floor().clamp(0, t.length - 2);
    return Offset.lerp(t[i], t[i + 1], s - i)!;
  }

  Offset _along(List<Offset> t, double s) {
    final p = _grid(t, s);
    return at(p.dx, p.dy);
  }

  /// Points du tracé entre s0 et s1. Au passage d'une case à l'autre, si la
  /// hauteur change, la flèche monte ou descend la marche à la verticale,
  /// collée à l'arête du cube.
  List<Offset> _stroke(List<Offset> t, double s0, double s1) {
    final pts = [_along(t, s0)];
    var s = s0;
    while (s < s1) {
      // Prochaine arête de case (à mi-chemin entre deux points de grille).
      final edge = (s - 0.5).floor() + 1.5;
      // Prochain coin possible (centre de case) : on y passe toujours, pour
      // que les virages restent à angle droit.
      final corner = s.floor() + 1.0;
      final next = math.min(math.min(edge, corner), s1);
      if (next == edge && edge < s1) {
        final g = _grid(t, edge);
        final before = _grid(t, edge - 0.01), after = _grid(t, edge + 0.01);
        final h0 = puzzle.height(before.dx, before.dy);
        final h1 = puzzle.height(after.dx, after.dy);
        pts.add(_at3(g.dx, g.dy, h0));
        if (h1 != h0) pts.add(_at3(g.dx, g.dy, h1));
      } else {
        pts.add(_along(t, next));
      }
      s = next == s ? s + 0.01 : next;
    }
    return pts;
  }

  /// Dessine le plateau.
  void paint(
    Canvas canvas, {
    required Color dot,
    required Set<int> removed,
    Map<int, double> leaving = const {},
    int? blocked,
    double shake = 0,
    Set<int> hinted = const {},
    Color color = ZenColors.cream,
  }) {
    final n = puzzle.size;
    final relief = puzzle.relief;
    if (relief) {
      _paintCubes(canvas, dot);
    } else {
      for (var i = 0; i < n * n; i++) {
        if (puzzle.heights[i] > 0) {
          canvas.drawCircle(center(i), cell * 0.06, Paint()..color = dot);
        }
      }
    }
    int depth(Arrow a) => a.head ~/ n + a.head % n;
    final order = relief
        ? ([...puzzle.arrows]..sort((a, b) => depth(a).compareTo(depth(b))))
        : puzzle.arrows;
    for (final a in order) {
      final t = leaving[a.id];
      if (removed.contains(a.id) && t == null) continue;
      final track = _track(a);
      final len = a.cells.length - 1.0;
      var shift = 0.0;
      var opacity = 1.0;
      if (t != null) {
        shift = Curves.easeIn.transform(t) * (n + len + 2);
        opacity = (1 - t * t).clamp(0, 1).toDouble();
      } else if (blocked == a.id && shake > 0 && shake < 1) {
        shift = math.sin(shake * math.pi * 6) * 0.12 * (1 - shake);
      }
      var c = color;
      if (hinted.contains(a.head)) c = ZenColors.amber;
      if (blocked == a.id) c = ZenColors.error;
      final paint = Paint()
        ..color = c.withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = cell * 0.17
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final s0 = 1 - 0.28 + shift, s1 = 1 + len + 0.1 + shift;
      final pts = _stroke(track, s0, s1);
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (final p in pts.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, paint);
      final tip = _along(track, s1 + 0.28);
      final back = _along(track, s1 - 0.05);
      final u = tip - back;
      final dir = u.distance == 0 ? Offset.zero : u / u.distance;
      final normal = Offset(-dir.dy, dir.dx) * cell * 0.25;
      final head = Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(back.dx + normal.dx, back.dy + normal.dy)
        ..lineTo(back.dx - normal.dx, back.dy - normal.dy)
        ..close();
      canvas.drawPath(head, Paint()..color = paint.color);
    }
  }

  /// Le dessus des cubes s'éclaircit avec la hauteur.
  static const _topLow = Color(0xFF2E2C28);
  static const _topHigh = Color(0xFF55524A);
  static const _leftColor = Color(0xFF23221F);
  static const _rightColor = Color(0xFF2E2C28);
  static const _edgeColor = Color(0xFF4C4942);

  /// Les colonnes de cubes, de l'arrière vers l'avant.
  void _paintCubes(Canvas canvas, Color dot) {
    final n = puzzle.size;
    final cells = [
      for (var i = 0; i < n * n; i++)
        if (puzzle.heights[i] > 0) i,
    ]..sort((a, b) => (a ~/ n + a % n).compareTo(b ~/ n + b % n));
    final edge = Paint()
      ..color = _edgeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.8, cell * 0.025)
      ..strokeJoin = StrokeJoin.round;
    Path quad(List<Offset> p) => Path()
      ..moveTo(p[0].dx, p[0].dy)
      ..lineTo(p[1].dx, p[1].dy)
      ..lineTo(p[2].dx, p[2].dy)
      ..lineTo(p[3].dx, p[3].dy)
      ..close();
    final maxH = puzzle.heights.fold(1, math.max);
    for (final i in cells) {
      final r = (i ~/ n).toDouble(), c = (i % n).toDouble();
      final h = puzzle.heights[i].toDouble();
      // Face avant gauche (côté r + ½) et avant droite (côté c + ½).
      final left = quad([
        _at3(r + .5, c - .5, h),
        _at3(r + .5, c + .5, h),
        _at3(r + .5, c + .5, 0),
        _at3(r + .5, c - .5, 0),
      ]);
      final right = quad([
        _at3(r - .5, c + .5, h),
        _at3(r + .5, c + .5, h),
        _at3(r + .5, c + .5, 0),
        _at3(r - .5, c + .5, 0),
      ]);
      final top = quad([
        _at3(r - .5, c - .5, h),
        _at3(r - .5, c + .5, h),
        _at3(r + .5, c + .5, h),
        _at3(r + .5, c - .5, h),
      ]);
      canvas.drawPath(left, Paint()..color = _leftColor);
      canvas.drawPath(right, Paint()..color = _rightColor);
      // Un trait par étage, pour lire les cubes empilés.
      for (var k = 1; k < h; k++) {
        canvas.drawLine(
          _at3(r + .5, c - .5, k.toDouble()),
          _at3(r + .5, c + .5, k.toDouble()),
          edge,
        );
        canvas.drawLine(
          _at3(r + .5, c + .5, k.toDouble()),
          _at3(r - .5, c + .5, k.toDouble()),
          edge,
        );
      }
      canvas.drawPath(left, edge);
      canvas.drawPath(right, edge);
      canvas.drawPath(
        top,
        Paint()
          ..color = Color.lerp(
            _topLow,
            _topHigh,
            maxH == 1 ? 0.5 : (h - 1) / (maxH - 1),
          )!,
      );
      canvas.drawPath(top, edge);
      canvas.drawCircle(_at3(r, c, h), cell * 0.07, Paint()..color = dot);
    }
  }
}
