import '../../../domain/entities/budget.dart';

abstract class BudgetEvent {}

class LoadBudgets extends BudgetEvent {
  final int month;
  final int year;

  LoadBudgets({required this.month, required this.year});
}

class SaveBudgetEvent extends BudgetEvent {
  final Budget budget;

  SaveBudgetEvent(this.budget);
}

class DeleteBudgetEvent extends BudgetEvent {
  final String id;
  final int month;
  final int year;

  DeleteBudgetEvent({
    required this.id,
    required this.month,
    required this.year,
  });
}
