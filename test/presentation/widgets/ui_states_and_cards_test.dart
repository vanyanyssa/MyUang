import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:myuang/domain/entities/financial_statistics.dart';
import 'package:myuang/domain/entities/transaction.dart';
import 'package:myuang/presentation/widgets/balance_hero_card.dart';
import 'package:myuang/presentation/widgets/monthly_health_card.dart';
import 'package:myuang/presentation/widgets/state_views.dart';
import 'package:myuang/presentation/widgets/transaction_tile.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting('id_ID', null);
  });

  group('Reusable State Views & Cards Tests', () {
    testWidgets('AppLoadingView renders indicator and message', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: AppLoadingView(message: 'Memuat saldo...')),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Memuat saldo...'), findsOneWidget);
    });

    testWidgets('AppEmptyView renders title, subtitle, and triggers action',
        (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppEmptyView(
              icon: Icons.savings_rounded,
              title: 'Belum ada catatan',
              subtitle: 'Mulai catat sekarang',
              actionLabel: 'Tambah',
              onAction: () => tapped = true,
            ),
          ),
        ),
      );

      expect(find.text('Belum ada catatan'), findsOneWidget);
      expect(find.text('Mulai catat sekarang'), findsOneWidget);
      await tester.tap(find.text('Tambah'));
      expect(tapped, isTrue);
    });

    testWidgets('AppErrorView renders message and triggers retry',
        (tester) async {
      var retried = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppErrorView(
              message: 'Koneksi database gagal',
              onRetry: () => retried = true,
            ),
          ),
        ),
      );

      expect(find.text('Koneksi database gagal'), findsOneWidget);
      await tester.tap(find.text('Coba Lagi'));
      expect(retried, isTrue);
    });

    testWidgets('BalanceHeroCard toggles obscured balance on eye tap',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: BalanceHeroCard(
              balance: 1500000,
              totalIncome: 2000000,
              totalExpense: 500000,
            ),
          ),
        ),
      );

      expect(find.text('Rp1.500.000'), findsOneWidget);
      await tester.tap(find.byTooltip('Sembunyikan Saldo'));
      await tester.pumpAndSettle();
      expect(find.text('Rp ••••••••'), findsOneWidget);

      await tester.tap(find.byTooltip('Tampilkan Saldo'));
      await tester.pumpAndSettle();
      expect(find.text('Rp1.500.000'), findsOneWidget);
    });

    testWidgets('MonthlyHealthCard displays correct status badge',
        (tester) async {
      final healthyStats = PeriodStatistics(
        periodType: PeriodType.monthly,
        startDate: DateTime(2026, 10, 1),
        endDate: DateTime(2026, 10, 31),
        periodTitle: 'Oktober 2026',
        totalIncome: 4000000,
        totalExpense: 1000000,
        netBalance: 3000000,
        transactionCount: 4,
        expenseCategories: const [],
        incomeCategories: const [],
        monthlyBreakdown: const [],
        dailyBreakdown: const [],
        transactions: const [],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: MonthlyHealthCard(stats: healthyStats)),
        ),
      );

      expect(find.text('Hemat Banget ✨'), findsOneWidget);
      expect(find.textContaining('Oktober 2026'), findsOneWidget);
    });

    testWidgets('TransactionTile renders info and handles tap', (tester) async {
      var tapped = false;
      final tx = Transaction(
        id: 'tx-tile-1',
        type: 'expense',
        amount: 45000,
        category: 'Makanan',
        note: 'Bakso spesial',
        date: DateTime(2026, 10, 20),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TransactionTile(
              transaction: tx,
              onTap: () => tapped = true,
            ),
          ),
        ),
      );

      expect(find.textContaining('Makanan'), findsOneWidget);
      expect(find.textContaining('Bakso spesial'), findsOneWidget);
      expect(find.text('-Rp45.000'), findsOneWidget);
      await tester.tap(find.byType(TransactionTile));
      expect(tapped, isTrue);
    });
  });
}
