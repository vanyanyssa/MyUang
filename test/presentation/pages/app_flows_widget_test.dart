import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:myuang/domain/entities/transaction.dart';
import 'package:myuang/domain/repositories/settings_repository.dart';
import 'package:myuang/domain/repositories/transaction_repository.dart';
import 'package:myuang/domain/usecases/add_transaction.dart';
import 'package:myuang/domain/usecases/delete_transaction.dart';
import 'package:myuang/domain/usecases/get_transactions.dart';
import 'package:myuang/domain/usecases/update_transaction.dart';
import 'package:myuang/main.dart';
import 'package:myuang/presentation/widgets/transaction_tile.dart';

class InMemoryTransactionRepo implements TransactionRepository {
  final List<Transaction> items = [];
  bool shouldThrowOnGet = false;

  @override
  Future<List<Transaction>> getTransactions() async {
    if (shouldThrowOnGet) {
      throw Exception('Simulasi error database');
    }
    return List<Transaction>.from(items)
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  @override
  Future<void> addTransaction(Transaction transaction) async {
    items.removeWhere((t) => t.id == transaction.id);
    items.add(transaction);
  }

  @override
  Future<void> updateTransaction(Transaction transaction) async {
    final idx = items.indexWhere((t) => t.id == transaction.id);
    if (idx != -1) items[idx] = transaction;
  }

  @override
  Future<void> deleteTransaction(String id) async {
    items.removeWhere((t) => t.id == id);
  }
}

class InMemorySettingsRepo implements SettingsRepository {
  ThemeMode mode = ThemeMode.light;

  @override
  Future<ThemeMode> getThemeMode() async => mode;

  @override
  Future<void> setThemeMode(ThemeMode themeMode) async {
    mode = themeMode;
  }
}

Widget _buildTestApp(
  InMemoryTransactionRepo txRepo,
  InMemorySettingsRepo settingsRepo,
) {
  return MyUangApp(
    getTransactions: GetTransactions(txRepo),
    addTransaction: AddTransaction(txRepo),
    updateTransaction: UpdateTransaction(txRepo),
    deleteTransaction: DeleteTransaction(txRepo),
    settingsRepository: settingsRepo,
    initialTheme: settingsRepo.mode,
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting('id_ID', null);
  });

  group('End-to-End Widget & Responsiveness Tests', () {
    testWidgets('Mobile layout uses NavigationBar and shows empty state when no data',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final txRepo = InMemoryTransactionRepo();
      final settingsRepo = InMemorySettingsRepo();

      await tester.pumpWidget(_buildTestApp(txRepo, settingsRepo));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.text('Dompetmu masih bersih nih!'), findsOneWidget);
    });

