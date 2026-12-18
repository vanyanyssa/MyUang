import '../entities/budget.dart';

/// Kontrak repository untuk manajemen anggaran bulanan.
abstract class BudgetRepository {
  Future<List<Budget>> getBudgets({int? month, int? year});

  Future<void> saveBudget(Budget budget);

  Future<void> deleteBudget(String id);
}
