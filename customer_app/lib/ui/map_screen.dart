import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nav_core/nav_core.dart';

import '../data/store_repository.dart';
import '../services/ble_scanner.dart';
import 'map_painter.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key, required this.data});

  final StoreData data;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  late final StoreMap _map = widget.data.map;
  late final NavGrid _grid = NavGrid.fromMap(_map);
  late final ProductSearch _search = ProductSearch(widget.data.products);
  late final PositionEstimator _estimator = PositionEstimator(_map);
  late final BleScanner _scanner = BleScanner(_map.beaconUuid);

  final _queryController = TextEditingController();
  final _focus = FocusNode();

  StreamSubscription<BeaconSighting>? _sightSub;
  Timer? _ticker;

  late Point _pos = _map.entrance;
  bool _live = false;
  bool _showBeacons = false;
  String? _bleMessage;
  int _beaconsHeard = 0;

  List<ProductMatch> _results = const [];
  Product? _selected;
  NavRoute? _route;
  RouteProgress? _progress;
  bool _arrived = false;
  DateTime _lastReroute = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void dispose() {
    _ticker?.cancel();
    _sightSub?.cancel();
    _scanner.dispose();
    _queryController.dispose();
    _focus.dispose();
    super.dispose();
  }

  // ---- positioning ----

  Future<void> _setLive(bool on) async {
    if (!on) {
      _ticker?.cancel();
      await _sightSub?.cancel();
      await _scanner.stop();
      setState(() {
        _live = false;
        _bleMessage = null;
        _beaconsHeard = 0;
      });
      return;
    }
    final error = await _scanner.start();
    if (!mounted) return;
    if (error != null) {
      setState(() => _bleMessage = error);
      return;
    }
    _estimator.reset();
    _sightSub = _scanner.sightings.listen(
      (s) => _estimator.addReading(s.key, s.rssi, s.time),
    );
    _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) => _tick());
    setState(() {
      _live = true;
      _bleMessage = 'Scanning for beacons...';
    });
  }

  void _tick() {
    final fix = _estimator.estimate(DateTime.now());
    if (fix == null) {
      if (mounted) setState(() => _beaconsHeard = 0);
      return;
    }
    setState(() {
      _pos = _grid.snap(fix.position);
      _beaconsHeard = fix.beaconsUsed;
      _bleMessage = null;
    });
    _onMoved();
  }

  void _tapMap(Point p) {
    if (_live) return; // taps only move you in simulation mode
    setState(() => _pos = _grid.snap(p));
    _onMoved();
  }

  void _onMoved() {
    final route = _route;
    if (route == null) return;
    final prog = route.progress(_pos);
    final arrived = prog.remaining < 1.2;
    if (!arrived &&
        prog.offRoute > 2.0 &&
        DateTime.now().difference(_lastReroute) > const Duration(seconds: 3)) {
      _buildRoute();
      return;
    }
    setState(() {
      _progress = prog;
      _arrived = arrived;
    });
  }

  // ---- search and routing ----

  void _onQueryChanged(String q) {
    setState(() {
      _results = _search.search(q);
      if (q.trim().isEmpty) _clearRoute();
    });
  }

  void _select(Product p) {
    _focus.unfocus();
    _queryController.text = '${p.name} ${p.brand} ${p.size}';
    setState(() {
      _selected = p;
      _results = const [];
    });
    _buildRoute();
  }

  void _buildRoute() {
    final p = _selected;
    if (p == null) return;
    final shelf = _map.objectById(p.shelfId);
    if (shelf == null) return;
    _lastReroute = DateTime.now();
    final path = _grid.findPathToObject(_pos, shelf);
    if (path == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No walkable path found to that shelf.')),
      );
      return;
    }
    final route = buildRoute(
      path,
      destinationName: '${p.name} (${p.brand})',
      destinationCentre: shelf.box.center,
    );
    final prog = route.progress(_pos);
    setState(() {
      _route = route;
      _progress = prog;
      _arrived = prog.remaining < 1.2;
    });
  }

  void _clearRoute() {
    _selected = null;
    _route = null;
    _progress = null;
    _arrived = false;
  }

  // ---- UI ----

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(child: _buildMap()),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSearchBar(),
                  if (_results.isNotEmpty) _buildResults(),
                  const SizedBox(height: 6),
                  _buildModeRow(),
                ],
              ),
            ),
          ),
          if (_route != null)
            Positioned(left: 10, right: 10, bottom: 10, child: SafeArea(child: _buildNavPanel())),
        ],
      ),
    );
  }

  Widget _buildMap() {
    return LayoutBuilder(builder: (context, c) {
      final size = Size(c.maxWidth, c.maxHeight);
      final t = MapTransform.fit(size, _map);
      return InteractiveViewer(
        minScale: 0.8,
        maxScale: 6,
        child: SizedBox(
          width: size.width,
          height: size.height,
          child: GestureDetector(
            onTapUp: (d) => _tapMap(t.toMap(d.localPosition)),
            child: CustomPaint(
              size: size,
              painter: MapPainter(
                map: _map,
                position: _pos,
                route: _route,
                selectedObjectId: _selected?.shelfId,
                showBeacons: _showBeacons,
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _buildSearchBar() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: TextField(
        controller: _queryController,
        focusNode: _focus,
        onChanged: _onQueryChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Search a product (try "sugar" or "chini")',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _queryController.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _queryController.clear();
                    setState(() {
                      _results = const [];
                      _clearRoute();
                    });
                  },
                ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
        ),
      ),
    );
  }

  Widget _buildResults() {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 340),
      child: Card(
        elevation: 4,
        child: ListView.separated(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          itemCount: _results.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, i) {
            final p = _results[i].product;
            return ListTile(
              title: Text('${p.name} · ${p.brand}'),
              subtitle: Text('${p.size} · ${p.locationLabel(_map)}'),
              trailing: _stockChip(p),
              onTap: () => _select(p),
            );
          },
        ),
      ),
    );
  }

  Widget _stockChip(Product p) {
    final ok = p.inStock;
    return Chip(
      visualDensity: VisualDensity.compact,
      label: Text(ok ? 'In stock (${p.quantity})' : 'Out of stock'),
      backgroundColor: ok ? Colors.green.shade50 : Colors.red.shade50,
      side: BorderSide(color: ok ? Colors.green.shade300 : Colors.red.shade300),
    );
  }

  Widget _buildModeRow() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.bluetooth_searching, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(_live
                      ? 'Live Bluetooth ($_beaconsHeard beacons)'
                      : 'Simulation: tap the map to move'),
                ),
                Switch(value: _live, onChanged: _setLive),
              ],
            ),
            if (_bleMessage != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(_bleMessage!, style: const TextStyle(fontSize: 12, color: Colors.deepOrange)),
              ),
            Row(
              children: [
                const Icon(Icons.sensors, size: 18),
                const SizedBox(width: 8),
                const Expanded(child: Text('Show beacon positions')),
                Switch(value: _showBeacons, onChanged: (v) => setState(() => _showBeacons = v)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavPanel() {
    final route = _route!;
    final prog = _progress;
    final stepIndex = _arrived ? route.steps.length - 1 : (prog?.segment ?? 0);
    final step = route.steps[stepIndex.clamp(0, route.steps.length - 1)];
    final next = stepIndex + 1 < route.steps.length ? route.steps[stepIndex + 1] : null;
    final p = _selected;

    return Card(
      elevation: 6,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(_arrived ? Icons.flag : Icons.navigation, color: Colors.indigo),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    step.text,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: 'Stop navigation',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() {
                    _clearRoute();
                    _queryController.clear();
                  }),
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (!_arrived && prog != null)
              Text('${prog.remaining.round()} m to go · ${prog.legRemaining.round()} m on this leg'),
            if (!_arrived && next != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('Then: ${next.text}', style: TextStyle(color: Colors.grey.shade700)),
              ),
            if (p != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '${p.name} · ${p.brand} · ${p.size} — ${p.locationLabel(_map)}',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
