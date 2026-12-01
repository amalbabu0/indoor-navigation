import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:nav_core/nav_core.dart';

/// Converts between store metres and screen pixels so the whole map fits.
class MapTransform {
  const MapTransform(this.scale, this.origin);

  final double scale;
  final Offset origin;

  factory MapTransform.fit(Size size, StoreMap map, {double padding = 12}) {
    final sx = (size.width - 2 * padding) / map.width;
    final sy = (size.height - 2 * padding) / map.height;
    final s = math.max(1.0, math.min(sx, sy));
    final ox = (size.width - map.width * s) / 2;
    final oy = (size.height - map.height * s) / 2;
    return MapTransform(s, Offset(ox, oy));
  }

  Offset toScreen(Point p) => Offset(origin.dx + p.x * scale, origin.dy + p.y * scale);

  Point toMap(Offset o) => Point((o.dx - origin.dx) / scale, (o.dy - origin.dy) / scale);

  Rect rect(Box b) => Rect.fromLTWH(
        origin.dx + b.x * scale,
        origin.dy + b.y * scale,
        b.w * scale,
        b.h * scale,
      );
}

class MapPainter extends CustomPainter {
  MapPainter({
    required this.map,
    required this.position,
    this.route,
    this.selectedObjectId,
    this.showBeacons = false,
  });

  final StoreMap map;
  final Point position;
  final NavRoute? route;
  final String? selectedObjectId;
  final bool showBeacons;

  @override
  void paint(Canvas canvas, Size size) {
    final t = MapTransform.fit(size, map);

    // Floor: everything not drawn as an object is a walkable path.
    final floor = Rect.fromLTWH(
        t.origin.dx, t.origin.dy, map.width * t.scale, map.height * t.scale);
    canvas.drawRect(floor, Paint()..color = const Color(0xFFEEF2F8));

    for (final o in map.objects) {
      final r = t.rect(o.box);
      final selected = o.id == selectedObjectId;
      canvas.drawRect(r, Paint()..color = _fill(o.kind));
      if (selected) {
        canvas.drawRect(
          r.inflate(2),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = Colors.green.shade600,
        );
      }
      if (o.kind != ObjectKind.wall && r.width > 36) {
        _label(canvas, o.id, r.center, 11, Colors.white);
      }
    }

    // Entrance marker.
    final e = t.toScreen(map.entrance);
    canvas.drawCircle(e, 6, Paint()..color = Colors.green.shade600);
    _label(canvas, 'Entrance', e + const Offset(0, -14), 11, Colors.green.shade800);

    if (showBeacons) {
      for (final b in map.beacons) {
        final c = t.toScreen(b.position);
        canvas.drawCircle(c, 5, Paint()..color = Colors.deepOrange);
        _label(canvas, '${b.minor}', c + const Offset(0, -11), 10, Colors.deepOrange);
      }
    }

    final r = route;
    if (r != null && r.points.length >= 2) {
      final path = Path()..moveTo(t.toScreen(r.points.first).dx, t.toScreen(r.points.first).dy);
      for (final p in r.points.skip(1)) {
        final s = t.toScreen(p);
        path.lineTo(s.dx, s.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = Colors.indigo.withValues(alpha: 0.85),
      );
      final end = t.toScreen(r.points.last);
      canvas.drawCircle(end, 8, Paint()..color = Colors.green.shade600);
      canvas.drawCircle(
        end,
        8,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.white,
      );
    }

    // You are here.
    final me = t.toScreen(position);
    canvas.drawCircle(me, 16, Paint()..color = Colors.blue.withValues(alpha: 0.18));
    canvas.drawCircle(me, 8, Paint()..color = Colors.white);
    canvas.drawCircle(me, 6, Paint()..color = Colors.blue.shade700);
  }

  Color _fill(ObjectKind k) {
    switch (k) {
      case ObjectKind.wall:
        return const Color(0xFF455A64);
      case ObjectKind.shelf:
        return const Color(0xFF78909C);
      case ObjectKind.counter:
        return const Color(0xFFEF8F3C);
      case ObjectKind.table:
        return const Color(0xFF8D6E63);
    }
  }

  void _label(Canvas canvas, String text, Offset centre, double size, Color color) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: size, color: color, fontWeight: FontWeight.w600),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, centre - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant MapPainter old) => true;
}
