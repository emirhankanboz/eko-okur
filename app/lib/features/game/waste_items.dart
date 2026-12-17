import 'package:flutter/material.dart';

/// Atık türleri. SIRA, sunucudaki `WASTE_ITEMS` dizisiyle (functions/src/config.ts) AYNI olmalıdır;
/// sunucu atık dizisini bu indekslerle gönderir.
class WasteItem {
  final String id;
  final String name;
  final String emoji;
  final String bin;
  const WasteItem(this.id, this.name, this.emoji, this.bin);
}

const wasteItems = [
  WasteItem('pet_bottle', 'Pet şişe', '🧴', 'plastic'),
  WasteItem('can', 'Metal kutu', '🥫', 'plastic'),
  WasteItem('yogurt_cup', 'Yoğurt kabı', '🥛', 'plastic'),
  WasteItem('detergent', 'Deterjan şişesi', '🧼', 'plastic'),
  WasteItem('newspaper', 'Gazete', '📰', 'paper'),
  WasteItem('cardboard', 'Karton kutu', '📦', 'paper'),
  WasteItem('notebook', 'Defter', '📒', 'paper'),
  WasteItem('paper_bag', 'Kâğıt torba', '🛍️', 'paper'),
  WasteItem('glass_bottle', 'Cam şişe', '🍾', 'glass'),
  WasteItem('jar', 'Kavanoz', '🫙', 'glass'),
  WasteItem('perfume', 'Parfüm şişesi', '🧪', 'glass'),
  WasteItem('apple', 'Elma kabuğu', '🍎', 'organic'),
  WasteItem('banana', 'Muz kabuğu', '🍌', 'organic'),
  WasteItem('leaf', 'Kuru yaprak', '🍂', 'organic'),
  WasteItem('egg_shell', 'Yumurta kabuğu', '🥚', 'organic'),
  WasteItem('bread', 'Bayat ekmek', '🍞', 'organic'),
];

class BinDef {
  final String id;
  final String label;
  final Color color;
  final IconData icon;
  const BinDef(this.id, this.label, this.color, this.icon);
}

/// Sıfır Atık renkleri: sarı plastik/metal, mavi kâğıt, yeşil cam, kahverengi organik.
const bins = [
  BinDef('plastic', 'Plastik\nMetal', Color(0xFFF9A825), Icons.local_drink),
  BinDef('paper', 'Kâğıt', Color(0xFF1E88E5), Icons.description),
  BinDef('glass', 'Cam', Color(0xFF43A047), Icons.wine_bar),
  BinDef('organic', 'Organik', Color(0xFF8D6E63), Icons.compost),
];
