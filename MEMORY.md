# MEMORY.md: Indoor Navigation Project (running log)

> Purpose: lets any AI model or person pick up this project with full context.
> Status: **BUILDING STARTED (turn 8).** The user said "start building the mobile app." See section 9 for build progress.
> Repo: https://github.com/amalbabu0/indoor-navigation (public). The user wants every step committed with a clear message and pushed.
> Last updated: 2026-12-02

---

## 1. Vision (user's words, summarised)
An indoor navigation product for large indoor facilities, **supermarkets first**, warehouses second.

- A customer enters the store. A QR code or link is shown at the entrance.
- The customer sees a **map of the store**: walkable paths are shown as paths. Shelves, tables, walls and counters are shown as obstacles or objects.
- A **search bar** sits on top of the map. It has two purposes:
  1. **Availability:** is this product in the shop, and in which brands, sizes and quantities?
  2. **Navigation:** start a Google-Maps-like route to the chosen product, using the shortest or easiest path.
- Example: searching "sugar" lists the brands and sizes (ABC sugar 1 kg, XYZ sugar 5 kg, and so on). The customer taps one and navigation starts.
- The blue dot moves as the customer walks, and the remaining distance shrinks.

## 2. Decisions made so far

### Positioning
- **Hardware approach: Option C, Bluetooth Low Energy (BLE) beacons plus a mobile app (or PWA wrapper).**
- Beacons are **ESP32** boards. The user already owns a bunch.
- The customer's phone reads signal strength (RSSI) from several beacons. Position is calculated from those readings.
- **Live position (blue dot) is needed from day one.**
- Wi-Fi positioning is **not** used for now. Wi-Fi exists in the test apartment, but the decision is Bluetooth only.
- The route starts from the user's live position. The entrance is the fallback start.

### Scope of version 1 (the base level)
- **Target: supermarket, single floor only.** Warehouse is a later step.
- **Language: English only.**
- **Navigation to ONE product at a time.**
- **Turn-by-turn TEXT instructions** are included.
- **Search must handle synonyms and typos** (for example "sugar" vs. "chini").
- **Map detail goes down to the shelf level**: shelf number, row (top, middle, bottom) and so on. Every shelf and every detail should be there.
- **Product data** (manually added by staff): name, brand, size, quantity and shelf location. Stock count is shown, with in-stock and out-of-stock status.

### Users and roles
| Role | What they do |
|---|---|
| **Customer** | Opens the app, searches, gets a route and navigates. |
| **Staff** | Uses the app to add products manually. Sets which shelf and row a product sits on. Updates quantities. Edits some details. |
| **Store owner** | Views stock levels. Sees what is out of stock and what is in stock. |
| **Our executive (B2B)** | Our own team visits each client and **creates the digital map for them**. Owners do not map the shop themselves. |

- It is a **B2B product**. Our executives set up each store directly.
- In the warehouse version, the staff who place goods keep the data updated (second step).

