import 'dart:convert';
import 'dart:io';

import 'package:nav_core/nav_core.dart';
import 'package:test/test.dart';

/// Checks that the demo store shipped with the customer app is valid and that
/// every product can actually be reached from the entrance.
void main() {
  final file = File('../../customer_app/assets/stores/demo_store.json');

  test('demo store parses and every product is reachable', () {
    final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final map = StoreMap.fromJson(json['map'] as Map<String, dynamic>);
    final products = (json['products'] as List)
        .map((e) => Product.fromJson(e as Map<String, dynamic>))
        .toList();
    final grid = NavGrid.fromMap(map);

    expect(grid.isWalkablePoint(map.entrance), isTrue);
    for (final b in map.beacons) {
      expect(b.position.x, inInclusiveRange(0, map.width));
      expect(b.position.y, inInclusiveRange(0, map.height));
    }
    for (final p in products) {
      final shelf = map.objectById(p.shelfId);
      expect(shelf, isNotNull, reason: '${p.id} references ${p.shelfId}');
      final path = grid.findPathToObject(map.entrance, shelf!);
      expect(path, isNotNull, reason: 'no path to ${p.name} (${p.id})');
      final route = buildRoute(path!,
          destinationName: p.name, destinationCentre: shelf.box.center);
      expect(route.steps, isNotEmpty);
    }
  });
}
