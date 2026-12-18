import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/repositories/settings_repository.dart';

/// Mengelola state tema aplikasi (System, Light, Dark) dan menyimpannya ke
/// penyimpanan lokal via [SettingsRepository].
class ThemeCubit extends Cubit<ThemeMode> {
  final SettingsRepository settingsRepository;

  ThemeCubit({
    required this.settingsRepository,
    ThemeMode initialTheme = ThemeMode.system,
  }) : super(initialTheme);

  /// Memuat preferensi tema yang tersimpan di perangkat.
  Future<void> loadTheme() async {
    try {
      final theme = await settingsRepository.getThemeMode();
      emit(theme);
    } catch (_) {
      // Pertahankan state tema saat ini jika gagal membaca penyimpanan
    }
  }

  /// Mengubah tema aplikasi sekaligus menyimpannya secara persisten.
  Future<void> setTheme(ThemeMode mode) async {
    emit(mode);
    try {
      await settingsRepository.setThemeMode(mode);
    } catch (_) {
      // UI tetap berubah agar responsif meski penyimpanan lokal bermasalah
    }
  }
}
