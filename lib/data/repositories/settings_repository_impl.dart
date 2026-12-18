import 'package:flutter/material.dart';

import '../../domain/repositories/settings_repository.dart';
import '../datasources/settings_local_data_source.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  final SettingsLocalDataSource localDataSource;
  final Future<void> Function()? onLocalMutation;

  SettingsRepositoryImpl({
    required this.localDataSource,
    this.onLocalMutation,
  });

  @override
  Future<ThemeMode> getThemeMode() async {
    return await localDataSource.getThemeMode();
  }

  @override
  Future<void> setThemeMode(ThemeMode themeMode) async {
    await localDataSource.setThemeMode(themeMode);
    if (onLocalMutation != null) {
      await onLocalMutation!();
    }
  }
}
