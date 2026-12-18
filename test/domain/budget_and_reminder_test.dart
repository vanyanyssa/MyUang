import 'package:flutter_test/flutter_test.dart';
import 'package:myuang/domain/entities/budget.dart';
import 'package:myuang/domain/entities/reminder_setting.dart';
import 'package:myuang/domain/entities/transaction.dart';
import 'package:myuang/domain/repositories/budget_repository.dart';
import 'package:myuang/domain/repositories/reminder_repository.dart';
import 'package:myuang/domain/usecases/budget_usecases.dart';
import 'package:myuang/presentation/bloc/budget/budget_bloc.dart';
import 'package:myuang/presentation/bloc/budget/budget_event.dart';
import 'package:myuang/presentation/bloc/budget/budget_state.dart';
import 'package:myuang/presentation/bloc/reminder/reminder_cubit.dart';
import 'package:myuang/presentation/services/notification_service.dart';

class FakeBudgetRepository implements BudgetRepository {
  final List<Budget> items = [];

  @override
  Future<List<Budget>> getBudgets({int? month, int? year}) async {
    return items
        .where((b) =>
            b.deletedAt == null &&
            (month == null || b.month == month) &&
            (year == null || b.year == year))
        .toList();
  }

  @override
  Future<void> saveBudget(Budget budget) async {
    final dup = items.any((b) =>
        b.id != budget.id &&
        b.category.toLowerCase() == budget.category.toLowerCase() &&
        b.month == budget.month &&
        b.year == budget.year);
    if (dup) {
      throw Exception('Anggaran kategori duplikat');
    }
    items.removeWhere((b) => b.id == budget.id);
    items.add(budget);
  }

  @override
  Future<void> deleteBudget(String id) async {
    items.removeWhere((b) => b.id == id);
  }
}

class FakeReminderRepository implements ReminderRepository {
  ReminderSetting setting = const ReminderSetting();

  @override
  Future<ReminderSetting> getReminderSetting() async => setting;

  @override
  Future<void> saveReminderSetting(ReminderSetting newSetting) async {
    setting = newSetting;
  }
}

class SpyNotificationService extends NotificationService {
  bool permissionGranted = true;
  int scheduleCalls = 0;
  int cancelCalls = 0;
  int? lastHour;
  int? lastMinute;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermission() async => permissionGranted;

  @override
  Future<void> scheduleDailyReminder({
    required int hour,
    required int minute,
  }) async {
    scheduleCalls++;
    lastHour = hour;
    lastMinute = minute;
  }

  @override
  Future<void> cancelDailyReminder() async {
    cancelCalls++;
  }
}

void main() {
  group('Budget UseCases & BudgetBloc Tests', () {
    const calculator = CalculateBudgetUsage();

    test('CalculateBudgetUsage ignores income & other months/categories', () {
      final now = DateTime(2026, 10, 1);
      final budgets = [
        Budget(
          id: 'b-1',
          category: 'Makanan',
          amount: 500000,
          month: 10,
          year: 2026,
          createdAt: now,
          updatedAt: now,
        ),
        Budget(
          id: 'b-2',
          category: 'Transportasi',
          amount: 200000,
          month: 10,
          year: 2026,
          createdAt: now,
          updatedAt: now,
        ),
        Budget(
          id: 'b-3',
          category: 'Hiburan',
          amount: 100000,
          month: 10,
          year: 2026,
          createdAt: now,
          updatedAt: now,
        ),
      ];

      final txs = [
        Transaction(
          id: '1',
          type: 'expense',
          amount: 350000,
          category: 'Makanan',
          note: '',
          date: DateTime(2026, 10, 12),
        ),
        // Pemasukan dengan kategori sama tidak boleh dihitung
        Transaction(
          id: '2',
          type: 'income',
          amount: 999000,
          category: 'Makanan',
          note: '',
          date: DateTime(2026, 10, 12),
        ),
        // Bulan berbeda tidak boleh dihitung
        Transaction(
          id: '3',
          type: 'expense',
          amount: 100000,
          category: 'Makanan',
          note: '',
          date: DateTime(2026, 9, 12),
        ),
        // Warning 85%
        Transaction(
          id: '4',
          type: 'expense',
          amount: 170000,
          category: 'Transportasi',
          note: '',
          date: DateTime(2026, 10, 5),
        ),
        // Exceeded 120%
        Transaction(
          id: '5',
          type: 'expense',
          amount: 120000,
          category: 'Hiburan',
          note: '',
          date: DateTime(2026, 10, 6),
        ),
      ];

      final usages = calculator(budgets: budgets, transactions: txs);

      expect(usages[0].spentAmount, 350000);
      expect(usages[0].remainingAmount, 150000);
      expect(usages[0].usagePercentage, 70.0);
      expect(usages[0].status, BudgetAlertStatus.safe);

      expect(usages[1].usagePercentage, 85.0);
      expect(usages[1].status, BudgetAlertStatus.warning);

      expect(usages[2].remainingAmount, -20000);
      expect(usages[2].status, BudgetAlertStatus.exceeded);
    });

    test('BudgetBloc saves, prevents duplicates, and deletes budgets', () async {
      final repo = FakeBudgetRepository();
      final bloc = BudgetBloc(
        getBudgets: GetBudgets(repo),
        saveBudget: SaveBudget(repo),
        deleteBudget: DeleteBudget(repo),
      );

      final now = DateTime(2026, 10, 1);
      final budget = Budget(
        id: 'b-10',
        category: 'Makanan',
        amount: 500000,
        month: 10,
        year: 2026,
        createdAt: now,
        updatedAt: now,
      );

      bloc.add(SaveBudgetEvent(budget));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(bloc.state, isA<BudgetLoaded>());
      expect((bloc.state as BudgetLoaded).budgets.length, 1);

      // Duplikat kategori pada bulan/tahun sama harus emit BudgetError
      bloc.add(SaveBudgetEvent(budget.copyWith(id: 'b-11')));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(bloc.state, isA<BudgetError>());

      bloc.add(DeleteBudgetEvent(id: 'b-10', month: 10, year: 2026));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(bloc.state, isA<BudgetLoaded>());
      expect((bloc.state as BudgetLoaded).budgets, isEmpty);

      await bloc.close();
    });
  });

  group('ReminderCubit Tests', () {
    test('toggles reminder, updates time, and cancels when disabled', () async {
      final repo = FakeReminderRepository();
      final notif = SpyNotificationService();
      final cubit = ReminderCubit(
        reminderRepository: repo,
        notificationService: notif,
      );

      final granted = await cubit.toggleReminder(true);
      expect(granted, isTrue);
      expect(cubit.state.enabled, isTrue);
      expect(notif.scheduleCalls, 1);

      await cubit.updateTime(hour: 21, minute: 30);
      expect(cubit.state.formattedTime, '21:30');
      expect(notif.scheduleCalls, 2);
      expect(notif.lastHour, 21);
      expect(notif.lastMinute, 30);

      await cubit.toggleReminder(false);
      expect(cubit.state.enabled, isFalse);
      expect(notif.cancelCalls, 1);

      await cubit.close();
    });
  });
}
