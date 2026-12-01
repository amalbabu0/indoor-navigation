import 'product.dart';

class ProductMatch {
  const ProductMatch(this.product, this.score);

  final Product product;

  /// 0..1, higher is a better match.
  final double score;
}

/// Typo-tolerant product search with synonyms ("chini" finds sugar).
class ProductSearch {
  ProductSearch(this.products, {Map<String, String>? synonyms})
      : _synonyms = {...defaultSynonyms, ...?synonyms},
        _index = [for (final p in products) _tokensFor(p)];

  final List<Product> products;
  final Map<String, String> _synonyms;
  final List<Set<String>> _index;

  /// Local words customers may type -> the word used in product names.
  static const Map<String, String> defaultSynonyms = {
    'chini': 'sugar',
    'sakkarai': 'sugar',
    'cheeni': 'sugar',
    'arisi': 'rice',
    'chawal': 'rice',
    'paal': 'milk',
    'doodh': 'milk',
    'uppu': 'salt',
    'namak': 'salt',
    'ennai': 'oil',
    'tel': 'oil',
    'chai': 'tea',
    'maavu': 'flour',
    'atta': 'flour',
    'dal': 'lentils',
    'paruppu': 'lentils',
  };

  static List<String> _tokenize(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim()
      .split(' ')
      .where((t) => t.isNotEmpty)
      .toList();

  static Set<String> _tokensFor(Product p) {
    final out = <String>{};
    for (final field in [p.name, p.brand, p.size, p.category, ...p.synonyms]) {
      out.addAll(_tokenize(field));
    }
    // "1 kg" is also searchable as "1kg".
    out.addAll(_tokenize(p.size.replaceAll(' ', '')));
    return out;
  }

  List<ProductMatch> search(String query, {int limit = 20}) {
    final qTokens = _tokenize(query);
    if (qTokens.isEmpty) return const [];

    final results = <ProductMatch>[];
    for (var i = 0; i < products.length; i++) {
      var total = 0.0;
      var ok = true;
      for (final q in qTokens) {
        final best = _bestTokenScore(q, _index[i]);
        if (best <= 0) {
          ok = false;
          break;
        }
        total += best;
      }
      if (ok) results.add(ProductMatch(products[i], total / qTokens.length));
    }

    results.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      if (a.product.inStock != b.product.inStock) {
        return a.product.inStock ? -1 : 1;
      }
      return a.product.name.compareTo(b.product.name);
    });
    return results.length > limit ? results.sublist(0, limit) : results;
  }

  double _bestTokenScore(String q, Set<String> tokens) {
    var best = 0.0;
    final alt = _synonyms[q];
    for (final t in tokens) {
      var s = _score(q, t);
      if (alt != null) s = s > _score(alt, t) * 0.95 ? s : _score(alt, t) * 0.95;
      if (s > best) best = s;
    }
    return best;
  }

  double _score(String q, String t) {
    if (q == t) return 1.0;
    if (q.length >= 2 && t.startsWith(q)) return 0.9;
    if (q.length >= 3 && t.contains(q)) return 0.6;
    final maxEdits = q.length >= 7 ? 2 : (q.length >= 4 ? 1 : 0);
    if (maxEdits > 0) {
      final d = _levenshtein(q, t);
      if (d <= maxEdits) return 0.8 - 0.15 * d;
    }
    return 0;
  }

  static int _levenshtein(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    var prev = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final cur = List<int>.filled(b.length + 1, 0);
      cur[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        var v = prev[j] + 1;
        if (cur[j - 1] + 1 < v) v = cur[j - 1] + 1;
        if (prev[j - 1] + cost < v) v = prev[j - 1] + cost;
        cur[j] = v;
      }
      prev = cur;
    }
    return prev[b.length];
  }
}
