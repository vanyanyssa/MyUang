import 'package:flutter/material.dart';

/// Metadata kategori transaksi beserta ikon, warna, dan emoji santai.
class TransactionCategory {
  final String name;
  final IconData icon;
  final Color color;
  final String type; // 'income' or 'expense'
  final String emoji;

  const TransactionCategory({
    required this.name,
    required this.icon,
    required this.color,
    required this.type,
    this.emoji = '✨',
  });
}

/// Daftar kategori pemasukan & pengeluaran default untuk aplikasi MyUang.
class AppCategories {
  static const List<TransactionCategory> incomeCategories = [
    TransactionCategory(
      name: 'Gaji',
      icon: Icons.payments_rounded,
      color: Color(0xFF10B981),
      type: 'income',
      emoji: '💸',
    ),
    TransactionCategory(
      name: 'Uang Saku',
      icon: Icons.account_balance_wallet_rounded,
      color: Color(0xFF3B82F6),
      type: 'income',
      emoji: '👛',
    ),
    TransactionCategory(
      name: 'Bisnis',
      icon: Icons.storefront_rounded,
      color: Color(0xFF06B6D4),
      type: 'income',
      emoji: '🛍️',
    ),
    TransactionCategory(
      name: 'Hadiah',
      icon: Icons.card_giftcard_rounded,
      color: Color(0xFFA855F7),
      type: 'income',
      emoji: '🎁',
    ),
    TransactionCategory(
      name: 'Lainnya',
      icon: Icons.auto_awesome_rounded,
      color: Color(0xFF64748B),
      type: 'income',
      emoji: '✨',
    ),
  ];

  static const List<TransactionCategory> expenseCategories = [
    TransactionCategory(
      name: 'Makanan',
      icon: Icons.fastfood_rounded,
      color: Color(0xFFF97316),
      type: 'expense',
      emoji: '🍔',
    ),
    TransactionCategory(
      name: 'Transportasi',
      icon: Icons.directions_car_rounded,
      color: Color(0xFF0EA5E9),
      type: 'expense',
      emoji: '🛵',
    ),
    TransactionCategory(
      name: 'Pendidikan',
      icon: Icons.school_rounded,
      color: Color(0xFF6366F1),
      type: 'expense',
      emoji: '📚',
    ),
    TransactionCategory(
      name: 'Belanja',
      icon: Icons.shopping_bag_rounded,
      color: Color(0xFFEC4899),
      type: 'expense',
      emoji: '🛒',
    ),
    TransactionCategory(
      name: 'Hiburan',
      icon: Icons.movie_rounded,
      color: Color(0xFF8B5CF6),
      type: 'expense',
      emoji: '🎮',
    ),
    TransactionCategory(
      name: 'Tagihan',
      icon: Icons.receipt_long_rounded,
      color: Color(0xFFEF4444),
      type: 'expense',
      emoji: '🧾',
    ),
    TransactionCategory(
      name: 'Kesehatan',
      icon: Icons.favorite_rounded,
      color: Color(0xFF14B8A6),
      type: 'expense',
      emoji: '🩺',
    ),
    TransactionCategory(
      name: 'Lainnya',
      icon: Icons.more_horiz_rounded,
      color: Color(0xFF64748B),
      type: 'expense',
      emoji: '📦',
    ),
  ];

  static List<String> getIncomeCategoryNames() {
    return incomeCategories.map((c) => c.name).toList();
  }

  static List<String> getExpenseCategoryNames() {
    return expenseCategories.map((c) => c.name).toList();
  }

  static TransactionCategory getCategoryInfo(String name, String type) {
    final list = type == 'income' ? incomeCategories : expenseCategories;
    return list.firstWhere(
      (c) => c.name.toLowerCase() == name.toLowerCase(),
      orElse: () => TransactionCategory(
        name: name,
        icon: Icons.category_rounded,
        color: const Color(0xFF64748B),
        type: type,
      ),
    );
  }

  static Color getCategoryColor(String name) {
    for (final c in [...expenseCategories, ...incomeCategories]) {
      if (c.name.toLowerCase() == name.toLowerCase()) {
        return c.color;
      }
    }
    return const Color(0xFF64748B);
  }
}
