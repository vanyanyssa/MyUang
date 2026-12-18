import '../entities/budget.dart';
import '../entities/transaction.dart';
import '../repositories/budget_repository.dart';

/// Mengambil daftar anggaran bulanan.
class GetBudgets {
  final BudgetRepository repository;

  GetBudgets(this.repository);

  Future<List<Budget>> call({int? month, int? year}) {
    return repository.getBudgets(month: month, year: year);
  }
}

/// Menyimpan atau memperbarui anggaran bulanan.
class SaveBudget {
  final BudgetRepository repository;

  SaveBudget(this.repository);

  Future<void> call(Budget budget) => repository.saveBudget(budget);
}

/// Menghapus anggaran bulanan.
class DeleteBudget {
  final BudgetRepository repository;

  DeleteBudget(this.repository);

  Future<void> call(String id) => repository.deleteBudget(id);
}

/// Menghitung realisasi pengeluaran, sisa anggaran, dan persentase penggunaan
/// hanya dari transaksi bertipe `'expense'` yang cocok kategori, bulan, dan tahun.
class CalculateBudgetUsage {
  const CalculateBudgetUsage();

  List<BudgetUsage> call({
    required List<Budget> budgets,
    required List<Transaction> transactions,
  }) {
    return budgets.map((budget) {
      final spent = transactions
          .where(
            (tx) =>
                tx.isExpense &&
                tx.category.toLowerCase() == budget.category.toLowerCase() &&
                tx.date.month == budget.month &&
                tx.date.year == budget.year,
          )
          .fold<double>(0.0, (sum, tx) => sum + tx.amount);

      final remaining = budget.amount - spent;
      final percentage =
          budget.amount > 0 ? (spent / budget.amount) * 100.0 : 0.0;

      final BudgetAlertStatus status;
      if (percentage > 100.0) {
        status = BudgetAlertStatus.exceeded;
      } else if (percentage >= 80.0) {
        status = BudgetAlertStatus.warning;
      } else {
        status = BudgetAlertStatus.safe;
      }

      return BudgetUsage(
        budget: budget,
        spentAmount: spent,
        remainingAmount: remaining,
        usagePercentage: percentage,
        status: status,
      );
    }).toList();
  }
}
