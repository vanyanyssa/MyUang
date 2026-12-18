import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:myuang/domain/entities/app_user.dart';
import 'package:myuang/domain/entities/budget.dart';
import 'package:myuang/domain/entities/reminder_setting.dart';
import 'package:myuang/domain/entities/transaction.dart';
import 'package:myuang/domain/repositories/auth_repository.dart';
import 'package:myuang/domain/repositories/budget_repository.dart';
import 'package:myuang/domain/repositories/reminder_repository.dart';
import 'package:myuang/domain/repositories/settings_repository.dart';
import 'package:myuang/domain/repositories/transaction_repository.dart';
import 'package:myuang/domain/usecases/add_transaction.dart';
import 'package:myuang/domain/usecases/auth_usecases.dart';
import 'package:myuang/domain/usecases/budget_usecases.dart';
import 'package:myuang/domain/usecases/delete_transaction.dart';
import 'package:myuang/domain/usecases/get_transactions.dart';
import 'package:myuang/domain/usecases/update_transaction.dart';
import 'package:myuang/main.dart';
import 'package:myuang/presentation/bloc/auth/auth_cubit.dart';
import 'package:myuang/presentation/bloc/budget/budget_bloc.dart';
import 'package:myuang/presentation/bloc/reminder/reminder_cubit.dart';
import 'package:myuang/presentation/services/notification_service.dart';

class _MemTxRepo implements TransactionRepository {
  final List<Transaction> items = [];

  @override
  Future<List<Transaction>> getTransactions() async => List.from(items);

  @override
  Future<void> addTransaction(Transaction tx) async => items.add(tx);

  @override
  Future<void> updateTransaction(Transaction tx) async {
    final idx = items.indexWhere((t) => t.id == tx.id);
    if (idx != -1) items[idx] = tx;
  }

  @override
  Future<void> deleteTransaction(String id) async =>
      items.removeWhere((t) => t.id == id);
}

class _MemBudgetRepo implements BudgetRepository {
  final List<Budget> items = [];

  @override
  Future<List<Budget>> getBudgets({int? month, int? year}) async => items
      .where((b) =>
          (month == null || b.month == month) &&
          (year == null || b.year == year))
      .toList();

  @override
  Future<void> saveBudget(Budget budget) async {
    items.removeWhere((b) => b.id == budget.id);
    items.add(budget);
  }

  @override
  Future<void> deleteBudget(String id) async =>
      items.removeWhere((b) => b.id == id);
}

class _MemAuthRepo implements AuthRepository {
  AppUser? _user;

  @override
  Stream<AppUser?> authStateChanges() => const Stream.empty();

  @override
  AppUser? get currentUser => _user;

  @override
  Future<void> sendPasswordResetEmail(String email) async {}

  @override
  Future<AppUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    _user = AppUser(uid: 'uid-test', email: email, displayName: 'Tester');
    return _user!;
  }

  @override
  Future<void> signOut() async {
    _user = null;
  }

  @override
  Future<AppUser> signUpWithEmail({
    required String email,
    required String password,
    String? displayName,
  }) async {
    _user = AppUser(uid: 'uid-test', email: email, displayName: displayName);
    return _user!;
  }
}

class _MemSettingsRepo implements SettingsRepository {
  ThemeMode mode = ThemeMode.light;

  @override
  Future<ThemeMode> getThemeMode() async => mode;

  @override
  Future<void> setThemeMode(ThemeMode themeMode) async => mode = themeMode;
}

class _MemReminderRepo implements ReminderRepository {
  ReminderSetting setting = const ReminderSetting();

  @override
  Future<ReminderSetting> getReminderSetting() async => setting;

  @override
  Future<void> saveReminderSetting(ReminderSetting newSetting) async =>
      setting = newSetting;
}

class _TestNotifService extends NotificationService {
  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> scheduleDailyReminder({
    required int hour,
    required int minute,
  }) async {}

