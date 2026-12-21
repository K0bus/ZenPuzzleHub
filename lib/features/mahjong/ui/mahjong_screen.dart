import 'dart:math' as math;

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
    with SingleTickerProviderStateMixin {
  late final MahjongController _c = MahjongController(
    widget.puzzle,
    widget.session.seed,
  );

  /// Glissement des tapis roulants après chaque paire.
  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    value: 1,
  );
  int _beltMoves = 0;

  @override
  void initState() {
    super.initState();
    _c.addListener(() {
      if (_c.beltMoves != _beltMoves) {
        _beltMoves = _c.beltMoves;
        _slide.forward(from: 0);
      }
    });
  }

  @override
  void dispose() {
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
    board: _Board(c: _c, slide: _slide),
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
      box.width / (spanX + maxZ * depthFactor + 0.2),
      box.height / (spanY * ratio + maxZ * depthFactor + 0.2),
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
  const _Board({required this.c, required this.slide});

  final MahjongController c;
  final Animation<double> slide;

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
          listenable: Listenable.merge([c, slide]),
          builder: (context, _) => CustomPaint(
            size: geo.size,
            painter: _MahjongPainter(
              c,
              geo,
              order,
              Curves.easeOutCubic.transform(slide.value),
            ),
          ),
        ),
      );
    },
  );
}

class _MahjongPainter extends CustomPainter {
  _MahjongPainter(this.c, this.geo, this.order, this.slide);

  final MahjongController c;
  final _Geometry geo;
  final List<int> order;

  /// Avancée du glissement des tapis (1 : au repos).
  final double slide;

  @override
  void paint(Canvas canvas, Size size) {
    final slots = c.slots;
    final hinted = c.hint?.cells.toSet() ?? const <int>{};
    final radius = Radius.circular(geo.tileW * 0.14);
    for (final i in order) {
      if (!c.present[i]) continue;
      final r = geo.rect(slots[i]);
      final side = r.translate(geo.depth * 0.8, geo.depth * 0.8);
      canvas.drawRRect(
        RRect.fromRectAndRadius(side, radius),
        Paint()..color = const Color(0xFFB9A27A),
      );
      // Les tuiles bloquées sont légèrement grisées.
      var faceColor = c.isFree(i)
          ? const Color(0xFFFBF7EE)
          : const Color(0xFFD9D3C4);
      if (c.selected == i) faceColor = const Color(0xFFCDEFD9);
      if (hinted.contains(i)) faceColor = const Color(0xFFFFE7A6);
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
      if (c.selected == i) {
        canvas.drawRRect(
          face,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..color = ZenColors.jadeDark,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_MahjongPainter old) => true;
}
