import '../../../domain/entities/budget.dart';

abstract class BudgetState {}

class BudgetInitial extends BudgetState {}

class BudgetLoading extends BudgetState {}

class BudgetLoaded extends BudgetState {
  final List<Budget> budgets;
  final int month;
  final int year;

  BudgetLoaded({
    required this.budgets,
    required this.month,
    required this.year,
  });
}

class BudgetError extends BudgetState {
  final String message;

  BudgetError(this.message);
}
