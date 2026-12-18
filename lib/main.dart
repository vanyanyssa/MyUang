import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'core/config/firebase_bootstrap.dart';
import 'core/theme/app_theme.dart';
import 'data/datasources/budget_local_data_source.dart';
import 'data/datasources/database_helper.dart';
import 'data/datasources/firebase_auth_data_source.dart';
import 'data/datasources/firebase_budget_data_source.dart';
import 'data/datasources/firebase_receipt_data_source.dart';
import 'data/datasources/firebase_settings_data_source.dart';
import 'data/datasources/firebase_transaction_data_source.dart';
import 'data/datasources/reminder_local_data_source.dart';
import 'data/datasources/settings_local_data_source.dart';
import 'data/datasources/sync_queue_data_source.dart';
import 'data/datasources/transaction_local_data_source.dart';
import 'data/repositories/auth_repository_impl.dart';
import 'data/repositories/budget_repository_impl.dart';
import 'data/repositories/reminder_repository_impl.dart';
import 'data/repositories/settings_repository_impl.dart';
import 'data/repositories/transaction_repository_impl.dart';
import 'data/services/sync_service.dart';
import 'domain/entities/budget.dart';
import 'domain/entities/reminder_setting.dart';
import 'domain/repositories/auth_repository.dart';
import 'domain/repositories/budget_repository.dart';
import 'domain/repositories/reminder_repository.dart';
import 'domain/repositories/settings_repository.dart';
import 'domain/usecases/add_transaction.dart';
import 'domain/usecases/auth_usecases.dart';
import 'domain/usecases/budget_usecases.dart';
import 'domain/usecases/delete_transaction.dart';
import 'domain/usecases/get_transactions.dart';
import 'domain/usecases/update_transaction.dart';
import 'presentation/bloc/auth/auth_cubit.dart';
import 'presentation/bloc/auth/auth_state.dart';
import 'presentation/bloc/budget/budget_bloc.dart';
import 'presentation/bloc/budget/budget_event.dart';
import 'presentation/bloc/reminder/reminder_cubit.dart';
import 'presentation/bloc/sync/sync_cubit.dart';
import 'presentation/bloc/theme_cubit.dart';
import 'presentation/bloc/transaction_bloc.dart';
import 'presentation/bloc/transaction_event.dart';
import 'presentation/pages/auth_pages.dart';
import 'presentation/pages/home_page.dart';
import 'presentation/services/notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inisialisasi database factory sesuai platform
  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWeb;
  } else if (defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux ||
      defaultTargetPlatform == TargetPlatform.macOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  await initializeDateFormatting('id_ID', null);
  await FirebaseBootstrap.initialize();

  // SharedPreferences & Notifikasi
  final sharedPreferences = await SharedPreferences.getInstance();
  final notificationService = NotificationService();
  await notificationService.initialize();

  // Auth (tunggu sebentar pada Web agar sesi IndexedDB Firebase pulih sebelum render gate)
  final authDataSource = FirebaseAuthDataSource();
  final AuthRepository authRepository =
      AuthRepositoryImpl(remoteDataSource: authDataSource);
  var restoredUser = authRepository.currentUser;
  if (kIsWeb && FirebaseBootstrap.isInitialized && restoredUser == null) {
    try {
      restoredUser = await authRepository
          .authStateChanges()
          .first
          .timeout(const Duration(milliseconds: 800));
    } catch (_) {
      restoredUser = authRepository.currentUser;
    }
  }
  final activeUserNotifier = ValueNotifier<String>(
    restoredUser?.uid ?? 'local_guest',
  );

  // Database & Sync Queue
  final databaseHelper = DatabaseHelper.instance;
  final syncQueueDataSource = SyncQueueDataSource(databaseHelper: databaseHelper);

  // Local Data Sources
  final transactionLocalDataSource = TransactionLocalDataSource(
    databaseHelper: databaseHelper,
    syncQueueDataSource: syncQueueDataSource,
    activeUserIdProvider: () => activeUserNotifier.value,
  );
  final budgetLocalDataSource = BudgetLocalDataSource(
    databaseHelper: databaseHelper,
    syncQueueDataSource: syncQueueDataSource,
    activeUserIdProvider: () => activeUserNotifier.value,
  );
  final settingsLocalDataSource =
      SettingsLocalDataSource(sharedPreferences: sharedPreferences);
  final reminderLocalDataSource =
      ReminderLocalDataSource(sharedPreferences: sharedPreferences);

  // Cloud Data Sources & SyncService
  final syncService = SyncService(
    transactionLocalDataSource: transactionLocalDataSource,
    budgetLocalDataSource: budgetLocalDataSource,
    syncQueueDataSource: syncQueueDataSource,
    firebaseTransactionDataSource: FirebaseTransactionDataSource(),
    firebaseBudgetDataSource: FirebaseBudgetDataSource(),
    firebaseReceiptDataSource: FirebaseReceiptDataSource(),
    settingsLocalDataSource: settingsLocalDataSource,
    reminderLocalDataSource: reminderLocalDataSource,
    firebaseSettingsDataSource: FirebaseSettingsDataSource(),
  );

  late SyncCubit syncCubit;

  // Repositories
  final transactionRepository = TransactionRepositoryImpl(
    localDataSource: transactionLocalDataSource,
    onLocalMutation: () => syncCubit.syncNow(),
  );
  final budgetRepository = BudgetRepositoryImpl(
    localDataSource: budgetLocalDataSource,
    onLocalMutation: () => syncCubit.syncNow(),
  );

  // Settings & Reminder
  final settingsRepository = SettingsRepositoryImpl(
    localDataSource: settingsLocalDataSource,
    onLocalMutation: () => syncCubit.syncNow(),
  );
  final reminderRepository = ReminderRepositoryImpl(
    localDataSource: reminderLocalDataSource,
    onLocalMutation: () => syncCubit.syncNow(),
  );

  final initialTheme = await settingsRepository.getThemeMode();
  final initialReminder = await reminderRepository.getReminderSetting();

  // BLoCs & Cubits
  final authCubit = AuthCubit(
    authRepository: authRepository,
    signInUseCase: SignInWithEmail(authRepository),
    signUpUseCase: SignUpWithEmail(authRepository),
    resetPasswordUseCase: SendPasswordReset(authRepository),
    signOutUseCase: SignOutUser(authRepository),
    initialUser: restoredUser,
  );

  final transactionBloc = TransactionBloc(
    getTransactions: GetTransactions(transactionRepository),
    addTransaction: AddTransaction(transactionRepository),
    updateTransaction: UpdateTransaction(transactionRepository),
    deleteTransaction: DeleteTransaction(transactionRepository),
  );

  final budgetBloc = BudgetBloc(
    getBudgets: GetBudgets(budgetRepository),
    saveBudget: SaveBudget(budgetRepository),
    deleteBudget: DeleteBudget(budgetRepository),
  );

  final themeCubit = ThemeCubit(
    settingsRepository: settingsRepository,
    initialTheme: initialTheme,
  );

  final reminderCubit = ReminderCubit(
    reminderRepository: reminderRepository,
    notificationService: notificationService,
    initialSetting: initialReminder,
  );

  syncCubit = SyncCubit(
    syncService: syncService,
    activeUserIdProvider: () => activeUserNotifier.value,
    onDataUpdatedFromSync: () {
      final now = DateTime.now();
      transactionBloc.add(LoadTransactions());
      budgetBloc.add(LoadBudgets(month: now.month, year: now.year));
    },
    onSettingsUpdatedFromSync: () {
      themeCubit.loadTheme();
      reminderCubit.loadReminder();
    },
  );

  await reminderCubit.loadReminder();

  runApp(
    MyUangApp(
      getTransactions: GetTransactions(transactionRepository),
      addTransaction: AddTransaction(transactionRepository),
      updateTransaction: UpdateTransaction(transactionRepository),
      deleteTransaction: DeleteTransaction(transactionRepository),
      settingsRepository: settingsRepository,
      initialTheme: initialTheme,
      authCubit: authCubit,
      transactionBloc: transactionBloc,
      budgetBloc: budgetBloc,
      themeCubit: themeCubit,
      reminderCubit: reminderCubit,
      syncCubit: syncCubit,
      activeUserNotifier: activeUserNotifier,
      requireAuthGate: true,
    ),
  );
}

