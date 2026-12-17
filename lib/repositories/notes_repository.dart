import 'dart:async';
import 'dart:io';

import '../models/app_settings.dart';
import '../models/note.dart';
import '../models/quote.dart';
import '../services/firestore_service.dart';
import '../services/storage_service.dart';
import '../utils/constants.dart';

/// Junta o Firestore (dados da nota) e o Storage (imagens da nota).
/// Garante que não ficam ficheiros "órfãos" no Storage.
class NotesRepository {
  NotesRepository({FirestoreService? firestore, StorageService? storage})
      : _firestore = firestore ?? FirestoreService(),
        _storage = storage ?? StorageService();

  final FirestoreService _firestore;
  final StorageService _storage;

  String newNoteId(String uid) => _firestore.newNoteId(uid);

  Stream<List<Note>> watchNotes(
      String uid, {
        required int limit,
        required NoteSortOrder sortOrder,
        String? tag,
      }) =>
      _firestore.watchNotes(uid, limit: limit, sortOrder: sortOrder, tag: tag);

  Stream<Note?> watchNote(String uid, String noteId) =>
      _firestore.watchNote(uid, noteId);

  Future<List<Note>> searchNotes(String uid, String query) =>
      _firestore.searchNotes(uid, query);

  Future<bool> toggleLock(String uid, String noteId) =>
      _firestore.toggleNoteLock(uid, noteId);

  /// Guarda uma nota nova ou editada:
  /// 1. envia as imagens novas para o Storage (com progresso);
  /// 2. grava a nota no Firestore com os URLs;
  /// 3. apaga do Storage as imagens que o utilizador removeu.
  /// Se o passo 2 falhar, as imagens acabadas de enviar são apagadas.
  Future<void> saveNote({
    required String uid,
    required Note note,
    required bool isNew,
    List<File> newImages = const [],
    List<String> removedImageUrls = const [],
    void Function(double progress)? onProgress,
  }) async {
    final uploadedUrls = <String>[];

    try {
      for (var i = 0; i < newImages.length; i++) {
        final url = await _storage.uploadImage(
          StorageService.newNoteImagePath(uid, note.id, i),
          newImages[i],
          onProgress: (p) => onProgress?.call((i + p) / newImages.length),
        );
        uploadedUrls.add(url);
      }

      final finalNote = note.copyWith(
        imageUrls: [...note.imageUrls, ...uploadedUrls],
      );

      if (isNew) {
        await _firestore.addNote(uid, finalNote);
      } else {
        await _firestore.updateNote(uid, finalNote);
      }
    } on TimeoutException {
      // A nota ficou na fila offline do Firestore: as imagens são válidas.
      await _deleteQuietly(removedImageUrls);
      rethrow;
    } catch (_) {
      // Falhou: limpa as imagens enviadas para não ficarem órfãs.
      await _deleteQuietly(uploadedUrls);
      rethrow;
    }

    await _deleteQuietly(removedImageUrls);
  }

  /// Apaga a nota (batch) e depois a pasta de imagens dela.
  Future<void> deleteNote(String uid, Note note) async {
    try {
      await _firestore.deleteNote(uid, note.id);
    } on TimeoutException {
      // Apagada localmente; as imagens são limpas quando houver rede
      // (ou pela limpeza de órfãos nas Definições).
      unawaited(_deleteFolderQuietly(uid, note.id));
      rethrow;
    }
    await _deleteFolderQuietly(uid, note.id);
  }

  /// Guarda uma citação da API como nota rápida.
  Future<void> saveQuoteAsNote(String uid, Quote quote) {
    final note = Note(
      id: newNoteId(uid),
      title: 'Citação — ${quote.author}',
      content: quote.markdown,
      category: AppConstants.quotesCategory,
      tags: const [AppConstants.quoteTag],
    );
    return _firestore.addNote(uid, note);
  }

  /// Procura ficheiros no Storage que já não pertencem a nenhuma nota
  /// (ex.: falhas de rede a meio) e apaga-os. Devolve quantos apagou.
  Future<int> cleanupOrphanedImages(String uid) async {
    final notes = await _firestore.getAllNotes(uid);
    final referenced = <String>{};
    for (final note in notes) {
      for (final url in note.imageUrls) {
        try {
          referenced.add(_storage.pathFromUrl(url));
        } catch (_) {
          // URL inválido: ignora.
        }
      }
    }

    final files = await _storage.listNoteImageRefs(uid);
    var deleted = 0;
    for (final file in files) {
      if (!referenced.contains(file.fullPath)) {
        await _storage.deleteImage(file.fullPath);
        deleted++;
      }
    }
    return deleted;
  }

  Future<int> countUserImages(String uid) async =>
      (await _storage.listNoteImageRefs(uid)).length;

  Future<void> _deleteQuietly(List<String> urls) async {
    for (final url in urls) {
      try {
        await _storage.deleteImageByUrl(url);
      } catch (_) {
        // Fica para a limpeza de órfãos.
      }
    }
  }

  Future<void> _deleteFolderQuietly(String uid, String noteId) async {
    try {
      await _storage.deleteFolder(StorageService.noteFolder(uid, noteId));
    } catch (_) {
      // Fica para a limpeza de órfãos.
    }
  }
}