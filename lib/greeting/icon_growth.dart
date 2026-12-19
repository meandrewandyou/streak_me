import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:streak_me/greeting/icon_art.dart';

/// Where every part of the icon is at one moment of the growth animation.
///
/// At `t == 1` every part is where the launcher icon draws it.
@immutable
class IconGrowthFrame {
  const IconGrowthFrame._({
    required this.tileScale,
    required this.tileOpacity,
    required this.soilLift,
    required this.soilOpacity,
    required this.canShift,
    required this.canAngle,
    required this.canOpacity,
    required this.stemGrowth,
    required this.leafGrowth,
    required this.fallingDrops,
    required this.restingDropsOpacity,
  });

  factory IconGrowthFrame.at(double t) {
    t = t.clamp(0.0, 1.0);
    double phase(double begin, double end, [Curve curve = Curves.linear]) =>
        curve.transform(((t - begin) / (end - begin)).clamp(0.0, 1.0));

    final tileIn = phase(0, 0.12, Curves.easeOutCubic);
    final pop = math.sin(math.pi * phase(0.88, 1));
    final canIn = phase(0.14, 0.3, Curves.easeOutCubic);
    final tilt = phase(0.3, 0.4, Curves.easeInOutCubic);
    final soil = phase(0.08, 0.22, Curves.easeOutCubic);

    final drops = <(double, double, double, double)>[];
    for (var k = 0; k < _streamOffsets.length; k++) {
      final fall = phase(
        _streamStart + k * _streamGap,
        _streamStart + k * _streamGap + _fallTime,
      );
      if (fall <= 0 || fall >= 1) continue;
      final dx = _streamOffsets[k];
      final y = 410 + (_soilTop - 410) * fall * fall;
      final fade = fall > 0.85 ? (1 - fall) / 0.15 : 1.0;
      drops.add((428 + dx, y, 14 + (k % 3) * 2.0, fade));
    }

    return IconGrowthFrame._(
      tileScale: (0.86 + 0.14 * tileIn) * (1 + 0.04 * pop),
      tileOpacity: tileIn,
      soilLift: 40 * (1 - soil),
      soilOpacity: soil,
      canShift: (
        iconCanShift.$1 + 160 * (1 - canIn),
        iconCanShift.$2 - 160 * (1 - canIn),
      ),
      canAngle: 6 + (iconCanAngle - 6) * tilt,
      canOpacity: canIn,
      stemGrowth: phase(0.44, 0.6, Curves.easeOutCubic),
      leafGrowth: [
        phase(0.54, 0.7, Curves.easeOutBack),
        phase(0.6, 0.76, Curves.easeOutBack),
        phase(0.66, 0.82, Curves.easeOutBack),
      ],
      fallingDrops: drops,
      restingDropsOpacity: phase(0.74, 0.86),
    );
  }

  static const _streamStart = 0.38;
  static const _streamGap = 0.032;
  static const _fallTime = 0.08;
  static const _soilTop = 712.0;
  static const _streamOffsets = [
    -10.0,
    12.0,
    -2.0,
    18.0,
    -14.0,
    6.0,
    -6.0,
    14.0,
    0.0,
    -12.0,
    10.0,
  ];

  final double tileScale;
  final double tileOpacity;
  final double soilLift;
  final double soilOpacity;
  final (double, double) canShift;
  final double canAngle;
  final double canOpacity;
  final double stemGrowth;
  final List<double> leafGrowth;

  /// Water on its way down: center x, center y, size and opacity.
  final List<(double, double, double, double)> fallingDrops;
  final double restingDropsOpacity;
}

/// The matrix that places the can in the tile, as the icon generator does.
Matrix4 iconCanMatrix({
  (double, double) shift = iconCanShift,
  double angle = iconCanAngle,
}) {
  final (px, py) = iconCanPivot;
  return _zoomMatrix()
    ..translateByDouble(shift.$1, shift.$2, 0, 1)
    ..translateByDouble(px, py, 0, 1)
    ..rotateZ(angle * math.pi / 180)
    ..scaleByDouble(iconCanScale, iconCanScale, 1, 1)
    ..translateByDouble(-px, -py, 0, 1);
}

Matrix4 _zoomMatrix() => Matrix4.identity()
  ..translateByDouble(iconZoomAt.$1, iconZoomAt.$2, 0, 1)
  ..scaleByDouble(iconZoom, iconZoom, 1, 1)
  ..translateByDouble(-iconZoomFrom.$1, -iconZoomFrom.$2, 0, 1);

Matrix4 _about(double x, double y, double sx, double sy) => Matrix4.identity()
  ..translateByDouble(x, y, 0, 1)
  ..scaleByDouble(sx, sy, 1, 1)
  ..translateByDouble(-x, -y, 0, 1);

