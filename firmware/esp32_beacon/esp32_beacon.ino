/*
  ESP32 iBeacon for the indoor navigation pilot.

  Each board broadcasts an iBeacon packet (no pairing, no Wi-Fi needed).
  The phone app reads the signal strength from several beacons to find its position.

  Works on ESP32 and ESP32-C3 with the "esp32" Arduino core (2.x or 3.x).
  Board > "ESP32 Dev Module" (or "ESP32C3 Dev Module"), then Upload.

  PER BOARD, change only BEACON_MINOR (1, 2, 3, ...). It must match the
  "minor" of that beacon in customer_app/assets/stores/*.json.
*/

#include <BLEDevice.h>
#include <BLEAdvertising.h>

// ---- Settings ----------------------------------------------------------
static const char* STORE_UUID = "8f7c2a10-5b3d-4c1e-9a6f-2d4b7e8c1a30";  // must match beaconUuid in the map
static const uint16_t BEACON_MAJOR = 1;   // one value per store
static const uint16_t BEACON_MINOR = 1;   // CHANGE THIS FOR EVERY BOARD
static const int8_t   MEASURED_POWER = -59;  // RSSI at 1 m; calibrate later
// Lower power = shorter reach = better indoor positioning.
// ESP_PWR_LVL_N12 (~ -12 dBm) is a good start for a room; use N0 or P3 for a big store.
static const esp_power_level_t TX_POWER = ESP_PWR_LVL_N9;
static const uint16_t ADV_INTERVAL = 160;  // units of 0.625 ms -> 160 = 100 ms
// ------------------------------------------------------------------------

#if ESP_ARDUINO_VERSION_MAJOR >= 3
typedef String BleBytes;
#else
typedef std::string BleBytes;
#endif

static uint8_t hexNibble(char c) {
  if (c >= '0' && c <= '9') return c - '0';
  if (c >= 'a' && c <= 'f') return c - 'a' + 10;
  if (c >= 'A' && c <= 'F') return c - 'A' + 10;
  return 0xFF;
}

// Parses "8f7c2a10-5b3d-..." into 16 bytes.
static void parseUuid(const char* s, uint8_t out[16]) {
  int n = 0;
  uint8_t hi = 0xFF;
  for (; *s && n < 16; s++) {
    uint8_t v = hexNibble(*s);
    if (v == 0xFF) continue;  // skip dashes
    if (hi == 0xFF) {
      hi = v;
    } else {
      out[n++] = (hi << 4) | v;
      hi = 0xFF;
    }
  }
}

void setup() {
  Serial.begin(115200);

  uint8_t uuid[16] = {0};
  parseUuid(STORE_UUID, uuid);

  // Apple iBeacon manufacturer data:
  // company id 0x004C (little endian), type 0x02, length 0x15, uuid, major, minor, power
  BleBytes payload;
  payload += (char)0x4C;
  payload += (char)0x00;
  payload += (char)0x02;
  payload += (char)0x15;
  for (int i = 0; i < 16; i++) payload += (char)uuid[i];
  payload += (char)(BEACON_MAJOR >> 8);
  payload += (char)(BEACON_MAJOR & 0xFF);
  payload += (char)(BEACON_MINOR >> 8);
  payload += (char)(BEACON_MINOR & 0xFF);
  payload += (char)MEASURED_POWER;

  BLEDevice::init("NavBeacon");
  BLEDevice::setPower(TX_POWER, ESP_BLE_PWR_TYPE_ADV);

  BLEAdvertisementData adv;
  adv.setFlags(0x06);  // general discoverable, BR/EDR not supported
  adv.setManufacturerData(payload);

  BLEAdvertising* advertising = BLEDevice::getAdvertising();
  advertising->setAdvertisementData(adv);
  advertising->setAdvertisementType(ADV_TYPE_NONCONN_IND);  // beacon: not connectable
  advertising->setMinInterval(ADV_INTERVAL);
  advertising->setMaxInterval(ADV_INTERVAL);
  advertising->start();

  Serial.printf("iBeacon running. major=%u minor=%u measuredPower=%d dBm\n",
                BEACON_MAJOR, BEACON_MINOR, MEASURED_POWER);
}

void loop() {
  delay(1000);  // advertising runs in the background
}
