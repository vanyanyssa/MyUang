import '../../domain/entities/budget.dart';
import '../../domain/repositories/budget_repository.dart';
import '../datasources/budget_local_data_source.dart';
import '../models/budget_model.dart';

/// Implementasi repository anggaran berbasis SQLite lokal dengan sinkronisasi cloud.
class BudgetRepositoryImpl implements BudgetRepository {
  final BudgetLocalDataSource localDataSource;
  final Future<void> Function()? onLocalMutation;

  BudgetRepositoryImpl({
    required this.localDataSource,
    this.onLocalMutation,
  });

  @override
  Future<List<Budget>> getBudgets({int? month, int? year}) async {
    return await localDataSource.getBudgets(month: month, year: year);
  }

  @override
  Future<void> saveBudget(Budget budget) async {
    await localDataSource.saveBudget(BudgetModel.fromEntity(budget));
    if (onLocalMutation != null) {
      await onLocalMutation!();
    }
  }

  @override
  Future<void> deleteBudget(String id) async {
    await localDataSource.deleteBudget(id);
    if (onLocalMutation != null) {
      await onLocalMutation!();
    }
  }
}
