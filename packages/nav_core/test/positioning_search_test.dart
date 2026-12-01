import 'dart:math' as math;

import 'package:nav_core/nav_core.dart';
import 'package:test/test.dart';

StoreMap _squareRoom() => const StoreMap(
      id: 't',
      name: 'Test',
      beaconUuid: '00000000000000000000000000000000',
      width: 10,
      height: 10,
      entrance: Point(1, 9),
      objects: [],
      beacons: [
        Beacon(major: 1, minor: 1, position: Point(0, 0)),
        Beacon(major: 1, minor: 2, position: Point(10, 0)),
        Beacon(major: 1, minor: 3, position: Point(0, 10)),
        Beacon(major: 1, minor: 4, position: Point(10, 10)),
      ],
    );

int _rssiAt(Beacon b, Point p, double n) {
  final d = b.position.distanceTo(p);
  return (b.txPower - 10 * n * math.log(d) / math.ln10).round();
}

void main() {
  group('PositionEstimator', () {
    test('finds a known spot from noise-free readings', () {
      final map = _squareRoom();
      final est = PositionEstimator(map, smoothing: 1.0);
      const truth = Point(3, 4);
      final now = DateTime(2026, 1, 1);
      for (final b in map.beacons) {
        est.addReading(b.key, _rssiAt(b, truth, 2.5), now);
      }
      final fix = est.estimate(now)!;
      expect(fix.beaconsUsed, 4);
      expect(fix.position.distanceTo(truth), lessThan(1.0));
    });

    test('ignores unknown beacons and returns null with no data', () {
      final est = PositionEstimator(_squareRoom());
      est.addReading('9:9', -60, DateTime(2026, 1, 1));
      expect(est.estimate(DateTime(2026, 1, 1)), isNull);
    });

    test('old readings expire', () {
      final est = PositionEstimator(_squareRoom());
      final t0 = DateTime(2026, 1, 1);
      est.addReading('1:1', -60, t0);
      expect(est.estimate(t0.add(const Duration(seconds: 10))), isNull);
    });
  });

  group('ProductSearch', () {
    const products = [
      Product(
          id: '1',
          name: 'Sugar',
          brand: 'ABC',
          size: '1 kg',
          quantity: 12,
          shelfId: 'S1',
          row: 2),
      Product(
          id: '2',
          name: 'Sugar',
          brand: 'XYZ',
          size: '5 kg',
          quantity: 0,
          shelfId: 'S1',
          row: 3),
      Product(
          id: '3',
          name: 'Basmati Rice',
          brand: 'FreshMill',
          size: '5 kg',
          quantity: 4,
          shelfId: 'S2',
          row: 1),
    ];

    test('finds all brands and sizes of sugar, in stock first', () {
      final r = ProductSearch(products).search('sugar');
      expect(r.map((m) => m.product.id), ['1', '2']);
    });

    test('tolerates typos', () {
      final r = ProductSearch(products).search('sugr');
      expect(r.first.product.name, 'Sugar');
    });

    test('understands local words', () {
      final r = ProductSearch(products).search('chini');
      expect(r.map((m) => m.product.name).toSet(), {'Sugar'});
    });

    test('filters by brand and size', () {
      final r = ProductSearch(products).search('sugar xyz 5kg');
      expect(r.single.product.id, '2');
    });

    test('empty query returns nothing', () {
      expect(ProductSearch(products).search('  '), isEmpty);
    });
  });
}
