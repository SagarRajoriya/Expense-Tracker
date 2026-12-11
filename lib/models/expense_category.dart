import 'package:flutter/material.dart';

/// Expense categories with their display label, icon and accent colour.
enum ExpenseCategory {
  food('Food', Icons.restaurant_rounded, Color(0xFFFF8A65)),
  travel('Travel', Icons.flight_takeoff_rounded, Color(0xFF4FC3F7)),
  shopping('Shopping', Icons.shopping_bag_rounded, Color(0xFFBA68C8)),
  bills('Bills', Icons.receipt_long_rounded, Color(0xFFFFB74D)),
  entertainment('Entertainment', Icons.movie_rounded, Color(0xFFF06292)),
  health('Health', Icons.favorite_rounded, Color(0xFF81C784)),
  other('Other', Icons.category_rounded, Color(0xFF90A4AE));

  const ExpenseCategory(this.label, this.icon, this.color);

  final String label;
  final IconData icon;
  final Color color;

  /// Parses a stored name; falls back to [other] for unknown values.
  static ExpenseCategory fromName(String? name) {
    return ExpenseCategory.values.firstWhere(
      (c) => c.name == name,
      orElse: () => ExpenseCategory.other,
    );
  }
}
