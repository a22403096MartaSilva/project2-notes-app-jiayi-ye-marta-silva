import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Cache local simples (SharedPreferences) para respostas da API
/// e preferências que têm de estar disponíveis antes do login.
class CacheService {
  SharedPreferences? _prefs;

  Future<SharedPreferences> get _instance async =>
      _prefs ??= await SharedPreferences.getInstance();

  /// Guarda JSON com a data em que foi guardado.
  Future<void> writeJson(String key, Object value) async {
    final prefs = await _instance;
    await prefs.setString(
      key,
      jsonEncode({
        'savedAt': DateTime.now().toIso8601String(),
        'data': value,
      }),
    );
  }

  /// Lê JSON guardado. Devolve `null` se não existir ou estiver corrompido.
  Future<CachedValue?> readJson(String key) async {
    final prefs = await _instance;
    final raw = prefs.getString(key);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final savedAt = DateTime.tryParse('${decoded['savedAt']}');
      if (savedAt == null) return null;
      return CachedValue(savedAt: savedAt, data: decoded['data']);
    } on FormatException {
      await prefs.remove(key);
      return null;
    }
  }

  Future<String?> readString(String key) async => (await _instance).getString(key);

  Future<void> writeString(String key, String value) async {
    await (await _instance).setString(key, value);
  }

  Future<void> remove(String key) async {
    await (await _instance).remove(key);
  }
}

class CachedValue {
  final DateTime savedAt;
  final Object? data;

  const CachedValue({required this.savedAt, required this.data});

  bool isOlderThan(Duration age) => DateTime.now().difference(savedAt) > age;
}