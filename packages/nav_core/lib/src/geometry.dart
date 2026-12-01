import 'dart:math' as math;

/// A point on the store floor. Units are metres. x grows right, y grows DOWN
/// (same as screen coordinates), so a positive cross product is a right turn.
class Point {
  const Point(this.x, this.y);

  final double x;
  final double y;

  Point operator +(Point o) => Point(x + o.x, y + o.y);
  Point operator -(Point o) => Point(x - o.x, y - o.y);
  Point operator *(double k) => Point(x * k, y * k);

  double get length => math.sqrt(x * x + y * y);
  double distanceTo(Point o) => (this - o).length;
  double dot(Point o) => x * o.x + y * o.y;
  double cross(Point o) => x * o.y - y * o.x;

  Map<String, dynamic> toJson() => {'x': x, 'y': y};

  factory Point.fromJson(Map<String, dynamic> j) =>
      Point((j['x'] as num).toDouble(), (j['y'] as num).toDouble());

  @override
  bool operator ==(Object other) =>
      other is Point && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'Point($x, $y)';
}

/// An axis-aligned rectangle (named Box so it never clashes with Flutter's Rect).
class Box {
  const Box(this.x, this.y, this.w, this.h);

  final double x;
  final double y;
  final double w;
  final double h;

  double get right => x + w;
  double get bottom => y + h;
  Point get center => Point(x + w / 2, y + h / 2);

  bool contains(Point p) => p.x >= x && p.x <= right && p.y >= y && p.y <= bottom;

  Box inflate(double d) => Box(x - d, y - d, w + 2 * d, h + 2 * d);

  /// Shortest distance from [p] to this box (0 when inside).
  double distanceToPoint(Point p) {
    final dx = math.max(math.max(x - p.x, 0.0), p.x - right);
    final dy = math.max(math.max(y - p.y, 0.0), p.y - bottom);
    return math.sqrt(dx * dx + dy * dy);
  }

  Map<String, dynamic> toJson() => {'x': x, 'y': y, 'w': w, 'h': h};

  factory Box.fromJson(Map<String, dynamic> j) => Box(
        (j['x'] as num).toDouble(),
        (j['y'] as num).toDouble(),
        (j['w'] as num).toDouble(),
        (j['h'] as num).toDouble(),
      );
}
