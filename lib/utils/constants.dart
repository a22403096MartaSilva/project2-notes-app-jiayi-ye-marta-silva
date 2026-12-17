/// Valores usados em vários pontos da app, num só sítio.
class AppConstants {
  AppConstants._();

  static const String appTitle = 'Notas de Estudo';

  // ---------- Firestore ----------
  static const String usersCollection = 'users';
  static const String notesCollection = 'notes';
  static const String settingsCollection = 'settings';
  static const String preferencesDoc = 'preferences';

  /// Quantas notas se carregam de cada vez (paginação).
  static const int notesPageSize = 20;
  static const int searchResultsLimit = 20;

  /// Sem internet o Firestore guarda a escrita localmente e a Future só
  /// termina quando o servidor confirmar. Depois deste tempo assumimos
  /// que ficou em fila para sincronizar.
  static const Duration firestoreWriteTimeout = Duration(seconds: 8);

  // ---------- Storage ----------
  static const int maxImagesPerNote = 6;
  static const double imageMaxSize = 1600; // px (lado maior)
  static const int imageQuality = 70; // compressão JPEG 0-100
  static const Duration storageMaxUploadRetry = Duration(seconds: 30);

  // ---------- API ZenQuotes (sem chave) ----------
  static const String zenQuotesBaseUrl = 'https://zenquotes.io/api';
  static const String zenQuotesRandom = '$zenQuotesBaseUrl/random';
  static const String zenQuotesToday = '$zenQuotesBaseUrl/today';
  static const String zenQuotesBatch = '$zenQuotesBaseUrl/quotes';
  static const Duration apiTimeout = Duration(seconds: 10);
  static const Duration quoteBatchCacheTtl = Duration(hours: 24);

  /// A ZenQuotes permite 5 pedidos por 30 segundos por IP.
  static const int apiMaxRequests = 5;
  static const Duration apiRateWindow = Duration(seconds: 30);

  // ---------- Formulários ----------
  static const int titleMaxLength = 80;
  static const int categoryMaxLength = 30;
  static const int contentMaxLength = 20000;
  static const int maxTags = 10;
  static const int tagMaxLength = 20;
  static const int nameMaxLength = 40;
  static const int passwordMinLength = 6;

  // ---------- Citações guardadas como nota ----------
  static const String quotesCategory = 'Citações';
  static const String quoteTag = 'citação';

  // ---------- Layout ----------
  static const double twoColumnBreakpoint = 600;
  static const double threeColumnBreakpoint = 900;
}