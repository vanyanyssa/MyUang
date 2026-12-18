import '../../domain/entities/transaction.dart';
import '../../domain/repositories/transaction_repository.dart';
import '../datasources/transaction_local_data_source.dart';
import '../models/transaction_model.dart';

/// Implementasi repository transaksi dengan strategi offline-first (SQLite utama).
class TransactionRepositoryImpl implements TransactionRepository {
  final TransactionLocalDataSource localDataSource;
  final Future<void> Function()? onLocalMutation;

  TransactionRepositoryImpl({
    required this.localDataSource,
    this.onLocalMutation,
  });

  @override
  Future<List<Transaction>> getTransactions() async {
    return await localDataSource.getTransactions();
  }

  @override
  Future<void> addTransaction(Transaction transaction) async {
    final model = TransactionModel.fromEntity(transaction);
    await localDataSource.addTransaction(model);
    if (onLocalMutation != null) {
      await onLocalMutation!();
    }
  }

  @override
  Future<void> updateTransaction(Transaction transaction) async {
    final model = TransactionModel.fromEntity(transaction);
    await localDataSource.updateTransaction(model);
    if (onLocalMutation != null) {
      await onLocalMutation!();
    }
  }

  @override
  Future<void> deleteTransaction(String id) async {
    await localDataSource.deleteTransaction(id);
    if (onLocalMutation != null) {
      await onLocalMutation!();
    }
  }
}