class _Piece {
  _Piece(IconPolygon polygon)
    : path = _pathOf(polygon.points),
      fill = Paint()
        ..color = Color(polygon.color).withValues(alpha: polygon.opacity);

  final Path path;
  final Paint fill;

  static Path _pathOf(List<double> points) {
    final path = Path()..moveTo(points[0], points[1]);
    for (var i = 2; i < points.length; i += 2) {
      path.lineTo(points[i], points[i + 1]);
    }
    return path..close();
  }
}

List<_Piece> _pieces(List<IconPolygon> polygons) => [
  for (final polygon in polygons) _Piece(polygon),
];

final _background = _pieces(iconBackground);
final _soil = _pieces(iconSoil);
final _stem = _pieces(iconStem);
final _leaves = [for (final leaf in iconLeaves) _pieces(leaf)];
final _drop = _pieces(iconDrop);
final _can = _pieces(iconCan);

/// Paints one [IconGrowthFrame] of the launcher icon, scaled to fit.
class IconGrowthPainter extends CustomPainter {
  IconGrowthPainter(this.progress) : super(repaint: progress);

  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = IconGrowthFrame.at(progress.value);
    if (frame.tileOpacity <= 0) return;
    final side = size.shortestSide;
    canvas.save();
    canvas.translate((size.width - side) / 2, (size.height - side) / 2);
    canvas.scale(side / 1024);
    canvas.translate(512, 512);
    canvas.scale(frame.tileScale);
    canvas.translate(-512, -512);

    const tile = Rect.fromLTWH(0, 0, 1024, 1024);
    canvas.clipRRect(RRect.fromRectAndRadius(tile, const Radius.circular(232)));
    if (frame.tileOpacity < 1) {
      canvas.saveLayer(
        tile,
        Paint()..color = Color.fromRGBO(0, 0, 0, frame.tileOpacity),
      );
    }

    for (final piece in _background) {
      _draw(canvas, piece.path, piece);
    }

    final zoom = _zoomMatrix();
    final soil = zoom.clone()..translateByDouble(0, frame.soilLift, 0, 1);
    _drawAll(canvas, _soil, soil, frame.soilOpacity);

    final (footX, footY) = iconStemFoot;
    if (frame.stemGrowth > 0) {
      final stem = zoom.multiplied(_about(footX, footY, 1, frame.stemGrowth));
      _drawAll(canvas, _stem, stem, 1);
    }
    for (var i = 0; i < _leaves.length; i++) {
      final growth = frame.leafGrowth[i];
      if (growth <= 0) continue;
      final (bx, by) = iconLeafBases[i];
      // The leaf rides on the growing stem, then unfolds from its base.
      final ride = footY + (by - footY) * frame.stemGrowth - by;
      final leaf = zoom.clone()
        ..translateByDouble(0, ride, 0, 1)
        ..multiply(_about(bx, by, growth, growth));
      _drawAll(canvas, _leaves[i], leaf, 1);
    }

    for (final (x, y, s, opacity) in frame.fallingDrops) {
      _drawDrop(canvas, zoom, x, y, s, opacity);
    }
    if (frame.restingDropsOpacity > 0) {
      for (final (x, y, s, opacity) in iconDrops) {
        _drawDrop(canvas, zoom, x, y, s, opacity * frame.restingDropsOpacity);
      }
    }

    if (frame.canOpacity > 0) {
      final can = iconCanMatrix(shift: frame.canShift, angle: frame.canAngle);
      _drawAll(canvas, _can, can, frame.canOpacity);
    }

    if (frame.tileOpacity < 1) canvas.restore();
    canvas.restore();
  }

  void _drawDrop(
    Canvas canvas,
    Matrix4 zoom,
    double x,
    double y,
    double s,
    double opacity,
  ) {
    final at = zoom.clone()
      ..translateByDouble(x, y, 0, 1)
      ..scaleByDouble(s, s, 1, 1);
    _drawAll(canvas, _drop, at, opacity);
  }

  /// Draws [pieces] through [matrix]. A part that is fading in is drawn
  /// whole into a layer first, so its facets do not show through each other.
  void _drawAll(
    Canvas canvas,
    List<_Piece> pieces,
    Matrix4 matrix,
    double opacity,
  ) {
    if (opacity <= 0) return;
    if (opacity < 1) {
      canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, opacity));
    }
    for (final piece in pieces) {
      _draw(canvas, piece.path.transform(matrix.storage), piece);
    }
    if (opacity < 1) canvas.restore();
  }

  /// Fills and outlines a polygon, as the icon does, so facets meet cleanly.
  void _draw(Canvas canvas, Path path, _Piece piece) {
    canvas.drawPath(path, piece.fill..style = PaintingStyle.fill);
    canvas.drawPath(
      path,
      piece.fill
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(IconGrowthPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
