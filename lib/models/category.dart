import 'package:flutter/material.dart';

class Category {
  final String id;
  final String name;
  final IconData icon;
  final Color color;

  Category({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
  });

  static List<Category> getAllCategories() => [
    Category(id: 'all', name: 'Tümü', icon: Icons.dashboard_rounded, color: const Color(0xFF6C63FF)),
    Category(id: 'favorites', name: 'Favoriler', icon: Icons.star_rounded, color: const Color(0xFFFFD700)),
    Category(id: 'ders', name: 'Ders', icon: Icons.school_rounded, color: const Color(0xFF4ECDC4)),
    Category(id: 'alisveris', name: 'Alışveriş', icon: Icons.shopping_bag_rounded, color: const Color(0xFFFF6B9D)),
    Category(id: 'toplanti', name: 'Toplantı', icon: Icons.groups_rounded, color: const Color(0xFFFFA07A)),
    Category(id: 'kisisel', name: 'Kişisel', icon: Icons.person_rounded, color: const Color(0xFF9B59B6)),
    Category(id: 'diger', name: 'Diğer', icon: Icons.more_horiz_rounded, color: const Color(0xFF95A5A6)),
  ];

  static Category getCategoryById(String id) => getAllCategories().firstWhere((cat) => cat.id == id, orElse: () => getAllCategories().last);
}
