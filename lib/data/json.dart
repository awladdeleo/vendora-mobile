import 'package:flutter/material.dart';

// Small, forgiving readers for API JSON (numbers may arrive as strings, keys
// may be missing). Used by the fromJson factories in models.dart.

int asInt(Object? v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? double.tryParse(v)?.toInt() ?? fallback;
  return fallback;
}

double asDouble(Object? v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? fallback;
  return fallback;
}

String asString(Object? v, [String fallback = '']) {
  if (v == null) return fallback;
  final s = v.toString();
  return s.isEmpty ? fallback : s;
}

Map<String, dynamic> asMap(Object? v) {
  if (v is Map<String, dynamic>) return v;
  if (v is Map) return v.map((k, val) => MapEntry(k.toString(), val));
  return const {};
}

List<dynamic> asList(Object? v) {
  if (v is List) return v;
  if (v is Map) return v.values.toList();
  return const [];
}

DateTime? asDate(Object? v) {
  if (v is! String || v.isEmpty) return null;
  return DateTime.tryParse(v)?.toLocal();
}

/// Stock count of a product or variation. `quantity: null` with
/// `in_stock: true` means the store does not track stock.
int stockOf(Map<String, dynamic> j) {
  if (j['in_stock'] == false) return 0;
  if (j['quantity'] == null) return 9999;
  final q = asInt(j['quantity']);
  return q <= 0 && j['in_stock'] == true ? 9999 : q;
}

/// &amp; → &, &#8217; → ’ and so on.
String decodeEntities(String s) {
  const entities = {'&nbsp;': ' ', '&amp;': '&', '&lt;': '<', '&gt;': '>', '&quot;': '"', '&#39;': "'", '&rsquo;': "'", '&lsquo;': "'", '&ldquo;': '"', '&rdquo;': '"', '&ndash;': '–', '&mdash;': '—'};
  entities.forEach((k, v) {
    if (k != '&amp;') s = s.replaceAll(k, v);
  });
  s = s.replaceAllMapped(RegExp(r'&#(x?)([0-9a-fA-F]{1,6});'), (m) {
    final code = int.tryParse(m[2]!, radix: m[1]!.isEmpty ? 10 : 16);
    return code == null || code > 0x10FFFF ? m[0]! : String.fromCharCode(code);
  });
  // last, so that an escaped entity is not decoded twice
  return s.replaceAll('&amp;', '&');
}

/// HTML from the admin editor as plain text.
String plainText(String html) {
  if (html.isEmpty) return html;
  var s = html
      .replaceAll(RegExp(r'<\s*br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</\s*(p|div|li|h[1-6])\s*>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<li[^>]*>', caseSensitive: false), '• ')
      .replaceAll(RegExp(r'<[^>]+>'), '');
  s = decodeEntities(s);
  return s.replaceAll(RegExp(r'[ \t]+'), ' ').replaceAll(RegExp(r'\n\s*\n+'), '\n\n').trim();
}

/// "Brand: X | Model: Y" (or one pair per line) → {Brand: X, Model: Y}.
Map<String, String> parseSpecs(String text) {
  final out = <String, String>{};
  for (final part in plainText(text).split(RegExp(r'\||\n'))) {
    final i = part.indexOf(':');
    if (i <= 0) continue;
    final k = part.substring(0, i).trim();
    final v = part.substring(i + 1).trim();
    if (k.isNotEmpty && v.isNotEmpty) out[k] = v;
  }
  return out;
}

Color? hexColor(String hex) {
  final h = hex.replaceAll('#', '').trim();
  if (h.length != 6 && h.length != 8) return null;
  final v = int.tryParse(h.length == 6 ? 'FF$h' : h, radix: 16);
  return v == null ? null : Color(v);
}

const _palette = [
  Color(0xFF5B3DF5), Color(0xFF12B76A), Color(0xFFF79009), Color(0xFFEE46BC), Color(0xFF2E90FA),
  Color(0xFFF04438), Color(0xFF0BA5EC), Color(0xFF7A5AF8), Color(0xFF344054), Color(0xFFB54708),
];

/// A stable accent colour for an id (category chips, brand initials…).
Color paletteColor(int seed) => _palette[seed.abs() % _palette.length];

/// A Material icon that suits a category name.
IconData iconForName(String name) {
  final n = name.toLowerCase();
  const map = <String, IconData>{
    'phone': Icons.smartphone_outlined,
    'mobile': Icons.smartphone_outlined,
    'electronic': Icons.devices_other_outlined,
    'computer': Icons.computer_outlined,
    'laptop': Icons.laptop_outlined,
    'gaming': Icons.sports_esports_outlined,
    'watch': Icons.watch_outlined,
    'headphone': Icons.headphones_outlined,
    'earbud': Icons.earbuds_outlined,
    'camera': Icons.photo_camera_outlined,
    'tv': Icons.tv_outlined,
    'fashion': Icons.checkroom_outlined,
    'cloth': Icons.checkroom_outlined,
    'shirt': Icons.checkroom_outlined,
    'shoe': Icons.directions_walk_outlined,
    'bag': Icons.shopping_bag_outlined,
    'jewel': Icons.diamond_outlined,
    'beauty': Icons.spa_outlined,
    'care': Icons.spa_outlined,
    'skin': Icons.face_retouching_natural_outlined,
    'fragrance': Icons.local_florist_outlined,
    'home': Icons.chair_outlined,
    'furniture': Icons.chair_outlined,
    'kitchen': Icons.soup_kitchen_outlined,
    'grocer': Icons.local_grocery_store_outlined,
    'food': Icons.restaurant_outlined,
    'sport': Icons.sports_basketball_outlined,
    'fitness': Icons.fitness_center_outlined,
    'tool': Icons.handyman_outlined,
    'hardware': Icons.handyman_outlined,
    'toy': Icons.toys_outlined,
    'baby': Icons.child_friendly_outlined,
    'book': Icons.menu_book_outlined,
    'car': Icons.directions_car_outlined,
    'pet': Icons.pets_outlined,
    'health': Icons.health_and_safety_outlined,
    'accessor': Icons.watch_outlined,
    'gadget': Icons.devices_other_outlined,
  };
  for (final e in map.entries) {
    if (n.contains(e.key)) return e.value;
  }
  return Icons.category_outlined;
}
