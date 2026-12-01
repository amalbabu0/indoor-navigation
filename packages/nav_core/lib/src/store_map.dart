import 'geometry.dart';

enum ObjectKind { wall, shelf, counter, table }

ObjectKind _kindFrom(String s) => ObjectKind.values.firstWhere(
      (k) => k.name == s,
      orElse: () => ObjectKind.shelf,
    );

/// Anything on the floor that blocks walking: wall, shelf, counter, table.
class MapObject {
  const MapObject({
    required this.id,
    required this.name,
    required this.kind,
    required this.box,
    this.rows = 3,
  });

  final String id;
  final String name;
  final ObjectKind kind;
  final Box box;

  /// Number of shelf levels (only meaningful for shelves). Row 1 is the top.
  final int rows;

  String rowLabel(int row) {
    if (rows == 3) {
      switch (row) {
        case 1:
          return 'top row';
        case 2:
          return 'middle row';
        case 3:
          return 'bottom row';
      }
    }
    return 'row $row';
  }

  factory MapObject.fromJson(Map<String, dynamic> j) => MapObject(
        id: j['id'] as String,
        name: (j['name'] as String?) ?? (j['id'] as String),
        kind: _kindFrom(j['kind'] as String),
        box: Box.fromJson(j['box'] as Map<String, dynamic>),
        rows: (j['rows'] as num?)?.toInt() ?? 3,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'kind': kind.name,
        'box': box.toJson(),
        'rows': rows,
      };
}

/// A Bluetooth beacon fixed at a known spot (an ESP32 or commercial beacon).
class Beacon {
  const Beacon({
    required this.major,
    required this.minor,
    required this.position,
    this.txPower = -59,
  });

  final int major;
  final int minor;
  final Point position;

  /// Calibrated RSSI at 1 metre, in dBm.
  final int txPower;

  String get key => '$major:$minor';

  factory Beacon.fromJson(Map<String, dynamic> j) => Beacon(
        major: (j['major'] as num).toInt(),
        minor: (j['minor'] as num).toInt(),
        position: Point.fromJson(j['position'] as Map<String, dynamic>),
        txPower: (j['txPower'] as num?)?.toInt() ?? -59,
      );

  Map<String, dynamic> toJson() => {
        'major': major,
        'minor': minor,
        'position': position.toJson(),
        'txPower': txPower,
      };
}

class StoreMap {
  const StoreMap({
    required this.id,
    required this.name,
    required this.beaconUuid,
    required this.width,
    required this.height,
    required this.entrance,
    required this.objects,
    required this.beacons,
  });

  final String id;
  final String name;

  /// The iBeacon UUID shared by all beacons of this store (lowercase, no dashes).
  final String beaconUuid;
  final double width;
  final double height;
  final Point entrance;
  final List<MapObject> objects;
  final List<Beacon> beacons;

  MapObject? objectById(String id) {
    for (final o in objects) {
      if (o.id == id) return o;
    }
    return null;
  }

  factory StoreMap.fromJson(Map<String, dynamic> j) => StoreMap(
        id: j['id'] as String,
        name: j['name'] as String,
        beaconUuid:
            (j['beaconUuid'] as String).toLowerCase().replaceAll('-', ''),
        width: (j['width'] as num).toDouble(),
        height: (j['height'] as num).toDouble(),
        entrance: Point.fromJson(j['entrance'] as Map<String, dynamic>),
        objects: (j['objects'] as List)
            .map((e) => MapObject.fromJson(e as Map<String, dynamic>))
            .toList(),
        beacons: (j['beacons'] as List)
            .map((e) => Beacon.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'beaconUuid': beaconUuid,
        'width': width,
        'height': height,
        'entrance': entrance.toJson(),
        'objects': objects.map((o) => o.toJson()).toList(),
        'beacons': beacons.map((b) => b.toJson()).toList(),
      };
}
