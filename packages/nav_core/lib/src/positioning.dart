import 'dart:math' as math;

import 'geometry.dart';
import 'store_map.dart';

/// A position estimate from beacon signal strengths.
class PositionFix {
  const PositionFix({
    required this.position,
    required this.beaconsUsed,
    required this.confidence,
  });

  final Point position;
  final int beaconsUsed;

  /// 0..1. Low when only one or two beacons are heard.
  final double confidence;
}

class _Sample {
  const _Sample(this.time, this.rssi);
  final DateTime time;
  final int rssi;
}

/// Turns raw beacon RSSI readings into a position on the map.
///
/// Steps: median-filter each beacon's recent RSSI, convert to distance with the
/// log-distance path-loss model, solve for the position by weighted least
/// squares (nearer beacons count more), then smooth over time.
class PositionEstimator {
  PositionEstimator(
    this.map, {
    this.pathLossExponent = 2.5,
    this.window = const Duration(seconds: 3),
    this.smoothing = 0.35,
    this.maxBeacons = 5,
  }) : _beacons = {for (final b in map.beacons) b.key: b};

  final StoreMap map;

  /// 2.0 in open space, 2.5-3.5 indoors with shelves. Tune during calibration.
  final double pathLossExponent;
  final Duration window;

  /// 0..1, higher follows the raw estimate faster (and jitters more).
  final double smoothing;
  final int maxBeacons;

  final Map<String, Beacon> _beacons;
  final Map<String, List<_Sample>> _samples = {};
  Point? _last;

  /// Feed every sighting here. Unknown beacons are ignored.
  void addReading(String key, int rssi, DateTime time) {
    if (!_beacons.containsKey(key)) return;
    final list = _samples.putIfAbsent(key, () => []);
    list.add(_Sample(time, rssi));
    list.removeWhere((s) => time.difference(s.time) > window * 2);
  }

  void reset() {
    _samples.clear();
    _last = null;
  }

  static double rssiToDistance(int rssi, int txPower, double exponent) {
    final d = math.pow(10, (txPower - rssi) / (10 * exponent)).toDouble();
    return d.clamp(0.3, 40.0);
  }

  PositionFix? estimate(DateTime now) {
    // Median RSSI per beacon over the recent window.
    final heard = <MapEntry<Beacon, int>>[];
    _samples.forEach((key, list) {
      final recent = list
          .where((s) => now.difference(s.time) <= window)
          .map((s) => s.rssi)
          .toList()
        ..sort();
      if (recent.isEmpty) return;
      heard.add(MapEntry(_beacons[key]!, recent[recent.length ~/ 2]));
    });
    if (heard.isEmpty) return null;

    heard.sort((a, b) => b.value.compareTo(a.value)); // strongest first
    final used = heard.take(maxBeacons).toList();
    final pts = used.map((e) => e.key.position).toList();
    final dist = used
        .map((e) => rssiToDistance(e.value, e.key.txPower, pathLossExponent))
        .toList();

    Point raw;
    double confidence;
    if (used.length == 1) {
      raw = pts.first;
      confidence = 0.2;
    } else {
      raw = _weightedCentroid(pts, dist);
      if (used.length >= 3) raw = _solve(pts, dist, raw);
      confidence = math.min(1.0, used.length / 4);
    }
    raw = Point(
      raw.x.clamp(0.0, map.width),
      raw.y.clamp(0.0, map.height),
    );

    final last = _last;
    final smoothed =
        last == null ? raw : last + (raw - last) * smoothing;
    _last = smoothed;
    return PositionFix(
      position: smoothed,
      beaconsUsed: used.length,
      confidence: confidence,
    );
  }

  Point _weightedCentroid(List<Point> pts, List<double> d) {
    var sx = 0.0, sy = 0.0, sw = 0.0;
    for (var i = 0; i < pts.length; i++) {
      final w = 1 / (d[i] * d[i]);
      sx += pts[i].x * w;
      sy += pts[i].y * w;
      sw += w;
    }
    return Point(sx / sw, sy / sw);
  }

  /// Gauss-Newton on the weighted range residuals.
  Point _solve(List<Point> pts, List<double> d, Point start) {
    var p = start;
    for (var it = 0; it < 20; it++) {
      var a11 = 0.0, a12 = 0.0, a22 = 0.0, b1 = 0.0, b2 = 0.0;
      for (var i = 0; i < pts.length; i++) {
        final dx = p.x - pts[i].x;
        final dy = p.y - pts[i].y;
        final dist = math.sqrt(dx * dx + dy * dy);
        if (dist < 1e-6) continue;
        final jx = dx / dist;
        final jy = dy / dist;
        final w = 1.0 / (d[i] * d[i]);
        final res = dist - d[i];
        a11 += w * jx * jx;
        a12 += w * jx * jy;
        a22 += w * jy * jy;
        b1 += -w * jx * res;
        b2 += -w * jy * res;
      }
      final det = a11 * a22 - a12 * a12;
      if (det.abs() < 1e-9) break;
      var sx = (a22 * b1 - a12 * b2) / det;
      var sy = (-a12 * b1 + a11 * b2) / det;
      final len = math.sqrt(sx * sx + sy * sy);
      if (len > 2) {
        sx = sx * 2 / len;
        sy = sy * 2 / len;
      }
      p = Point(p.x + sx, p.y + sy);
      if (len < 0.01) break;
    }
    return p;
  }
}
