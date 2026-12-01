# Indoor Navigation

Indoor navigation for supermarkets (warehouses later). A customer opens the app, searches a
product, and follows a blue dot along the shortest walkable route with turn-by-turn text.
Position comes from Bluetooth beacons (ESP32 boards) placed around the store.

Full plan, decisions and chat history: [MEMORY.md](MEMORY.md).

## What is here (version 1, supermarket)

| Folder | What it is |
|---|---|
| `packages/nav_core` | Pure Dart logic shared by all apps: map model, A* pathfinding, text directions, BLE positioning, fuzzy product search. Has unit tests. |
| `customer_app` | Flutter app (Android first): map, search, live Bluetooth position, navigation. Loads a demo store. |
| `firmware/esp32_beacon` | Arduino sketch that turns an ESP32 into an iBeacon. |

Not built yet: owner/staff app, Dart API + Aiven database, QR to map download, map editor,
drone-photo-to-map.

## Run it

1. Install [Flutter](https://docs.flutter.dev/get-started/install/windows/mobile) and Android Studio (includes the Android SDK).
2. Enable USB debugging on your Android phone and plug it in.
3. From this folder: `powershell -ExecutionPolicy Bypass -File .\setup.ps1`
4. `cd customer_app` then `flutter run`

**Without any hardware:** keep "Simulation" on and tap the map to move yourself, then search "sugar".

## Flash the ESP32 beacons

1. Install the Arduino IDE and add the "esp32" board package.
2. Open `firmware/esp32_beacon/esp32_beacon.ino`.
3. Set `BEACON_MINOR` to 1 for the first board, 2 for the second, and so on.
4. Upload, then power the board from USB.
5. Beacon positions in `customer_app/assets/stores/demo_store.json` are placeholders. Edit the `beacons`
   list (x, y in metres) to match where you actually put each board, and change the map to your apartment.

## Status

The code is written but has **not been compiled or tested yet** (Flutter and Dart were not installed
when it was written). Run `setup.ps1`; it runs the Dart tests. Expect a few small fixes on first run.