### Map creation
- Our executives create the map, so the **owner walking the boundary** idea is parked ("leave it for now").
- **Pilot map workflow (user's decision, 2nd turn):**
  1. The user provides a **drone photograph** (or floor plan) of the pilot site (their apartment).
  2. An AI model turns the image into a **map draft** (walls, rooms, shelves, objects). The user can correct it.
  3. After the map exists, the **user walks the site with their Android phone** so the app reads the **walkable paths** (and the beacon signals).
  4. This is for the design and pilot phase only, building a **single map** now.
  5. Once it works, the same flow becomes a reusable feature (page or function) for all later projects: upload a drawn graph or photo, an AI model builds the map, a person walks to confirm the walkable areas.
- Open question: whether the map can be built from signals alone. Raw phone and BLE signals are too noisy for an accurate floor map. The recommendation is a **map editor tool** (draw walls, shelves, aisles on a grid or over a floor-plan image) plus a **survey walk** to calibrate beacon positions and signal readings.

## 3. Parked for a later version (do NOT build in v1)
- Multi-item shopping list with an optimised order (Phase 2).
- Avoiding blocked or crowded aisles, using live phone and device counts from Bluetooth (Phase 2).
- Voice instructions (not mentioned. Assume later).
- Accessibility routing and one-way aisles (not discussed. Later).
- Warehouse support (second priority).
- **Business items, all marked VERSION 2 (user's decision):**
  - Who pays and the business model, pricing and subscriptions.
  - Multiple stores per owner, and chains with different layouts.
  - Analytics for owners (most-searched products, movement heatmaps). Note the privacy rules for customer location data.
  - **Promotions and sponsored product placement in search results. ⭐ REMINDER FLAG: the user said this idea "strikes" them and wants it saved. Remind the user about it when planning Version 2.**
- Reusable "map from drawing or photo" tool (see section 2, Map creation): build it after the pilot map works.
- Multi-floor buildings.

## 4. Pilot / testing plan
- **Test site: the user's own apartment.** The user will provide the floor plan.
- Hardware: a bunch of ESP32 boards, plugged in as BLE beacons. Wi-Fi is available but not used for positioning.
- No fixed timeline. The user is planning first.

## 5. Technical notes and constraints discovered
- **Web browsers cannot passively scan BLE.** iOS Safari does not support Web Bluetooth. Android Chrome only allows it after a user tap, and background scanning is experimental. So live Bluetooth tracking needs a **native or cross-platform app**, not a plain website. A QR code can lead to the app install page or deep link.
- Phone motion sensors alone drift quickly, so beacons are the main positioning source, and phone sensors are a smoothing aid.
- BLE RSSI is noisy and needs filtering (moving average or Kalman filter) plus a calibration or fingerprint survey.

## 5b. CONFIRMED stack decisions (turn 3)
- **App: Flutter.** Confirmed. The user only has an Android phone now, so develop and test on Android first. iOS comes later from the same codebase.
- **Backend database: Aiven** (user confirmed in turn 4: "Aiven DB"). **Supabase is NOT used** and neither is Redis, so the earlier Supabase and Redis readings are void.
- Aiven offers managed PostgreSQL, so the plan is Postgres on Aiven. Auth, the API and realtime updates are not bundled as they would be in Supabase, so a small API server is needed (to be chosen when building starts).
- **Web hosting if needed: Vercel** (for the web map editor or the QR landing page).
- Beacons: ESP32 (already owned).

## 5c. More confirmed decisions (turn 5)
- **API server: Dart** (same language as Flutter, so models and map logic can be shared). Candidate frameworks: Dart Frog or Shelf. Choose when building starts.
- **The app must work offline** once the store map is downloaded.
- **Two separate apps** (user's decision):
  1. **Customer app**: search, map, live position, text turn-by-turn navigation.
  2. **Owner and staff app**: login with roles, add products, set shelf and row, update quantities, view stock and out-of-stock.
  - Both apps share one Dart code package (map model, pathfinding, data models) in a single repo.
- **Production customer flow (as described by the user):**
  1. Customer scans the QR at the store entrance, which opens the app download link.
  2. The customer installs and opens the app.
  3. The customer scans the QR again inside the app.
  4. The app asks to **download the store's map** (the offline map package), then the map opens.
  - Suggested improvement: the QR carries a store ID and a deep link, so after install the app can open the store directly without a second scan. Keep the in-app scan as a fallback. (Not yet agreed.)
- **Map download size (estimate):** the map is vector data (walls, shelves, paths, beacon positions), so it is small.
  - Large supermarket: about 0.2–2 MB for the map itself, about 1–5 MB for a product catalogue of 10-50k items (compressed), so **roughly 2–10 MB total**.
  - Large warehouse: map under about 5 MB, catalogue of 100k+ SKUs about 10–30 MB, so **roughly 10–35 MB**.
  - Product photos are the main thing that could make it larger, so load them on demand, not in the download. A raster floor-plan background image would add about 1–5 MB.
  - Stock counts change often, so they sync as small updates when online, rather than in the big download.

## 5d. More confirmed decisions (turn 7)
- A map package of up to about 35 MB is acceptable (warehouse worst case).
- The map is **downloaded automatically** on the first scan of the store QR. No manual download step.
- **Product images: Cloudflare R2**, served through the **Cloudflare CDN** (loaded on demand, not in the map download).
- **Stock counts sync only while online.** The offline app shows the last synced counts, labelled with their sync time (suggested).
- Hosting research (turn 6): Dart API options are Google Cloud Run (free tier, card needed), Render (free, sleeps when idle), Fly.io (free tier unclear). Vercel does not run Dart, so use it only for web pages. Not yet decided.
- Hardware research (turn 6): no ESP board is inherently more accurate for BLE positioning. Accuracy comes from beacon density, placement and calibration. External-antenna boards (XIAO ESP32C3, DevKitM-1U) give a slightly more stable signal. Pilot uses the ESP32s the user already owns. Which models they own is still unknown. Commercial beacons seen in India: Minew BeaconPlus E7 (Zbotic, about Rs 1,256), BlueBee Lite (Ethicstech, Chennai, about Rs 370).

## 6. Original tech stack proposal (superseded where section 5b says otherwise)
| Layer | Suggestion | Why |
|---|---|---|
| Beacons | ESP32 running the Arduino framework or ESP-IDF, advertising BLE (iBeacon or custom packet with a fixed ID, no connection needed) | Cheap, the user already has them, and they are easy to power and place. |
| Customer and staff app | **Flutter** (or React Native), a single codebase for Android and iOS, with a BLE scanning library | Real BLE scanning works in the background, and both stores are covered by one codebase. |
| Map editor (executive tool) | Web app (React and canvas or SVG) | Easier for drawing on a laptop. |
| Backend | **Supabase** (Postgres, auth, realtime) or Node.js with Postgres | Fast to build, with roles and live stock updates. |
| Pathfinding | **A\*** on a navigation graph or grid built from the walkable-path layer | Shortest route, and it extends later to avoid crowds. |
| Positioning | Weighted trilateration from filtered RSSI, then **fingerprinting** for accuracy. Snap the position to the walkable path. | Gives about 2-4 m accuracy with beacons every 4-6 m. |
| Search | Fuzzy matching (trigram or Fuse.js) plus a synonyms table | Handles typos and alternate names. |

Rough beacon density: one ESP32 every 4-6 m, with extras at corners and aisle ends. For the apartment test, start with 4-6 boards.

## 7. Open items / still needed from the user
- Apartment floor plan (to design and test the map editor and positioning).
- Confirm which Aiven service (PostgreSQL is the suggestion) and what API layer sits between the app and the database.
- Drone photo or floor plan of the pilot site (the user said they will provide it).
- Confirm the customer install flow (QR leads to app install). A PWA cannot do live BLE on iPhone.
- Remind the user about the sponsored placement idea when Version 2 planning starts.
- Any data-privacy position on tracking customer location (it matters when crowd analytics arrive in Phase 2).

## 8. Conversation log
**Turn 1, user:** Described the idea. Entrance QR or link opens a map of the store with walkable paths, shelves, tables, walls and counters. A search bar finds products, and results show brand and size options. Selecting one starts Google-Maps-style shortest-path navigation. The owner would map the shop by walking the boundaries, then edit it. Positioning would use Bluetooth or Wi-Fi modules, with the site reading signal strength. The user asked me to ask clarifying questions and **not to build until told to start building**.

**Turn 1, assistant:** Warned that a website cannot passively read BLE (iOS and Chrome limits) and that phone sensors alone make a poor mapper. Offered options A (QR markers plus step sensing), B (route from the entrance only), C (BLE beacons plus app), D (Wi-Fi). Asked about 26 clarifying questions.

**Turn 2, user answers:**
- Chose **option C (BLE beacons plus mobile app or PWA)**. Wants **live position from day one**, and routes from the user's location or the entrance.
- Supermarket first, single floor, warehouse second. English only.
- Mapping: the owner's walk is parked. Our executives will create the maps (B2B).
- Shelf-level detail needed (middle shelf and so on). Staff add products and shelf locations, plus counts, so the owner sees stock and out-of-stock.
- Product fields: name, brand, size. Manually added by staff. Search needs synonyms and typo handling.
- Single-product navigation now. Multi-item lists, crowd or blocked-path avoidance (using device counts via Bluetooth) come in the next phase. Text turn-by-turn instructions are needed now.
- Business model and subscription: next phase.
- Asked the assistant to **suggest the best hardware and mobile stack** (see section 6).
- Pilot: the user's apartment, with the plan to be provided. The user has many ESP32s. Wi-Fi is available but Bluetooth is the choice. No timeline.
- Asked for this **MEMORY.md** capturing the whole chat so any AI model can continue later.

**Turn 2, assistant:** Created this file. No code written. Waiting for "start building."

**Turn 3, user:**
- All business questions (who pays, multiple stores, analytics, promotions or sponsored placement) are **Version 2**. Sponsored placement (question 21) especially interests them: save it and remind them later.
- **Flutter confirmed**, because they only have Android now (iOS later).
- Backend for testing: Supabase (plus Redis?). Database hosting: "Ivan DB" (Aiven?). Hosting if needed: Vercel.
- Pilot: single map from a **drone photo**. An AI model builds the map, then the user walks with their phone to capture walkable paths. Later this becomes a reusable feature for all projects.

**Turn 3, assistant:** Updated this file. Still no code. Waiting for "start building."

**Turn 4, user:** Clarified the backend database is **Aiven DB**. Not Supabase, not Redis.

**Turn 4, assistant:** Corrected section 5b. Still no code.

**Turn 4b, assistant:** Recommended hardware: reuse the owned ESP32s for the pilot, and buy ESP32-C3 SuperMini (about $2-4) if more are needed. Beacons only advertise BLE and need no Wi-Fi. Wi-Fi matters only for Version 2 crowd counting (ESP32-S3 or classic). Commercial battery beacons suit real stores later. Asked 15 technical questions.

**Turn 5, user:** Backend in **Dart**. App must work **offline**. Production flow: scan QR, get the app download link, install, scan the QR again in the app, then download the map. Asked how big the map is for a large warehouse or supermarket. Wants **two apps**: one for customers, one for owner and staff.

**Turn 5, assistant:** Answered the size estimate (about 2-10 MB supermarket, 10-35 MB warehouse). Recorded the decisions in section 5c. Still no code.

**Turn 6, user:** Asked whether a Dart API can be hosted free, and for commercial beacons in Chennai and ESP boards on Robu.in and Robotrace. **Assistant:** searched and answered (see section 5d). Robotrace could not be found.

**Turn 7, user:** The 35 MB worst-case map is fine. The map auto-downloads. Product images come from Cloudflare R2 with its CDN. Stock sync is online only. **Assistant:** recorded in section 5d.

## 9. Build progress (turn 8 onward)
- **User instructions:** start building the mobile app (the customer app first). The user will get ESP32 boards and set them up. Create a **public GitHub repo under account `amalbabu0`** and **commit and push after every step with clear messages**.
- **Toolchain:** Flutter, Dart and the Android SDK are **not installed** on the user's PC (Windows 11). The user chose to install them. Until then nothing has been compiled or tested.
- **Repo layout:**
  - `packages/nav_core`: Dart logic (geometry, store map, product, A* pathfinding, directions, BLE positioning, fuzzy search) plus tests.
  - `customer_app`: Flutter customer app (map painter, search, live BLE scanner, navigation panel, simulation mode by tapping the map).
  - `customer_app/assets/stores/demo_store.json`: placeholder 24 m x 14 m supermarket with 9 beacons and 16 products. To be replaced by the user's apartment plan.
  - `firmware/esp32_beacon`: Arduino sketch, ESP32 as iBeacon (set `BEACON_MINOR` per board).
  - `setup.ps1`: generates the Android project, adds Bluetooth permissions, runs `flutter pub get` and `dart test`.
- **Design choices made while building:** beacons use the iBeacon format with a store-wide UUID, major = store, minor = beacon number. The phone converts RSSI to distance (path-loss exponent 2.5, tune later) and solves the position by weighted least squares. The blue dot is snapped onto the walkable grid. The map objects are axis-aligned boxes in metres (y grows down).
- **Next steps:** (1) user installs Flutter and Android Studio, runs `setup.ps1`, we fix compile errors; (2) user flashes ESP32s and places them; (3) replace the demo store with the apartment plan (drone photo to map draft, then a walking survey); (4) calibrate `txPower` and the path-loss exponent per beacon; (5) staff/owner app, Dart API and Aiven database, QR map download.

---
*Update this file after every significant decision. Keep section 2 (decisions) and section 3 (parked) current.*
