import 'dart:async';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

/// One iBeacon advertisement heard by the phone.
class BeaconSighting {
  const BeaconSighting(this.key, this.rssi, this.time);

  /// "major:minor", matching Beacon.key in the store map.
  final String key;
  final int rssi;
  final DateTime time;
}

/// Scans for the store's iBeacon-format beacons (ESP32 or commercial).
class BleScanner {
  BleScanner(this.uuid);

  /// Store beacon UUID, lowercase, no dashes.
  final String uuid;

  static const int _appleCompanyId = 0x004C;

  final _controller = StreamController<BeaconSighting>.broadcast();
  StreamSubscription<List<ScanResult>>? _sub;
  final Map<String, DateTime> _lastSeen = {};

  Stream<BeaconSighting> get sightings => _controller.stream;

  /// Starts scanning. Returns an error message, or null on success.
  Future<String?> start() async {
    final statuses = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();
    if (statuses[Permission.locationWhenInUse]?.isGranted != true) {
      return 'Location permission is needed for Bluetooth scanning.';
    }
    if (statuses[Permission.bluetoothScan]?.isPermanentlyDenied == true) {
      return 'Bluetooth permission was denied. Enable it in Settings.';
    }

    if (await FlutterBluePlus.isSupported == false) {
      return 'This phone does not support Bluetooth LE.';
    }
    var state = await FlutterBluePlus.adapterState.first;
    if (state != BluetoothAdapterState.on) {
      try {
        await FlutterBluePlus.turnOn();
      } catch (_) {
        // The user declined, or the platform cannot do it.
      }
      state = await FlutterBluePlus.adapterState.first;
      if (state != BluetoothAdapterState.on) {
        return 'Turn Bluetooth on to use live positioning.';
      }
    }

    await _sub?.cancel();
    _sub = FlutterBluePlus.onScanResults.listen(_onResults);
    await FlutterBluePlus.startScan(
      androidScanMode: AndroidScanMode.lowLatency,
      continuousUpdates: true,
    );
    return null;
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    await FlutterBluePlus.stopScan();
    _lastSeen.clear();
  }

  void _onResults(List<ScanResult> results) {
    for (final r in results) {
      final data = r.advertisementData.manufacturerData[_appleCompanyId];
      if (data == null || data.length < 23) continue;
      if (data[0] != 0x02 || data[1] != 0x15) continue; // iBeacon prefix

      final uuidHex = data
          .sublist(2, 18)
          .map((b) => b.toRadixString(16).padLeft(2, '0'))
          .join();
      if (uuidHex != uuid) continue;

      final major = (data[18] << 8) | data[19];
      final minor = (data[20] << 8) | data[21];
      final key = '$major:$minor';

      // The scan list repeats old results; only forward new advertisements.
      final prev = _lastSeen[key];
      if (prev != null && !r.timeStamp.isAfter(prev)) continue;
      _lastSeen[key] = r.timeStamp;

      _controller.add(BeaconSighting(key, r.rssi, DateTime.now()));
    }
  }

  Future<void> dispose() async {
    await stop();
    await _controller.close();
  }
}
