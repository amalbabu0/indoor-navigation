import 'dart:math' as math;

import 'geometry.dart';

/// One line of turn-by-turn text, e.g. "Turn left and walk 4 m".
class NavStep {
  const NavStep({required this.text, required this.distance});

  final String text;

  /// Length of the leg this step covers, in metres (0 for the arrival step).
  final double distance;
}

/// Where the user currently is along a [NavRoute].
class RouteProgress {
  const RouteProgress({
    required this.segment,
    required this.remaining,
    required this.legRemaining,
    required this.offRoute,
  });

  /// Index of the leg (and of the current [NavStep]) the user is on.
  final int segment;

  /// Metres left to the destination.
  final double remaining;

  /// Metres left on the current leg.
  final double legRemaining;

  /// How far the user is from the route line, in metres.
  final double offRoute;
}

class NavRoute {
  NavRoute({
    required this.points,
    required this.steps,
    required this.destinationName,
  });

  /// Simplified polyline: start, every corner, end.
  final List<Point> points;

  /// One step per leg, plus a final arrival step.
  final List<NavStep> steps;
  final String destinationName;

  int get legCount => points.length < 2 ? 0 : points.length - 1;

  double get length {
    var sum = 0.0;
    for (var i = 0; i < legCount; i++) {
      sum += points[i].distanceTo(points[i + 1]);
    }
    return sum;
  }

  RouteProgress progress(Point p) {
    if (legCount == 0) {
      return const RouteProgress(
          segment: 0, remaining: 0, legRemaining: 0, offRoute: 0);
    }
    var bestSeg = 0;
    var bestOff = double.infinity;
    var bestT = 0.0;
    for (var i = 0; i < legCount; i++) {
      final a = points[i];
      final b = points[i + 1];
      final ab = b - a;
      final len2 = ab.dot(ab);
      final t = len2 == 0 ? 0.0 : ((p - a).dot(ab) / len2).clamp(0.0, 1.0);
      final closest = a + ab * t;
      final d = p.distanceTo(closest);
      if (d < bestOff - 1e-9) {
        bestOff = d;
        bestSeg = i;
        bestT = t;
      }
    }
    final segLen = points[bestSeg].distanceTo(points[bestSeg + 1]);
    final legRemaining = segLen * (1 - bestT);
    var remaining = legRemaining;
    for (var i = bestSeg + 1; i < legCount; i++) {
      remaining += points[i].distanceTo(points[i + 1]);
    }
    return RouteProgress(
      segment: bestSeg,
      remaining: remaining,
      legRemaining: legRemaining,
      offRoute: bestOff,
    );
  }
}

String _formatDistance(double metres) {
  final m = math.max(1, metres.round());
  return '$m m';
}

/// Signed turn angle in degrees between two directions. Positive = right
/// (because y grows downward on the map).
double _turnDegrees(Point from, Point to) {
  return math.atan2(from.cross(to), from.dot(to)) * 180 / math.pi;
}

String _turnPrefix(double deg) {
  final a = deg.abs();
  final side = deg > 0 ? 'right' : 'left';
  if (a < 20) return '';
  if (a < 50) return 'Turn slightly $side and ';
  if (a < 130) return 'Turn $side and ';
  return 'Turn sharply $side and ';
}

/// Builds the route and its text instructions from a raw A* polyline.
///
/// [destinationCentre] (e.g. the shelf centre) is used to say whether the
/// product is on your left or right when you arrive.
NavRoute buildRoute(
  List<Point> raw, {
  String destinationName = 'your destination',
  Point? destinationCentre,
}) {
  // Drop duplicate points and nearly straight corners.
  final pts = <Point>[];
  for (final p in raw) {
    if (pts.isEmpty || p.distanceTo(pts.last) > 0.05) pts.add(p);
  }
  var changed = true;
  while (changed && pts.length > 2) {
    changed = false;
    for (var i = 1; i < pts.length - 1; i++) {
      final deg = _turnDegrees(pts[i] - pts[i - 1], pts[i + 1] - pts[i]);
      if (deg.abs() < 8) {
        pts.removeAt(i);
        changed = true;
        break;
      }
    }
  }

  final steps = <NavStep>[];
  for (var i = 0; i + 1 < pts.length; i++) {
    final dir = pts[i + 1] - pts[i];
    final dist = dir.length;
    var prefix = '';
    if (i > 0) {
      prefix = _turnPrefix(_turnDegrees(pts[i] - pts[i - 1], dir));
    }
    final walk = 'walk ${_formatDistance(dist)}';
    final text = prefix.isEmpty
        ? '${walk[0].toUpperCase()}${walk.substring(1)}'
        : '$prefix$walk';
    steps.add(NavStep(text: text, distance: dist));
  }

  var arrival = "You've arrived. $destinationName is";
  if (pts.length >= 2 && destinationCentre != null) {
    final dir = pts.last - pts[pts.length - 2];
    final side = dir.cross(destinationCentre - pts.last);
    arrival += side > 0 ? ' on your right.' : ' on your left.';
  } else {
    arrival += ' right here.';
  }
  steps.add(NavStep(text: arrival, distance: 0));

  return NavRoute(
    points: pts,
    steps: steps,
    destinationName: destinationName,
  );
}
