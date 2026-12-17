import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/app_settings.dart';
import '../services/auth_service.dart';
import '../services/cache_service.dart';
import '../services/firestore_service.dart';

/// Preferências do utilizador (tema, citação do dia, ordenação).
/// Ficam no Firestore (users/{uid}/settings/preferences) para seguirem a
/// conta entre aparelhos; o tema também fica em cache local para a app
/// abrir logo com o tema certo, antes do login.
class SettingsProvider extends ChangeNotifier {
  SettingsProvider({
    FirestoreService? firestoreService,
    AuthService? authService,
    CacheService? cacheService,
  })  : _firestore = firestoreService ?? FirestoreService(),
        _cache = cacheService ?? CacheService() {
    final auth = authService ?? AuthService();
    _loadCachedTheme();
    _onUserChanged(auth.currentUser);
    _authSubscription = auth.authStateChanges.listen(_onUserChanged);
  }

  final FirestoreService _firestore;
  final CacheService _cache;
  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<AppSettings>? _settingsSubscription;
  String? _uid;
  bool _disposed = false;

  static const _themeKey = 'theme_mode';

  AppSettings _settings = const AppSettings();
  AppSettings get settings => _settings;
  ThemeMode get themeMode => _settings.themeMode;

  Future<void> _loadCachedTheme() async {
    final cached = await _cache.readString(_themeKey);
    if (cached == null) return;
    _settings = _settings.copyWith(
      themeMode: AppSettings.fromMap({'themeMode': cached}).themeMode,
    );
    _notify();
  }

  void _onUserChanged(User? user) {
    if (user?.uid == _uid) return;
    _uid = user?.uid;
    _settingsSubscription?.cancel();
    _settingsSubscription = null;
    if (_uid == null) return;

    _settingsSubscription = _firestore.watchSettings(_uid!).listen(
          (settings) {
        _settings = settings;
        _cache.writeString(_themeKey, settings.themeMode.name);
        _notify();
      },
      onError: (Object _) {
        // Sem acesso às preferências: continua com as atuais.
      },
    );
  }

  Future<void> setThemeMode(ThemeMode mode) =>
      _update(_settings.copyWith(themeMode: mode));

  Future<void> setShowDailyQuote(bool value) =>
      _update(_settings.copyWith(showDailyQuote: value));

  Future<void> setSortOrder(NoteSortOrder order) =>
      _update(_settings.copyWith(sortOrder: order));

  /// Aplica logo no ecrã e depois grava no Firestore.
  Future<void> _update(AppSettings next) async {
    _settings = next;
    _notify();
    await _cache.writeString(_themeKey, next.themeMode.name);
    final uid = _uid;
    if (uid == null) return;
    try {
      await _firestore.saveSettings(uid, next);
    } on TimeoutException {
      // Offline: fica em fila e sincroniza depois.
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _authSubscription?.cancel();
    _settingsSubscription?.cancel();
    super.dispose();
  }
}