    testWidgets('Wide layout uses NavigationRail without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final txRepo = InMemoryTransactionRepo();
      final settingsRepo = InMemorySettingsRepo();
      txRepo.items.add(
        Transaction(
          id: 'tx-wide-1',
          type: 'income',
          amount: 5000000,
          category: 'Gaji',
          note: 'Gaji bulanan',
          date: DateTime.now(),
        ),
      );

      await tester.pumpWidget(_buildTestApp(txRepo, settingsRepo));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('Rp5.000.000'), findsWidgets);
    });

    testWidgets('Error state displays retry button and recovers on retry',
        (tester) async {
      final txRepo = InMemoryTransactionRepo()..shouldThrowOnGet = true;
      final settingsRepo = InMemorySettingsRepo();

      await tester.pumpWidget(_buildTestApp(txRepo, settingsRepo));
      await tester.pumpAndSettle();

      expect(find.text('Ups, ada kendala nih!'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);

      txRepo.shouldThrowOnGet = false;
      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();

      expect(find.text('Dompetmu masih bersih nih!'), findsOneWidget);
    });

    testWidgets('AddEditTransactionPage validates input and saves new transaction',
        (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final txRepo = InMemoryTransactionRepo();
      final settingsRepo = InMemorySettingsRepo();

      await tester.pumpWidget(_buildTestApp(txRepo, settingsRepo));
      await tester.pumpAndSettle();

      // Buka form tambah transaksi
      await tester.tap(find.text('Catat Transaksi'));
      await tester.pumpAndSettle();

      // Validasi nominal kosong
      await tester.ensureVisible(find.text('Simpan Catatan'));
      await tester.tap(find.text('Simpan Catatan'));
      await tester.pumpAndSettle();
      expect(find.text('Nominal wajib diisi ya'), findsOneWidget);

      // Isi nominal dengan preset cepat + 50rb
      await tester.ensureVisible(find.text('+ 50rb'));
      await tester.tap(find.text('+ 50rb'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Contoh: Kopi susu + roti bakar bareng temen'),
        'Kopi susu gula aren',
      );

      await tester.ensureVisible(find.text('Simpan Catatan'));
      await tester.tap(find.text('Simpan Catatan'));
      await tester.pumpAndSettle();

      // Kembali ke dashboard dan pastikan transaksi tampil & tersimpan
      expect(txRepo.items.length, 1);
      expect(txRepo.items.first.amount, 50000);
      expect(find.textContaining('Kopi susu gula aren'), findsOneWidget);
    });

    testWidgets('AllTransactionsPage filters, searches, and deletes transaction',
        (tester) async {
      final txRepo = InMemoryTransactionRepo();
      final settingsRepo = InMemorySettingsRepo();
      txRepo.items.addAll([
        Transaction(
          id: 'tx-a',
          type: 'expense',
          amount: 35000,
          category: 'Makanan',
          note: 'Nasi goreng',
          date: DateTime.now(),
        ),
        Transaction(
          id: 'tx-b',
          type: 'income',
          amount: 1000000,
          category: 'Hadiah',
          note: 'Bonus proyek',
          date: DateTime.now().subtract(const Duration(days: 1)),
        ),
      ]);

      await tester.pumpWidget(_buildTestApp(txRepo, settingsRepo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Transaksi').last);
      await tester.pumpAndSettle();

      expect(find.text('2 transaksi ditampilkan'), findsOneWidget);

      // Filter Pemasukan
      await tester.tap(find.widgetWithText(ChoiceChip, 'Pemasukan'));
      await tester.pumpAndSettle();
      expect(find.text('1 transaksi ditampilkan'), findsOneWidget);
      expect(find.textContaining('Bonus proyek'), findsOneWidget);

      // Reset ke Semua dan cari
      await tester.tap(find.widgetWithText(ChoiceChip, 'Semua'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Nasi goreng');
      await tester.pumpAndSettle();
      expect(find.text('1 transaksi ditampilkan'), findsOneWidget);

      // Buka detail modal dan hapus
      await tester.tap(find.byType(TransactionTile).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ya, Hapus'));
      await tester.pumpAndSettle();

      expect(txRepo.items.length, 1);
    });

    testWidgets('StatisticsPage switches tabs and SettingsPage changes theme',
        (tester) async {
      final txRepo = InMemoryTransactionRepo();
      final settingsRepo = InMemorySettingsRepo();
      txRepo.items.add(
        Transaction(
          id: 'tx-stat-1',
          type: 'expense',
          amount: 120000,
          category: 'Belanja',
          note: 'Beli kaos',
          date: DateTime.now(),
        ),
      );

      await tester.pumpWidget(_buildTestApp(txRepo, settingsRepo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Statistik').last);
      await tester.pumpAndSettle();
      expect(find.text('Statistik Keuangan'), findsOneWidget);

      await tester.tap(find.text('3 Bulan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tahunan'));
      await tester.pumpAndSettle();

      // Pindah ke Pengaturan dan ubah tema ke Gelap
      await tester.tap(find.text('Pengaturan').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Tema Gelap'));
      await tester.tap(find.text('Tema Gelap'));
      await tester.pumpAndSettle();
      expect(settingsRepo.mode, ThemeMode.dark);
    });
  });
}