class MyUangApp extends StatelessWidget {
  final GetTransactions getTransactions;
  final AddTransaction addTransaction;
  final UpdateTransaction updateTransaction;
  final DeleteTransaction deleteTransaction;
  final SettingsRepository settingsRepository;
  final ThemeMode initialTheme;

  final AuthCubit? authCubit;
  final TransactionBloc? transactionBloc;
  final BudgetBloc? budgetBloc;
  final ThemeCubit? themeCubit;
  final ReminderCubit? reminderCubit;
  final SyncCubit? syncCubit;
  final ValueNotifier<String>? activeUserNotifier;
  final bool requireAuthGate;

  const MyUangApp({
    super.key,
    required this.getTransactions,
    required this.addTransaction,
    required this.updateTransaction,
    required this.deleteTransaction,
    required this.settingsRepository,
    required this.initialTheme,
    this.authCubit,
    this.transactionBloc,
    this.budgetBloc,
    this.themeCubit,
    this.reminderCubit,
    this.syncCubit,
    this.activeUserNotifier,
    this.requireAuthGate = false,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedAuthCubit = authCubit ?? _buildFallbackAuthCubit();
    final resolvedTxBloc = transactionBloc ??
        TransactionBloc(
          getTransactions: getTransactions,
          addTransaction: addTransaction,
          updateTransaction: updateTransaction,
          deleteTransaction: deleteTransaction,
        );
    final resolvedBudgetBloc = budgetBloc ?? _buildFallbackBudgetBloc();
    final resolvedThemeCubit = themeCubit ??
        ThemeCubit(
          settingsRepository: settingsRepository,
          initialTheme: initialTheme,
        );
    final resolvedReminderCubit = reminderCubit ?? _buildFallbackReminderCubit();
    final resolvedSyncCubit = syncCubit ?? _buildFallbackSyncCubit();

    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthCubit>.value(value: resolvedAuthCubit),
        BlocProvider<TransactionBloc>.value(value: resolvedTxBloc),
        BlocProvider<BudgetBloc>.value(value: resolvedBudgetBloc),
        BlocProvider<ReminderCubit>.value(value: resolvedReminderCubit),
        BlocProvider<SyncCubit>.value(value: resolvedSyncCubit),
        BlocProvider<ThemeCubit>.value(value: resolvedThemeCubit),
      ],
      child: BlocListener<AuthCubit, AuthState>(
        listener: (context, authState) {
          if (authState is AuthAuthenticated) {
            activeUserNotifier?.value = authState.user.uid;
            final now = DateTime.now();
            resolvedTxBloc.add(LoadTransactions());
            resolvedBudgetBloc.add(
              LoadBudgets(month: now.month, year: now.year),
            );
            resolvedSyncCubit.syncNow();
          } else if (authState is AuthUnauthenticated) {
            activeUserNotifier?.value = 'local_guest';
            resolvedSyncCubit.resetToLocalOnly();
          }
        },
        child: BlocBuilder<ThemeCubit, ThemeMode>(
          builder: (context, themeMode) {
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              title: 'MyUang',
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: themeMode,
              home: requireAuthGate
                  ? BlocBuilder<AuthCubit, AuthState>(
                      builder: (context, authState) {
                        if (authState is AuthAuthenticated) {
                          return const HomePage();
                        }
                        return const LoginPage();
                      },
                    )
                  : const HomePage(),
            );
          },
        ),
      ),
    );
  }

  AuthCubit _buildFallbackAuthCubit() {
    final repo = AuthRepositoryImpl(remoteDataSource: FirebaseAuthDataSource());
    final cubit = AuthCubit(
      authRepository: repo,
      signInUseCase: SignInWithEmail(repo),
      signUpUseCase: SignUpWithEmail(repo),
      resetPasswordUseCase: SendPasswordReset(repo),
      signOutUseCase: SignOutUser(repo),
    );
    cubit.continueAsLocalGuest();
    return cubit;
  }

  BudgetBloc _buildFallbackBudgetBloc() {
    final repo = _InMemoryBudgetRepo();
    return BudgetBloc(
      getBudgets: GetBudgets(repo),
      saveBudget: SaveBudget(repo),
      deleteBudget: DeleteBudget(repo),
    );
  }

  ReminderCubit _buildFallbackReminderCubit() {
    return ReminderCubit(
      reminderRepository: _InMemoryReminderRepo(),
      notificationService: NotificationService(),
    );
  }

  SyncCubit _buildFallbackSyncCubit() {
    final dbHelper = DatabaseHelper.instance;
    final txLocal = TransactionLocalDataSource(databaseHelper: dbHelper);
    final budgetLocal = BudgetLocalDataSource(databaseHelper: dbHelper);
    final queue = SyncQueueDataSource(databaseHelper: dbHelper);
    final syncSvc = SyncService(
      transactionLocalDataSource: txLocal,
      budgetLocalDataSource: budgetLocal,
      syncQueueDataSource: queue,
      firebaseTransactionDataSource: FirebaseTransactionDataSource(),
      firebaseBudgetDataSource: FirebaseBudgetDataSource(),
      firebaseReceiptDataSource: FirebaseReceiptDataSource(),
    );
    return SyncCubit(
      syncService: syncSvc,
      activeUserIdProvider: () => 'local_guest',
    );
  }
}

class _InMemoryBudgetRepo implements BudgetRepository {
  final List<Budget> _items = [];

  @override
  Future<List<Budget>> getBudgets({int? month, int? year}) async {
    return _items
        .where((b) =>
            (month == null || b.month == month) &&
            (year == null || b.year == year))
        .toList();
  }

  @override
  Future<void> saveBudget(Budget budget) async {
    _items.removeWhere((b) => b.id == budget.id);
    _items.add(budget);
  }

  @override
  Future<void> deleteBudget(String id) async {
    _items.removeWhere((b) => b.id == id);
  }
}

class _InMemoryReminderRepo implements ReminderRepository {
  ReminderSetting _setting = const ReminderSetting();

  @override
  Future<ReminderSetting> getReminderSetting() async => _setting;

  @override
  Future<void> saveReminderSetting(ReminderSetting setting) async {
    _setting = setting;
  }
}
