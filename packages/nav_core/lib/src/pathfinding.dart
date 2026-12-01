import 'dart:math' as math;

import 'geometry.dart';
import 'store_map.dart';

/// Walkable-area grid built from a [StoreMap], with A* search.
///
/// Every cell whose centre lies inside an object (inflated by [clearance]
/// so people do not brush the shelves) is blocked. Everything else is walkable.
class NavGrid {
  NavGrid._(this.cell, this.cols, this.rows, this.width, this.height, this._blocked);

  factory NavGrid.fromMap(
    StoreMap map, {
    double cell = 0.25,
    double clearance = 0.2,
  }) {
    final cols = (map.width / cell).ceil();
    final rows = (map.height / cell).ceil();
    final blocked = List<bool>.filled(cols * rows, false);
    final boxes = map.objects.map((o) => o.box.inflate(clearance)).toList();
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final centre = Point((c + 0.5) * cell, (r + 0.5) * cell);
        for (final b in boxes) {
          if (b.contains(centre)) {
            blocked[r * cols + c] = true;
            break;
          }
        }
      }
    }
    return NavGrid._(cell, cols, rows, map.width, map.height, blocked);
  }

  final double cell;
  final int cols;
  final int rows;
  final double width;
  final double height;
  final List<bool> _blocked;

  static const double _sqrt2 = 1.4142135623730951;
  static const List<(int, int)> _dirs = [
    (1, 0), (-1, 0), (0, 1), (0, -1),
    (1, 1), (1, -1), (-1, 1), (-1, -1),
  ];

  bool walkable(int c, int r) =>
      c >= 0 && r >= 0 && c < cols && r < rows && !_blocked[r * cols + c];

  int cellCol(Point p) => (p.x / cell).floor().clamp(0, cols - 1);
  int cellRow(Point p) => (p.y / cell).floor().clamp(0, rows - 1);
  Point cellCentre(int c, int r) => Point((c + 0.5) * cell, (r + 0.5) * cell);

  bool isWalkablePoint(Point p) =>
      p.x >= 0 && p.y >= 0 && p.x < width && p.y < height &&
      walkable(cellCol(p), cellRow(p));

  /// Nearest walkable cell to [p], or null if the whole map is blocked.
  (int, int)? nearestWalkable(Point p) {
    final c0 = cellCol(p);
    final r0 = cellRow(p);
    final maxRing = math.max(cols, rows);
    (int, int)? best;
    var bestDist = double.infinity;
    int? foundRing;
    for (var ring = 0; ring <= maxRing; ring++) {
      if (foundRing != null && ring > foundRing + 1) break;
      for (var r = r0 - ring; r <= r0 + ring; r++) {
        for (var c = c0 - ring; c <= c0 + ring; c++) {
          final onRing = (r - r0).abs() == ring || (c - c0).abs() == ring;
          if (!onRing || !walkable(c, r)) continue;
          final d = cellCentre(c, r).distanceTo(p);
          if (d < bestDist) {
            bestDist = d;
            best = (c, r);
            foundRing ??= ring;
          }
        }
      }
    }
    return best;
  }

  /// Moves [p] onto the walkable area (returns [p] itself when already there).
  Point snap(Point p) {
    if (isWalkablePoint(p)) return p;
    final n = nearestWalkable(p);
    return n == null ? p : cellCentre(n.$1, n.$2);
  }

  /// True if the straight line a-b stays on walkable cells.
  bool lineOfSight(Point a, Point b) {
    final dist = a.distanceTo(b);
    final steps = math.max(1, (dist / (cell / 2)).ceil());
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final p = Point(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t);
      if (!walkable(cellCol(p), cellRow(p))) return false;
    }
    return true;
  }

  /// Shortest path between two points, or null if unreachable.
  List<Point>? findPath(Point from, Point to) {
    final g = nearestWalkable(to);
    if (g == null) return null;
    final goalCentre = cellCentre(g.$1, g.$2);
    final path = _search(
      from,
      (c, r) => c == g.$1 && r == g.$2,
      (c, r) => cellCentre(c, r).distanceTo(goalCentre),
    );
    if (path != null && isWalkablePoint(to)) {
      path[path.length - 1] = to;
    }
    return path;
  }

  /// Shortest path to the nearest walkable spot beside [target]
  /// (a shelf or counter), picking whichever side is closest.
  List<Point>? findPathToObject(Point from, MapObject target) {
    final reach = 0.2 + cell * 1.5;
    final box = target.box;
    return _search(
      from,
      (c, r) => box.distanceToPoint(cellCentre(c, r)) <= reach,
      (c, r) => math.max(0.0, box.distanceToPoint(cellCentre(c, r)) - reach),
    );
  }

  List<Point>? _search(
    Point from,
    bool Function(int c, int r) isGoal,
    double Function(int c, int r) heuristic,
  ) {
    final s = nearestWalkable(from);
    if (s == null) return null;
    final n = cols * rows;
    final g = List<double>.filled(n, double.infinity);
    final parent = List<int>.filled(n, -1);
    final closed = List<bool>.filled(n, false);
    final heap = _Heap();
    final startIdx = s.$2 * cols + s.$1;
    g[startIdx] = 0;
    heap.push(heuristic(s.$1, s.$2), startIdx);

    while (!heap.isEmpty) {
      final cur = heap.pop();
      if (closed[cur]) continue;
      closed[cur] = true;
      final c = cur % cols;
      final r = cur ~/ cols;
      if (isGoal(c, r)) {
        return _reconstruct(cur, parent, from, s);
      }
      for (final d in _dirs) {
        final nc = c + d.$1;
        final nr = r + d.$2;
        if (!walkable(nc, nr)) continue;
        final diagonal = d.$1 != 0 && d.$2 != 0;
        if (diagonal && (!walkable(c + d.$1, r) || !walkable(c, r + d.$2))) {
          continue; // no cutting corners
        }
        final ni = nr * cols + nc;
        if (closed[ni]) continue;
        final ng = g[cur] + (diagonal ? _sqrt2 : 1.0) * cell;
        if (ng < g[ni]) {
          g[ni] = ng;
          parent[ni] = cur;
          heap.push(ng + heuristic(nc, nr), ni);
        }
      }
    }
    return null;
  }

  List<Point> _reconstruct(int goal, List<int> parent, Point from, (int, int) s) {
    final cells = <Point>[];
    var cur = goal;
    while (cur != -1) {
      cells.add(cellCentre(cur % cols, cur ~/ cols));
      cur = parent[cur];
    }
    final pts = cells.reversed.toList();
    pts[0] = isWalkablePoint(from) ? from : cellCentre(s.$1, s.$2);
    return _smooth(pts);
  }

  /// "String pulling": drops intermediate points that have a clear line of sight.
  List<Point> _smooth(List<Point> pts) {
    if (pts.length < 3) return pts;
    final out = <Point>[pts.first];
    var anchor = 0;
    while (anchor < pts.length - 1) {
      var far = anchor + 1;
      for (var j = pts.length - 1; j > anchor + 1; j--) {
        if (lineOfSight(pts[anchor], pts[j])) {
          far = j;
          break;
        }
      }
      out.add(pts[far]);
      anchor = far;
    }
    return out;
  }
}

/// Minimal binary min-heap of (priority, cell index).
class _Heap {
  final List<double> _f = [];
  final List<int> _i = [];

  bool get isEmpty => _i.isEmpty;

  void push(double f, int i) {
    _f.add(f);
    _i.add(i);
    var c = _i.length - 1;
    while (c > 0) {
      final p = (c - 1) >> 1;
      if (_f[p] <= _f[c]) break;
      _swap(p, c);
      c = p;
    }
  }

  int pop() {
    final top = _i[0];
    final lastF = _f.removeLast();
    final lastI = _i.removeLast();
    if (_i.isNotEmpty) {
      _f[0] = lastF;
      _i[0] = lastI;
      var c = 0;
      while (true) {
        final l = 2 * c + 1;
        final r = l + 1;
        var m = c;
        if (l < _i.length && _f[l] < _f[m]) m = l;
        if (r < _i.length && _f[r] < _f[m]) m = r;
        if (m == c) break;
        _swap(c, m);
        c = m;
      }
    }
    return top;
  }

  void _swap(int a, int b) {
    final tf = _f[a];
    _f[a] = _f[b];
    _f[b] = tf;
    final ti = _i[a];
    _i[a] = _i[b];
    _i[b] = ti;
  }
}
