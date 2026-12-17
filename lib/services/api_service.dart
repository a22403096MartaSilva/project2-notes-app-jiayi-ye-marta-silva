import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../models/quote.dart';
import '../utils/constants.dart';
import 'cache_service.dart';

/// Erro da API de citações com mensagem já pronta para o utilizador.
class QuoteException implements Exception {
  final String message;
  const QuoteException(this.message);

  @override
  String toString() => 'QuoteException: $message';
}

/// Integração com a API pública ZenQuotes (https://zenquotes.io).
///
/// Endpoints usados:
///   GET /api/today   -> citação do dia (cache até mudar o dia)
///   GET /api/random  -> citação aleatória
///   GET /api/quotes  -> lote de 50 citações (cache 24 h, pesquisa local)
///
/// Limite da API: 5 pedidos / 30 s. A app controla isso do seu lado e,
/// quando a API falha, usa as respostas guardadas em cache.
class ApiService {
  ApiService({http.Client? client, CacheService? cache})
      : _client = client ?? http.Client(),
        _cache = cache ?? CacheService();

  final http.Client _client;
  final CacheService _cache;
  final List<DateTime> _recentRequests = [];
  final Random _random = Random();

  static const _todayKey = 'zenquotes_today';
  static const _batchKey = 'zenquotes_batch';

  // ---------------- Endpoint 1: citação do dia ----------------

  Future<Quote> getTodayQuote({bool forceRefresh = false}) async {
    final cached = await _cache.readJson(_todayKey);
    final cachedQuote = _quoteFromCache(cached);

    if (!forceRefresh && cached != null && cachedQuote != null &&
        _isSameDay(cached.savedAt, DateTime.now())) {
      return cachedQuote;
    }

    try {
      final quotes = await _getQuotes(AppConstants.zenQuotesToday);
      await _cache.writeJson(_todayKey, quotes.first.toJson());
      return quotes.first;
    } on QuoteException {
      // Sem rede ou limite atingido: mostra a última citação guardada.
      if (cachedQuote != null) return cachedQuote;
      rethrow;
    }
  }

  // ---------------- Endpoint 2: citação aleatória ----------------

  Future<Quote> getRandomQuote() async {
    try {
      final quotes = await _getQuotes(AppConstants.zenQuotesRandom);
      return quotes.first;
    } on QuoteException {
      // Plano B: uma citação aleatória do lote guardado em cache.
      final cachedBatch = _quotesFromCache(await _cache.readJson(_batchKey));
      if (cachedBatch.isNotEmpty) {
        return cachedBatch[_random.nextInt(cachedBatch.length)];
      }
      rethrow;
    }
  }

  // ---------------- Endpoint 3: lote de citações ----------------

  Future<List<Quote>> getQuoteBatch({bool forceRefresh = false}) async {
    final cached = await _cache.readJson(_batchKey);
    final cachedQuotes = _quotesFromCache(cached);

    if (!forceRefresh && cached != null && cachedQuotes.isNotEmpty &&
        !cached.isOlderThan(AppConstants.quoteBatchCacheTtl)) {
      return cachedQuotes;
    }

    try {
      final quotes = await _getQuotes(AppConstants.zenQuotesBatch);
      await _cache.writeJson(_batchKey, quotes.map((q) => q.toJson()).toList());
      return quotes;
    } on QuoteException {
      if (cachedQuotes.isNotEmpty) return cachedQuotes;
      rethrow;
    }
  }

  /// Pesquisa local (a versão gratuita da API não tem pesquisa).
  Future<List<Quote>> searchQuotes(String query) async {
    final quotes = await getQuoteBatch();
    return quotes.where((quote) => quote.matches(query)).toList();
  }

  Future<void> clearCache() async {
    await _cache.remove(_todayKey);
    await _cache.remove(_batchKey);
  }

  // ---------------- Pedido HTTP comum ----------------

  Future<List<Quote>> _getQuotes(String url) async {
    _checkRateLimit();

    final http.Response response;
    try {
      response = await _client
          .get(Uri.parse(url))
          .timeout(AppConstants.apiTimeout);
    } on SocketException {
      throw const QuoteException('Sem ligação à internet.');
    } on TimeoutException {
      throw const QuoteException(
          'O serviço de citações demorou demasiado a responder.');
    } on http.ClientException {
      throw const QuoteException(
          'Não foi possível contactar o serviço de citações.');
    }

    if (response.statusCode == 429) {
      throw const QuoteException('Demasiados pedidos. Tenta daqui a 30 segundos.');
    }
    if (response.statusCode != 200) {
      throw QuoteException(
          'O serviço de citações respondeu com erro (${response.statusCode}).');
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const QuoteException('Resposta inválida do serviço de citações.');
    }
    if (decoded is! List) {
      throw const QuoteException('Resposta inválida do serviço de citações.');
    }

    final quotes = decoded
        .whereType<Map>()
        .map((item) => Quote.fromZenQuotes(Map<String, dynamic>.from(item)))
        .where((quote) => quote.text.isNotEmpty)
        .toList();

    // Quando se excede o limite, a ZenQuotes responde 200 com uma
    // "citação" falsa assinada por zenquotes.io.
    if (quotes.any((q) => q.author.toLowerCase().contains('zenquotes'))) {
      throw const QuoteException('Demasiados pedidos. Tenta daqui a 30 segundos.');
    }
    if (quotes.isEmpty) {
      throw const QuoteException('O serviço de citações não devolveu resultados.');
    }
    return quotes;
  }

  /// Controlo do lado da app: no máximo 5 pedidos em 30 segundos.
  void _checkRateLimit() {
    final now = DateTime.now();
    _recentRequests.removeWhere(
            (time) => now.difference(time) > AppConstants.apiRateWindow);
    if (_recentRequests.length >= AppConstants.apiMaxRequests) {
      final wait = AppConstants.apiRateWindow -
          now.difference(_recentRequests.first);
      throw QuoteException(
          'Muitos pedidos seguidos. Tenta daqui a ${wait.inSeconds + 1} segundos.');
    }
    _recentRequests.add(now);
  }

  Quote? _quoteFromCache(CachedValue? cached) {
    final data = cached?.data;
    if (data is! Map) return null;
    final quote = Quote.fromZenQuotes(Map<String, dynamic>.from(data));
    return quote.text.isEmpty ? null : quote;
  }

  List<Quote> _quotesFromCache(CachedValue? cached) {
    final data = cached?.data;
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((item) => Quote.fromZenQuotes(Map<String, dynamic>.from(item)))
        .where((quote) => quote.text.isNotEmpty)
        .toList();
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  void dispose() => _client.close();
}