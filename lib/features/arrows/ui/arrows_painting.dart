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

  /// Parcours d'une flèche en 3D : à chaque sommet, la position dans la grille
  /// (ligne, colonne), la hauteur et l'abscisse curviligne `s`.
  ///
  /// La flèche garde sa hauteur tant qu'elle n'est pas sur une autre case :
  /// d'une case à sa voisine, elle monte ou descend la marche à la verticale,
  /// sur l'arête. Hors du volume, elle poursuit à la hauteur de sa dernière
  /// case, en vol : elle ne retombe jamais derrière le terrain.
  /// Chaque tronçon reste dans une seule case (on coupe à chaque arête), ce
  /// qui permet de le trier avec les cubes.
  List<_Vertex> _route(Arrow a) {
    final n = puzzle.size;
    final t = _track(a);
    final hs = List<double?>.filled(t.length, null);
    for (var i = 0; i < t.length; i++) {
      final r = t[i].dx.round(), c = t[i].dy.round();
      final inside = r >= 0 && c >= 0 && r < n && c < n;
      final h = puzzle.relief && inside ? puzzle.heights[r * n + c] : 0;
      if (!puzzle.relief || h > 0) hs[i] = h.toDouble();
    }
    double? last;
    for (var i = 0; i < hs.length; i++) {
      hs[i] ??= last;
      last = hs[i];
    }
    for (var i = hs.length - 2; i >= 0; i--) {
      hs[i] ??= hs[i + 1];
    }
    final v = <_Vertex>[];
    for (var i = 0; i < t.length; i++) {
      final h = hs[i] ?? 0;
      v.add((s: i.toDouble(), r: t[i].dx, c: t[i].dy, h: h));
      if (i + 1 < t.length) {
        final mr = (t[i].dx + t[i + 1].dx) / 2;
        final mc = (t[i].dy + t[i + 1].dy) / 2;
        final next = hs[i + 1] ?? 0;
        v.add((s: i + 0.5, r: mr, c: mc, h: h));
        if (next != h) v.add((s: i + 0.5, r: mr, c: mc, h: next));
      }
    }
    return v;
  }

  /// Point du parcours à l'abscisse `s`.
  _Vertex _pointAt(List<_Vertex> v, double s) {
    final x = s.clamp(0.0, v.last.s).toDouble();
    for (var i = 0; i + 1 < v.length; i++) {
      final a = v[i], b = v[i + 1];
      if (a.s == b.s || x < a.s || x > b.s) continue;
      final k = (x - a.s) / (b.s - a.s);
      return (
        s: x,
        r: a.r + (b.r - a.r) * k,
        c: a.c + (b.c - a.c) * k,
        h: a.h + (b.h - a.h) * k,
      );
    }
    return v.last;
  }

  /// Sommets du parcours entre s0 et s1. Une marche (deux sommets de même
  /// `s`) n'est gardée que si elle est entièrement dans l'intervalle.
  List<_Vertex> _cut(List<_Vertex> v, double s0, double s1) {
    final pts = <_Vertex>[];
    void add(_Vertex p) {
      if (pts.isEmpty ||
          pts.last.r != p.r ||
          pts.last.c != p.c ||
          pts.last.h != p.h) {
        pts.add(p);
      }
    }

    for (var i = 0; i + 1 < v.length; i++) {
      final a = v[i], b = v[i + 1];
      if (a.s == b.s) {
        if (a.s > s0 && a.s < s1) {
          add(a);
          add(b);
        }
        continue;
      }
      if (b.s <= s0 || a.s >= s1) continue;
      // Interpolé sur ce tronçon, jamais via `_pointAt` : à l'arête, il
      // renverrait le sommet d'avant la marche et ferait une diagonale.
      _Vertex at(double x) {
        final k = (x - a.s) / (b.s - a.s);
        return (
          s: x,
          r: a.r + (b.r - a.r) * k,
          c: a.c + (b.c - a.c) * k,
          h: a.h + (b.h - a.h) * k,
        );
      }

      add(at(math.max(s0, a.s)));
      add(at(math.min(s1, b.s)));
    }
    return pts;
  }

  /// Rang de profondeur de la case qui porte ce point (les arêtes vont à la
  /// case de derrière) : plus il est petit, plus on est loin de l'écran.
  static int _depth(double r, double c) => (r - 0.5).ceil() + (c - 0.5).ceil();

  /// Dessine le plateau. Cubes et flèches sont tous triés de l'arrière vers
  /// l'avant (algorithme du peintre) : un cube masque ce qui passe derrière
  /// lui, une flèche reste visible sur le cube qui la porte.
  void paint(
    Canvas canvas, {
    required Color dot,
    required Set<int> removed,
    double? Function(int id)? leaveOf,
    int? blocked,
    double shake = 0,
    Set<int> hinted = const {},
    double hintPulse = 1,
    double Function(int cell)? dotPulse,
    Color color = ZenColors.cream,
  }) {
    final n = puzzle.size;
    final relief = puzzle.relief;
    final ops = <_Op>[];
    if (relief) {
      _addCubes(ops, dot, dotPulse);
    } else {
      for (var i = 0; i < n * n; i++) {
        if (puzzle.heights[i] > 0) {
          final p = center(i);
          final radius = cell * 0.06 * (1 + 0.9 * (dotPulse?.call(i) ?? 0));
          ops.add(
            _Op(-1, (cv) => cv.drawCircle(p, radius, Paint()..color = dot)),
          );
        }
      }
    }
    for (final a in puzzle.arrows) {
      final t = leaveOf?.call(a.id);
      if (removed.contains(a.id) && (t == null || t >= 1)) continue;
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
      if (hinted.contains(a.head)) {
        c = Color.lerp(c, ZenColors.amber, 0.4 + 0.6 * hintPulse)!;
      }
      if (blocked == a.id) c = ZenColors.error;
      _addArrow(
        ops,
        a,
        color: c.withValues(alpha: opacity),
        s0: 1 - 0.28 + shift,
        s1: 1 + len + 0.1 + shift,
      );
    }
    final order = [for (var i = 0; i < ops.length; i++) i]
      ..sort((x, y) {
        final d = ops[x].key.compareTo(ops[y].key);
        return d != 0 ? d : x.compareTo(y);
      });
    for (final i in order) {
      ops[i].draw(canvas);
    }
  }

  void _addArrow(
    List<_Op> ops,
    Arrow a, {
    required Color color,
    required double s0,
    required double s1,
  }) {
    final route = _route(a);
    final pts = _cut(route, s0, s1);
    if (pts.length < 2) return;
    final faded = color.a < 1;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = cell * 0.17
      // Les raccords arrondis se verraient en transparence.
      ..strokeCap = faded ? StrokeCap.butt : StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Offset sp(_Vertex p) => _at3(p.r, p.c, p.h);
    // À plat, un seul trait ; en relief, un morceau par case.
    var path = Path()..moveTo(sp(pts.first).dx, sp(pts.first).dy);
    var key = _keyOf(pts.first, pts[1]);
    void flush() {
      final done = path;
      ops.add(_Op(key + 0.5, (cv) => cv.drawPath(done, paint)));
    }

    for (var i = 1; i < pts.length; i++) {
      final k = _keyOf(pts[i - 1], pts[i]);
      if (puzzle.relief && k != key) {
        flush();
        key = k;
        path = Path()..moveTo(sp(pts[i - 1]).dx, sp(pts[i - 1]).dy);
      }
      path.lineTo(sp(pts[i]).dx, sp(pts[i]).dy);
    }
    flush();

    final tipV = _pointAt(route, s1 + 0.28), backV = _pointAt(route, s1 - 0.05);
    final tip = sp(tipV), back = sp(backV);
    final u = tip - back;
    final dir = u.distance == 0 ? Offset.zero : u / u.distance;
    final normal = Offset(-dir.dy, dir.dx) * cell * 0.25;
    final head = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(back.dx + normal.dx, back.dy + normal.dy)
      ..lineTo(back.dx - normal.dx, back.dy - normal.dy)
      ..close();
    final headKey = puzzle.relief
        ? math.max(_depth(tipV.r, tipV.c), _depth(backV.r, backV.c))
        : 0;
    ops.add(
      _Op(headKey + 0.5, (cv) => cv.drawPath(head, Paint()..color = color)),
    );
  }

  double _keyOf(_Vertex a, _Vertex b) =>
      _depth((a.r + b.r) / 2, (a.c + b.c) / 2).toDouble();

  /// Le dessus des cubes s'éclaircit avec la hauteur.
  static const _topLow = Color(0xFF2E2C28);
  static const _topHigh = Color(0xFF55524A);
  static const _leftColor = Color(0xFF23221F);
  static const _rightColor = Color(0xFF2E2C28);
  static const _edgeColor = Color(0xFF4C4942);

  /// Les colonnes de cubes, une opération de dessin chacune.
  void _addCubes(
    List<_Op> ops,
    Color dot,
    double Function(int cell)? dotPulse,
  ) {
    final n = puzzle.size;
    final cells = [
      for (var i = 0; i < n * n; i++)
        if (puzzle.heights[i] > 0) i,
    ];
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
    void paintCube(Canvas canvas, int i) {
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
      final radius = cell * 0.07 * (1 + 0.9 * (dotPulse?.call(i) ?? 0));
      canvas.drawCircle(_at3(r, c, h), radius, Paint()..color = dot);
    }

    for (final i in cells) {
      ops.add(_Op((i ~/ n + i % n).toDouble(), (cv) => paintCube(cv, i)));
    }
  }
}

typedef _Vertex = ({double s, double r, double c, double h});

/// Une opération de dessin, à tracer selon sa profondeur.
class _Op {
  _Op(this.key, this.draw);

  final double key;
  final void Function(Canvas) draw;
}
