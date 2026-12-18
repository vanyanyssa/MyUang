import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/usecases/budget_usecases.dart';
import 'budget_event.dart';
import 'budget_state.dart';

/// BLoC untuk mengelola daftar anggaran bulanan per kategori.
class BudgetBloc extends Bloc<BudgetEvent, BudgetState> {
  final GetBudgets getBudgets;
  final SaveBudget saveBudget;
  final DeleteBudget deleteBudget;

  int _activeMonth = DateTime.now().month;
  int _activeYear = DateTime.now().year;

  BudgetBloc({
    required this.getBudgets,
    required this.saveBudget,
    required this.deleteBudget,
  }) : super(BudgetInitial()) {
    on<LoadBudgets>(_onLoadBudgets);
    on<SaveBudgetEvent>(_onSaveBudget);
    on<DeleteBudgetEvent>(_onDeleteBudget);
  }

  Future<void> _onLoadBudgets(
    LoadBudgets event,
    Emitter<BudgetState> emit,
  ) async {
    _activeMonth = event.month;
    _activeYear = event.year;
    emit(BudgetLoading());
    try {
      final list = await getBudgets(month: event.month, year: event.year);
      emit(BudgetLoaded(budgets: list, month: event.month, year: event.year));
    } catch (e) {
      emit(BudgetError('Gagal memuat anggaran: $e'));
    }
  }

  Future<void> _onSaveBudget(
    SaveBudgetEvent event,
    Emitter<BudgetState> emit,
  ) async {
    try {
      await saveBudget(event.budget);
      _activeMonth = event.budget.month;
      _activeYear = event.budget.year;
      final list = await getBudgets(month: _activeMonth, year: _activeYear);
      emit(BudgetLoaded(budgets: list, month: _activeMonth, year: _activeYear));
    } catch (e) {
      emit(BudgetError(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  Future<void> _onDeleteBudget(
    DeleteBudgetEvent event,
    Emitter<BudgetState> emit,
  ) async {
    try {
      await deleteBudget(event.id);
      final list = await getBudgets(month: event.month, year: event.year);
      emit(BudgetLoaded(budgets: list, month: event.month, year: event.year));
    } catch (e) {
      emit(BudgetError('Gagal menghapus anggaran: $e'));
    }
  }
}
