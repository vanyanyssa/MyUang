import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/entities/reminder_setting.dart';
import '../../domain/entities/transaction.dart';
import '../bloc/auth/auth_cubit.dart';
import '../bloc/auth/auth_state.dart';
import '../bloc/reminder/reminder_cubit.dart';
import '../bloc/sync/sync_cubit.dart';
import '../bloc/theme_cubit.dart';
import '../bloc/transaction_bloc.dart';
import '../bloc/transaction_event.dart';
import '../bloc/transaction_state.dart';
import '../widgets/responsive_layout.dart';
import '../widgets/sync_status_badge.dart';

/// Halaman pengaturan akun, sinkronisasi cloud, pengingat harian, tema,
/// penyimpanan lokal, dan informasi aplikasi.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  Future<void> _pickReminderTime(
    BuildContext context,
    ReminderSetting current,
  ) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current.hour, minute: current.minute),
      helpText: 'Pilih Jam Pengingat Harian',
      cancelText: 'Batal',
      confirmText: 'Simpan',
    );
    if (picked == null || !context.mounted) return;
    await context
        .read<ReminderCubit>()
        .updateTime(hour: picked.hour, minute: picked.minute);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Jam pengingat diubah ke ${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')} ⏰',
        ),
      ),
    );
  }

  Future<void> _seedSampleTransactions(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text(
          'Muat Data Contoh?',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: const Text(
          'MyUang bakal menambahkan 6 contoh transaksi bulan ini biar kamu bisa langsung lihat grafik & statistiknya.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Tambahkan'),
          ),
        ],
      ),
    );

    if (confirm != true || !context.mounted) return;

    final now = DateTime.now();
    const uuid = Uuid();
    final samples = [
      Transaction(
        id: uuid.v4(),
        type: 'income',
        amount: 3500000,
        category: 'Uang Saku',
        note: 'Kiriman bulanan',
        date: DateTime(now.year, now.month, 1, 9, 0),
      ),
      Transaction(
        id: uuid.v4(),
        type: 'income',
        amount: 750000,
        category: 'Bisnis',
        note: 'Freelance desain poster',
        date: DateTime(now.year, now.month, 5, 14, 30),
      ),
      Transaction(
        id: uuid.v4(),
        type: 'expense',
        amount: 120000,
        category: 'Makanan',
        note: 'Ngopi & makan siang bareng temen',
        date: now.subtract(const Duration(days: 1)),
      ),
      Transaction(
        id: uuid.v4(),
        type: 'expense',
        amount: 85000,
        category: 'Transportasi',
        note: 'Isi bensin & parkir',
        date: now.subtract(const Duration(days: 2)),
      ),
      Transaction(
        id: uuid.v4(),
        type: 'expense',
        amount: 250000,
        category: 'Pendidikan',
        note: 'Beli buku referensi kuliah',
        date: now.subtract(const Duration(days: 3)),
      ),
      Transaction(
        id: uuid.v4(),
        type: 'expense',
        amount: 150000,
        category: 'Hiburan',
        note: 'Nonton bioskop akhir pekan',
        date: now.subtract(const Duration(days: 4)),
      ),
    ];

    final bloc = context.read<TransactionBloc>();
    for (final tx in samples) {
      bloc.add(AddTransactionEvent(tx));
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Yeay! 6 transaksi contoh berhasil ditambahkan ✨'),
        backgroundColor: AppTheme.incomeColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: ResponsiveContainer(
          maxWidth: 760,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Akun & Sinkronisasi Cloud
              _sectionLabel('AKUN & SINKRONISASI'),
              const SizedBox(height: 8),
              BlocBuilder<AuthCubit, AuthState>(
                builder: (context, authState) {
                  final user =
                      authState is AuthAuthenticated ? authState.user : null;
                  final isGuest = user == null || user.isLocalGuest;

                  return Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: _iconBadge(
                            icon: isGuest
                                ? Icons.person_outline_rounded
                                : Icons.verified_user_rounded,
                            color: isGuest
                                ? Colors.blueGrey
                                : AppTheme.primaryColor,
                          ),
                          title: Text(
                            user?.effectiveName ?? 'Mode Lokal Offline',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            isGuest
                                ? 'Data tersimpan lokal di perangkat'
                                : user.email,
                          ),
                          trailing: const SyncStatusBadge(),
                        ),
                        const Divider(height: 1),
                        if (!isGuest)
                          ListTile(
                            leading: _iconBadge(
                              icon: Icons.sync_rounded,
                              color: AppTheme.secondaryColor,
                            ),
                            title: const Text(
                              'Sinkronkan Sekarang',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: const Text(
                              'Kirim & ambil data terbaru dari Firebase Cloud',
                            ),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => context.read<SyncCubit>().syncNow(),
                          ),
                        if (!isGuest) const Divider(height: 1),
                        ListTile(
                          leading: _iconBadge(
                            icon: isGuest
                                ? Icons.login_rounded
                                : Icons.logout_rounded,
                            color: isGuest
                                ? AppTheme.primaryColor
                                : AppTheme.expenseColor,
                          ),
                          title: Text(
                            isGuest ? 'Masuk / Daftar Akun Firebase' : 'Keluar Akun',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: isGuest
                                  ? Theme.of(context).colorScheme.primary
                                  : AppTheme.expenseColor,
                            ),
                          ),
                          subtitle: Text(
                            isGuest
                                ? 'Aktifkan sinkronisasi antarperangkat'
                                : 'Ganti akun atau kunci data akun ini',
                          ),
                          onTap: isGuest
                              ? () => context.read<AuthCubit>().signOut()
                              : () async {
                                  final pending =
                                      context.read<SyncCubit>().state.pendingCount;
                                  final confirm = await showDialog<bool>(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(22),
                                      ),
                                      title: const Text(
                                        'Keluar dari Akun?',
                                        style: TextStyle(fontWeight: FontWeight.w800),
                                      ),
                                      content: Text(
                                        pending > 0
                                            ? 'Masih ada $pending perubahan belum tersinkron ke cloud. Data tetap aman di perangkat untuk akun ini, lanjut keluar?'
                                            : 'Kamu akan kembali ke halaman login. Data akun ini tetap tersimpan aman.',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () => Navigator.pop(ctx, false),
                                          child: const Text('Batal'),
                                        ),
                                        ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: AppTheme.expenseColor,
                                            foregroundColor: Colors.white,
                                          ),
                                          onPressed: () => Navigator.pop(ctx, true),
                                          child: const Text('Keluar'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (confirm == true && context.mounted) {
                                    await context.read<AuthCubit>().signOut();
                                  }
                                },
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 24),

              // 2. Pengingat Harian
              _sectionLabel('PENGINGAT HARIAN'),
              const SizedBox(height: 8),
              BlocBuilder<ReminderCubit, ReminderSetting>(
                builder: (context, reminder) {
                  return Card(
                    child: Column(
                      children: [
                        SwitchListTile(
                          secondary: _iconBadge(
                            icon: Icons.notifications_active_rounded,
                            color: AppTheme.warningColor,
                          ),
                          title: const Text(
                            'Pengingat Catat Keuangan',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            reminder.enabled
                                ? 'Aktif setiap hari pukul ${reminder.formattedTime}'
                                : 'Nonaktif • Aktifkan biar nggak lupa catat transaksi',
                          ),
                          value: reminder.enabled,
                          onChanged: (val) async {
                            final ok = await context
                                .read<ReminderCubit>()
                                .toggleReminder(val);
                            if (!ok && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    kIsWeb
                                        ? 'Notifikasi pengingat terjadwal hanya didukung pada aplikasi Android/iOS.'
                                        : 'Izin notifikasi belum diberikan. Aktifkan di pengaturan perangkat ya.',
                                  ),
                                  backgroundColor: AppTheme.expenseColor,
                                ),
                              );
                            }
                          },
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: _iconBadge(
                            icon: Icons.access_time_rounded,
                            color: AppTheme.primaryColor,
                          ),
                          title: const Text(
                            'Jam Pengingat',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text('Pukul ${reminder.formattedTime}'),
                          trailing: const Icon(Icons.edit_rounded, size: 18),
                          onTap: () => _pickReminderTime(context, reminder),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 24),

              // 3. Tampilan / Tema
              _sectionLabel('TAMPILAN'),
              const SizedBox(height: 8),
              BlocBuilder<ThemeCubit, ThemeMode>(
                builder: (context, currentMode) {
                  return Card(
                    child: RadioGroup<ThemeMode>(
                      groupValue: currentMode,
                      onChanged: (mode) {
                        if (mode != null) {
                          context.read<ThemeCubit>().setTheme(mode);
                        }
                      },
                      child: const Column(
                        children: [
                          RadioListTile<ThemeMode>(
                            title: Text(
                              'Ikuti Pengaturan Sistem',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text('Otomatis ikut tema HP atau browser kamu'),
                            secondary: Icon(Icons.brightness_auto_rounded),
                            value: ThemeMode.system,
                          ),
                          Divider(height: 1),
                          RadioListTile<ThemeMode>(
                            title: Text(
                              'Tema Terang',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text('Cerah, bersih, dan segar buat siang hari'),
                            secondary: Icon(Icons.light_mode_rounded),
                            value: ThemeMode.light,
                          ),
                          Divider(height: 1),
                          RadioListTile<ThemeMode>(
                            title: Text(
                              'Tema Gelap',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text('Adem di mata pas lagi santai malam hari'),
                            secondary: Icon(Icons.dark_mode_rounded),
                            value: ThemeMode.dark,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 24),

              // 4. Penyimpanan Data
              _sectionLabel('PENYIMPANAN DATA'),
              const SizedBox(height: 8),
              BlocBuilder<TransactionBloc, TransactionState>(
                builder: (context, state) {
                  final txCount =
                      state is TransactionLoaded ? state.transactions.length : 0;
                  return Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: _iconBadge(
                            icon: Icons.storage_rounded,
                            color: AppTheme.primaryColor,
                          ),
                          title: const Text(
                            'Database Lokal (SQLite)',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: const Text(
                            'Semua catatan tersimpan aman langsung di perangkatmu',
                          ),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.incomeColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              'Aktif',
                              style: TextStyle(
                                color: AppTheme.incomeColor,
                                fontWeight: FontWeight.w700,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: _iconBadge(
                            icon: Icons.receipt_long_rounded,
                            color: AppTheme.incomeColor,
                          ),
                          title: const Text(
                            'Total Transaksi Tersimpan',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text('$txCount catatan transaksi'),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: _iconBadge(
                            icon: Icons.tune_rounded,
                            color: AppTheme.warningColor,
                          ),
                          title: const Text(
                            'Shared Preferences',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: const Text(
                            'Menyimpan preferensi tema & pengingat harianmu',
                          ),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: _iconBadge(
                            icon: Icons.auto_awesome_rounded,
                            color: AppTheme.secondaryColor,
                          ),
                          title: const Text(
                            'Muat Data Contoh',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: const Text(
                            'Tambahkan beberapa transaksi contoh buat coba grafik',
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => _seedSampleTransactions(context),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 24),

              // 5. Tentang Aplikasi
              _sectionLabel('TENTANG MYUANG'),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [AppTheme.primaryColor, Color(0xFF7C3AED)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          'MU',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      title: const Text(
                        'MyUang - Teman Catat Keuanganmu',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text(
                        'Versi 1.0.0+1 • Flutter, BLoC, SQLite & Firebase',
                      ),
                    ),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'MyUang bantu kamu mencatat pemasukan dan pengeluaran harian beserta foto struk, mengatur anggaran bulanan, menjadwalkan pengingat harian, memantau statistik keuangan, mengekspor laporan PDF, serta menyinkronkan data secara offline-first ke Firebase.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: isDark
                              ? Colors.grey.shade300
                              : Colors.grey.shade700,
                          height: 1.55,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: Colors.grey,
          letterSpacing: 1.1,
        ),
      ),
    );
  }

  Widget _iconBadge({required IconData icon, required Color color}) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Icon(icon, color: color, size: 20),
    );
  }
}
