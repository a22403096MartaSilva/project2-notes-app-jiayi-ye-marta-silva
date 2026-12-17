import 'package:flutter/material.dart';

/// Ordem da lista de notas.
enum NoteSortOrder { recent, title }

/// Preferências do utilizador, em users/{uid}/settings/preferences.
class AppSettings {
  final ThemeMode themeMode;
  final bool showDailyQuote;
  final NoteSortOrder sortOrder;

  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.showDailyQuote = true,
    this.sortOrder = NoteSortOrder.recent,
  });

  factory AppSettings.fromMap(Map<String, dynamic>? data) {
    if (data == null) return const AppSettings();
    return AppSettings(
      themeMode: _themeFromString(data['themeMode']),
      showDailyQuote: data['showDailyQuote'] != false,
      sortOrder: data['sortOrder'] == 'title'
          ? NoteSortOrder.title
          : NoteSortOrder.recent,
    );
  }

  Map<String, dynamic> toMap() => {
    'themeMode': themeMode.name,
    'showDailyQuote': showDailyQuote,
    'sortOrder': sortOrder.name,
  };

  AppSettings copyWith({
    ThemeMode? themeMode,
    bool? showDailyQuote,
    NoteSortOrder? sortOrder,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      showDailyQuote: showDailyQuote ?? this.showDailyQuote,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  static ThemeMode _themeFromString(Object? value) {
    switch (value) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }
}