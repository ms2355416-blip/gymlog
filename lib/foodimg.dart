import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

// FNV-1a 32-bit — must stay identical to food_id() in tools/food_images/foodlib.py
String foodId(String name, String cat) {
  var h = 0x811c9dc5;
  for (final b in utf8.encode('$name|$cat')) {
    h ^= b;
    h = (h * 0x01000193) & 0xFFFFFFFF;
  }
  return 'f${h.toRadixString(16).padLeft(8, '0')}';
}

/// Index of verified images ({food_id: file}); only this small JSON is read at startup.
/// The images themselves are bundled assets (offline) and decoded lazily by Image.asset
/// only when their row scrolls into view.
class FoodImages {
  static Map<String, dynamic> _idx = {};
  static final Future<void> ready = _load();
  static Future<void> _load() async {
    try {
      _idx = jsonDecode(await rootBundle.loadString('assets/foods/index.json')) as Map<String, dynamic>;
    } catch (_) {
      _idx = {};
    }
  }

  static String? pathFor(String? id) => id != null && _idx.containsKey(id) ? 'assets/foods/img/${_idx[id]}' : null;
}

const Map<String, IconData> _catIcon = {
  'فواكه': Icons.apple,
  'خضار': Icons.eco,
  'لحوم وفراخ': Icons.kebab_dining,
  'أسماك': Icons.set_meal,
  'ألبان وبيض': Icons.egg,
  'نشويات': Icons.bakery_dining,
  'مكسرات ودهون': Icons.grain,
  'مشروبات': Icons.local_drink,
  'وجبات سريعة': Icons.fastfood,
  'صلصات وتوابل': Icons.soup_kitchen,
  'مكملات': Icons.medication,
  'منتجات': Icons.inventory_2,
  'مصري': Icons.restaurant,
};

/// Thumbnail with category-icon fallback (used when no verified image exists).
class FoodThumb extends StatelessWidget {
  final Map f;
  final double size;
  final Color bg, fg;
  const FoodThumb(this.f, {super.key, this.size = 44, required this.bg, required this.fg});

  @override
  Widget build(BuildContext c) {
    final cat = '${f['cat'] ?? ''}';
    final id = (f['id'] as String?) ?? (cat.isEmpty ? null : foodId('${f['n']}', cat));
    final fallback = Icon(_catIcon[cat] ?? Icons.restaurant, color: fg, size: size * .5);
    return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(size * .27)),
        clipBehavior: Clip.antiAlias,
        child: FutureBuilder<void>(
            future: FoodImages.ready,
            builder: (_, __) {
              final p = FoodImages.pathFor(id);
              if (p == null) return Center(child: fallback);
              return Image.asset(p,
                  width: size, height: size, fit: BoxFit.cover, cacheWidth: (size * 3).round(), gaplessPlayback: true,
                  errorBuilder: (_, __, ___) => Center(child: fallback));
            }));
  }
}
