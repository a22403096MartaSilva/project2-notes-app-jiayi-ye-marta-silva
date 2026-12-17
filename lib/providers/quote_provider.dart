import 'package:flutter/foundation.dart';

import '../models/quote.dart';
import '../services/api_service.dart';
import '../utils/helpers.dart';

/// Estado das citações da API ZenQuotes.
class QuoteProvider extends ChangeNotifier {
  QuoteProvider({ApiService? apiService})
      : _api = apiService ?? ApiService();

  final ApiService _api;
  bool _disposed = false;

  // ---------- Cartão do ecrã inicial ----------
  Quote? _featured;
  bool _featuredIsToday = true;
  bool _featuredLoading = false;
  String? _featuredError;

  Quote? get featured => _featured;
  bool get featuredIsToday => _featuredIsToday;
  bool get featuredLoading => _featuredLoading;
  String? get featuredError => _featuredError;

  // ---------- Ecrã "Explorar citações" ----------
  List<Quote> _batch = const [];
  bool _batchLoading = false;
  String? _batchError;
  String _query = '';

  bool get batchLoading => _batchLoading;
  String? get batchError => _batchError;
  String get query => _query;
  bool get hasBatch => _batch.isNotEmpty;

  /// Citações filtradas pela pesquisa local.
  List<Quote> get filteredQuotes =>
      _batch.where((quote) => quote.matches(_query)).toList();

  /// Citação do dia (endpoint /today, em cache até mudar o dia).
  Future<void> loadToday({bool forceRefresh = false}) =>
      _loadFeatured(() => _api.getTodayQuote(forceRefresh: forceRefresh), true);

  /// Outra citação (endpoint /random).
  Future<void> loadRandom() => _loadFeatured(_api.getRandomQuote, false);

  Future<void> _loadFeatured(Future<Quote> Function() load, bool isToday) async {
    if (_featuredLoading) return;
    _featuredLoading = true;
    _featuredError = null;
    _notify();
    try {
      _featured = await load();
      _featuredIsToday = isToday;
    } catch (error) {
      _featuredError = friendlyErrorMessage(error);
    } finally {
      _featuredLoading = false;
      _notify();
    }
  }

  /// Lote de 50 citações (endpoint /quotes, em cache 24 h).
  Future<void> loadBatch({bool forceRefresh = false}) async {
    if (_batchLoading) return;
    _batchLoading = true;
    _batchError = null;
    _notify();
    try {
      _batch = await _api.getQuoteBatch(forceRefresh: forceRefresh);
    } catch (error) {
      _batchError = friendlyErrorMessage(error);
    } finally {
      _batchLoading = false;
      _notify();
    }
  }

  void setQuery(String value) {
    _query = value;
    _notify();
  }

  /// Citação para inserir numa nota. Lança [QuoteException] se falhar.
  Future<Quote> fetchQuoteForNote() => _api.getRandomQuote();

  Future<void> clearCache() async {
    await _api.clearCache();
    _batch = const [];
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _api.dispose();
    super.dispose();
  }
}