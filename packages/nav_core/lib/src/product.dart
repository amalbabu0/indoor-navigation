import 'store_map.dart';

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.brand,
    required this.size,
    required this.quantity,
    required this.shelfId,
    required this.row,
    this.category = '',
    this.price,
    this.synonyms = const [],
  });

  final String id;
  final String name;
  final String brand;
  final String size;

  /// Units currently on the shelf. 0 means out of stock.
  final int quantity;
  final String shelfId;

  /// Shelf level, 1 = top row.
  final int row;
  final String category;
  final double? price;
  final List<String> synonyms;

  bool get inStock => quantity > 0;

  /// e.g. "Aisle A, left shelf · middle row"
  String locationLabel(StoreMap map) {
    final shelf = map.objectById(shelfId);
    if (shelf == null) return 'Location unknown';
    return '${shelf.name} · ${shelf.rowLabel(row)}';
  }

  factory Product.fromJson(Map<String, dynamic> j) => Product(
        id: j['id'] as String,
        name: j['name'] as String,
        brand: (j['brand'] as String?) ?? '',
        size: (j['size'] as String?) ?? '',
        quantity: (j['quantity'] as num?)?.toInt() ?? 0,
        shelfId: j['shelfId'] as String,
        row: (j['row'] as num?)?.toInt() ?? 1,
        category: (j['category'] as String?) ?? '',
        price: (j['price'] as num?)?.toDouble(),
        synonyms: ((j['synonyms'] as List?) ?? const [])
            .map((e) => e as String)
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'brand': brand,
        'size': size,
        'quantity': quantity,
        'shelfId': shelfId,
        'row': row,
        'category': category,
        'price': price,
        'synonyms': synonyms,
      };
}