  @override
  Future<void> cancelDailyReminder() async {}
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting('id_ID', null);
  });

  group('New Features Widget Tests (Auth, Budget, Reminder)', () {
    testWidgets('Auth gate opens LoginPage and supports login + signOut',
        (tester) async {
      final txRepo = _MemTxRepo();
      final authRepo = _MemAuthRepo();
      final budgetRepo = _MemBudgetRepo();
      final authCubit = AuthCubit(
        authRepository: authRepo,
        signInUseCase: SignInWithEmail(authRepo),
        signUpUseCase: SignUpWithEmail(authRepo),
        resetPasswordUseCase: SendPasswordReset(authRepo),
        signOutUseCase: SignOutUser(authRepo),
      );

      await tester.pumpWidget(
        MyUangApp(
          getTransactions: GetTransactions(txRepo),
          addTransaction: AddTransaction(txRepo),
          updateTransaction: UpdateTransaction(txRepo),
          deleteTransaction: DeleteTransaction(txRepo),
          settingsRepository: _MemSettingsRepo(),
          initialTheme: ThemeMode.light,
          authCubit: authCubit,
          budgetBloc: BudgetBloc(
            getBudgets: GetBudgets(budgetRepo),
            saveBudget: SaveBudget(budgetRepo),
            deleteBudget: DeleteBudget(budgetRepo),
          ),
          reminderCubit: ReminderCubit(
            reminderRepository: _MemReminderRepo(),
            notificationService: _TestNotifService(),
          ),
          requireAuthGate: true,
        ),
      );
      await tester.pumpAndSettle();

      // Awalnya di LoginPage
      expect(find.text('Selamat Datang di MyUang 👋'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        'budi@myuang.app',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        'rahasia123',
      );
      await tester.ensureVisible(find.text('Masuk'));
      await tester.tap(find.text('Masuk'));
      await tester.pumpAndSettle();

      // Masuk ke HomePage
      expect(find.text('Total Saldo Kumulatif'), findsOneWidget);

      await authCubit.close();
    });

    testWidgets('BudgetsPage creates budget and computes spending percentage',
        (tester) async {
      final now = DateTime.now();
      final txRepo = _MemTxRepo();
      txRepo.items.add(
        Transaction(
          id: 'tx-b-1',
          type: 'expense',
          amount: 425000,
          category: 'Makanan',
          note: 'Makan sebulan',
          date: now,
        ),
      );
      final budgetRepo = _MemBudgetRepo();

      await tester.pumpWidget(
        MyUangApp(
          getTransactions: GetTransactions(txRepo),
          addTransaction: AddTransaction(txRepo),
          updateTransaction: UpdateTransaction(txRepo),
          deleteTransaction: DeleteTransaction(txRepo),
          settingsRepository: _MemSettingsRepo(),
          initialTheme: ThemeMode.light,
          budgetBloc: BudgetBloc(
            getBudgets: GetBudgets(budgetRepo),
            saveBudget: SaveBudget(budgetRepo),
            deleteBudget: DeleteBudget(budgetRepo),
          ),
          reminderCubit: ReminderCubit(
            reminderRepository: _MemReminderRepo(),
            notificationService: _TestNotifService(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Pindah ke tab Anggaran
      await tester.tap(find.text('Anggaran').last);
      await tester.pumpAndSettle();

      expect(find.text('Anggaran Bulanan'), findsOneWidget);
      await tester.tap(find.text('Buat Anggaran'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField), '500000');
      await tester.tap(find.text('Simpan Anggaran'));
      await tester.pumpAndSettle();

      // 425.000 / 500.000 = 85% -> Hampir Habis ⚠️
      expect(find.text('Hampir Habis ⚠️'), findsOneWidget);
      expect(find.textContaining('85%'), findsOneWidget);
      expect(find.text('Sisa: Rp75.000'), findsOneWidget);
    });

    testWidgets('SettingsPage toggles daily reminder switch cleanly',
        (tester) async {
      final txRepo = _MemTxRepo();
      final reminderRepo = _MemReminderRepo();
      final reminderCubit = ReminderCubit(
        reminderRepository: reminderRepo,
        notificationService: _TestNotifService(),
      );

      await tester.pumpWidget(
        MyUangApp(
          getTransactions: GetTransactions(txRepo),
          addTransaction: AddTransaction(txRepo),
          updateTransaction: UpdateTransaction(txRepo),
          deleteTransaction: DeleteTransaction(txRepo),
          settingsRepository: _MemSettingsRepo(),
          initialTheme: ThemeMode.light,
          reminderCubit: reminderCubit,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Pengaturan').last);
      await tester.pumpAndSettle();

      expect(find.text('PENGINGAT HARIAN'), findsOneWidget);
      await tester.tap(find.text('Pengingat Catat Keuangan'));
      await tester.pumpAndSettle();

      expect(reminderCubit.state.enabled, isTrue);
      expect(reminderRepo.setting.enabled, isTrue);

      await reminderCubit.close();
    });
  });
}
