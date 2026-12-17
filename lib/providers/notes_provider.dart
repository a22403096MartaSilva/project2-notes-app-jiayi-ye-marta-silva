import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/app_settings.dart';
import '../models/note.dart';
import '../models/quote.dart';
import '../repositories/notes_repository.dart';
import '../services/auth_service.dart';
import '../services/native_service.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';

/// "DataProvider" da app: notas do utilizador, filtros, paginação,
/// pesquisa, envio de imagens e desbloqueio biométrico.
class NotesProvider extends ChangeNotifier {
  NotesProvider({
    NotesRepository? repository,
    AuthService? authService,
    NativeService? nativeService,
  })  : _repository = repository ?? NotesRepository(),
        _native = nativeService ?? NativeService() {
    final auth = authService ?? AuthService();
    _uid = auth.currentUser?.uid;
    _authSubscription = auth.authStateChanges.listen(_onUserChanged);
  }

  final NotesRepository _repository;
  final NativeService _native;
  StreamSubscription<User?>? _authSubscription;
  String? _uid;
  bool _disposed = false;

  // ---------- Lista (stream em tempo real) ----------
  int _limit = AppConstants.notesPageSize;
  String? _selectedTag;
  NoteSortOrder _sortOrder = NoteSortOrder.recent;
  Stream<List<Note>>? _notesStream;
  List<String> _knownTags = const [];

  // ---------- Pesquisa no servidor ----------
  String _searchQuery = '';
  Timer? _debounce;
  List<Note>? _searchResults;
  bool _isSearching = false;
  String? _searchError;

  // ---------- Envio de imagens ----------
  double? _uploadProgress;

  String? get selectedTag => _selectedTag;
  NoteSortOrder get sortOrder => _sortOrder;
  List<String> get knownTags => _knownTags;
  String get searchQuery => _searchQuery;
  bool get isSearchActive => _searchQuery.trim().isNotEmpty;
  List<Note>? get searchResults => _searchResults;
  bool get isSearching => _isSearching;
  String? get searchError => _searchError;
  double? get uploadProgress => _uploadProgress;

  String get _requireUid {
    final uid = _uid;
    if (uid == null) throw const NotSignedInException();
    return uid;
  }

  void _onUserChanged(User? user) {
    if (user?.uid == _uid) return;
    _uid = user?.uid;
    // Outro utilizador: começa do zero.
    _limit = AppConstants.notesPageSize;
    _selectedTag = null;
    _knownTags = const [];
    _notesStream = null;
    _searchQuery = '';
    _searchResults = null;
    _searchError = null;
    notifyListeners();
  }

  /// Stream atual. Só é recriado quando mudam os filtros ou a página,
  /// para o StreamBuilder não voltar a subscrever a cada rebuild.
  Stream<List<Note>> get notesStream {
    final uid = _uid;
    // Durante o logout o ecrã ainda pode reconstruir uma última vez.
    if (uid == null) return Stream.value(const <Note>[]);
    return _notesStream ??= _repository.watchNotes(
      uid,
      limit: _limit,
      sortOrder: _sortOrder,
      tag: _selectedTag,
    );
  }

  Stream<Note?> watchNote(String noteId) =>
      _repository.watchNote(_requireUid, noteId);

  /// Há mais notas para carregar se a página veio cheia.
  bool hasMore(int loadedCount) => loadedCount >= _limit;

  void loadMore() {
    _limit += AppConstants.notesPageSize;
    _notesStream = null;
    notifyListeners();
  }

  void retry() {
    _notesStream = null;
    notifyListeners();
  }

  void selectTag(String? tag) {
    if (tag == _selectedTag) return;
    _selectedTag = tag;
    _limit = AppConstants.notesPageSize;
    _notesStream = null;
    notifyListeners();
  }

  /// Chamado pelo ProxyProvider quando as Definições mudam. Isto acontece
  /// durante um build, por isso a notificação é adiada para depois dele.
  void setSortOrder(NoteSortOrder order) {
    if (order == _sortOrder) return;
    _sortOrder = order;
    _notesStream = null;
    Future.microtask(() {
      if (!_disposed) notifyListeners();
    });
  }

  /// Guarda as etiquetas vistas na lista sem filtro. É chamado durante o
  /// build, por isso só notifica (depois do build) se a lista mudou.
  void rememberTags(List<Note> notes) {
    final tags = notes.expand((note) => note.tags).toSet().toList()..sort();
    if (listEquals(tags, _knownTags)) return;
    _knownTags = tags;
    Future.microtask(() {
      if (!_disposed) notifyListeners();
    });
  }

  // ---------- Pesquisa ----------

  /// Pesquisa no Firestore pelo início do título, com debounce de 400 ms.
  void setSearchQuery(String query) {
    _searchQuery = query;
    _debounce?.cancel();
    if (query.trim().isEmpty) {
      _searchResults = null;
      _searchError = null;
      _isSearching = false;
      notifyListeners();
      return;
    }
    _isSearching = true;
    notifyListeners();
    _debounce = Timer(const Duration(milliseconds: 400), () => _runSearch(query));
  }

  Future<void> _runSearch(String query) async {
    try {
      final results = await _repository.searchNotes(_requireUid, query);
      if (query != _searchQuery) return; // chegou uma pesquisa mais recente
      _searchResults = results;
      _searchError = null;
    } catch (error) {
      if (query != _searchQuery) return;
      _searchResults = const [];
      _searchError = friendlyErrorMessage(error);
    }
    _isSearching = false;
    notifyListeners();
  }

  // ---------- CRUD ----------

  String newNoteId() => _repository.newNoteId(_requireUid);

  Future<void> saveNote({
    required Note note,
    required bool isNew,
    List<File> newImages = const [],
    List<String> removedImageUrls = const [],
  }) async {
    _uploadProgress = newImages.isEmpty ? null : 0;
    notifyListeners();
    try {
      await _repository.saveNote(
        uid: _requireUid,
        note: note,
        isNew: isNew,
        newImages: newImages,
        removedImageUrls: removedImageUrls,
        onProgress: (progress) {
          _uploadProgress = progress;
          notifyListeners();
        },
      );
    } finally {
      _uploadProgress = null;
      notifyListeners();
    }
  }

  Future<void> deleteNote(Note note) => _repository.deleteNote(_requireUid, note);

  /// Inverte o bloqueio da nota (transação). Devolve o novo estado.
  Future<bool> toggleLock(String noteId) =>
      _repository.toggleLock(_requireUid, noteId);

  Future<void> saveQuoteAsNote(Quote quote) =>
      _repository.saveQuoteAsNote(_requireUid, quote);

  Future<int> cleanupOrphanedImages() =>
      _repository.cleanupOrphanedImages(_requireUid);

  Future<int> countUserImages() => _repository.countUserImages(_requireUid);

  // ---------- Funcionalidades nativas ----------

  Future<File?> takePhoto() => _native.takePhoto();

  Future<List<File>> pickImages() => _native.pickMultipleFromGallery();

  Future<File?> pickSingleImage() => _native.pickFromGallery();

  /// Biometria (com PIN do telemóvel como alternativa).
  Future<bool> authenticateForLockedNote() => _native.authenticate(
    'Confirma a tua identidade para abrir a nota protegida',
  );

  @override
  void dispose() {
    _disposed = true;
    _authSubscription?.cancel();
    _debounce?.cancel();
    super.dispose();
  }
}