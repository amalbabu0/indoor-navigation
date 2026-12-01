import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:nav_core/nav_core.dart';

/// A downloaded store: its map plus its product list.
class StoreData {
  const StoreData({required this.map, required this.products});

  final StoreMap map;
  final List<Product> products;

  factory StoreData.fromJson(Map<String, dynamic> json) => StoreData(
        map: StoreMap.fromJson(json['map'] as Map<String, dynamic>),
        products: (json['products'] as List)
            .map((e) => Product.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

/// Where store data comes from. For now it reads the bundled demo store.
/// Later: download the store package after scanning the QR, cache it on the
/// phone for offline use, and sync stock counts when online.
class StoreRepository {
  Future<StoreData> loadDemo() async {
    final raw = await rootBundle.loadString('assets/stores/demo_store.json');
    return StoreData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }
}
