import 'package:flutter/material.dart';

import 'progress_repository.dart';

/// System / light / dark, remembered in the database (and therefore
/// carried over by export/import).
class ThemeController extends ValueNotifier<ThemeMode> {
  final ProgressRepository repo;
  ThemeController(this.repo) : super(ThemeMode.system);

  Future<void> load() async {
    final saved = await repo.getValue('theme');
    value = ThemeMode.values.firstWhere(
      (m) => m.name == saved,
      orElse: () => ThemeMode.system,
    );
  }

  Future<void> set(ThemeMode mode) async {
    value = mode;
    await repo.setValue('theme', mode.name);
  }
}
