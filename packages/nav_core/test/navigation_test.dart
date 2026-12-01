import 'package:nav_core/nav_core.dart';
import 'package:test/test.dart';

/// 10 m x 6 m room with one long shelf in the middle.
StoreMap _room() => const StoreMap(
      id: 't',
      name: 'Test',
      beaconUuid: '00000000000000000000000000000000',
      width: 10,
      height: 6,
      entrance: Point(1, 5),
      objects: [
        MapObject(
          id: 'S1',
          name: 'Shelf 1',
          kind: ObjectKind.shelf,
          box: Box(3, 2.5, 4, 1),
        ),
      ],
      beacons: [],
    );

void main() {
  group('NavGrid', () {
    test('blocks the shelf and leaves open floor walkable', () {
      final grid = NavGrid.fromMap(_room());
      expect(grid.isWalkablePoint(const Point(5, 3)), isFalse);
      expect(grid.isWalkablePoint(const Point(1, 1)), isTrue);
    });

    test('path goes around the shelf, not through it', () {
      final grid = NavGrid.fromMap(_room());
      final path = grid.findPath(const Point(1, 3), const Point(9, 3))!;
      for (var i = 0; i + 1 < path.length; i++) {
        expect(grid.lineOfSight(path[i], path[i + 1]), isTrue);
      }
      final direct = const Point(1, 3).distanceTo(const Point(9, 3));
      var len = 0.0;
      for (var i = 0; i + 1 < path.length; i++) {
        len += path[i].distanceTo(path[i + 1]);
      }
      expect(len, greaterThan(direct));
    });

    test('findPathToObject ends beside the shelf', () {
      final map = _room();
      final grid = NavGrid.fromMap(map);
      final shelf = map.objectById('S1')!;
      final path = grid.findPathToObject(map.entrance, shelf)!;
      expect(shelf.box.distanceToPoint(path.last), lessThan(0.8));
    });

    test('snap moves a blocked point onto the floor', () {
      final grid = NavGrid.fromMap(_room());
      final p = grid.snap(const Point(5, 3));
      expect(grid.isWalkablePoint(p), isTrue);
    });
  });

  group('directions', () {
    test('an L-shaped path says turn right', () {
      // East then south on screen: a right turn.
      final route = buildRoute(
        const [Point(0, 0), Point(5, 0), Point(5, 4)],
        destinationName: 'Sugar',
        destinationCentre: const Point(6, 4),
      );
      expect(route.steps.length, 3);
      expect(route.steps[0].text, 'Walk 5 m');
      expect(route.steps[1].text, 'Turn right and walk 4 m');
      expect(route.steps[2].text, contains('Sugar'));
    });

    test('progress reports remaining distance', () {
      final route = buildRoute(const [Point(0, 0), Point(10, 0)]);
      final p = route.progress(const Point(4, 0));
      expect(p.remaining, closeTo(6, 1e-9));
      expect(p.offRoute, closeTo(0, 1e-9));
    });

    test('collinear points are merged', () {
      final route = buildRoute(const [Point(0, 0), Point(2, 0), Point(5, 0)]);
      expect(route.points.length, 2);
    });
  });
}
