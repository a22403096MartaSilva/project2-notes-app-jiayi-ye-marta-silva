import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';

import '../utils/constants.dart';

/// Acesso ao Firebase Storage. Os ficheiros ficam por utilizador:
///
/// users/{uid}/profile/avatar.jpg
/// users/{uid}/notes/{noteId}/{timestamp}.jpg
class StorageService {
  StorageService({FirebaseStorage? storage})
      : _storage = storage ?? FirebaseStorage.instance {
    // Por defeito o SDK tenta enviar durante 10 minutos sem internet.
    _storage.setMaxUploadRetryTime(AppConstants.storageMaxUploadRetry);
  }

  final FirebaseStorage _storage;

  static String avatarPath(String uid) => 'users/$uid/profile/avatar.jpg';

  static String noteFolder(String uid, String noteId) =>
      'users/$uid/notes/$noteId';

  static String newNoteImagePath(String uid, String noteId, int index) =>
      '${noteFolder(uid, noteId)}/${DateTime.now().millisecondsSinceEpoch}_$index.jpg';

  /// Envia um ficheiro e devolve o URL de download.
  /// [onProgress] recebe valores entre 0 e 1.
  Future<String> uploadImage(
      String path,
      File file, {
        void Function(double progress)? onProgress,
      }) async {
    final ref = _storage.ref(path);
    final task = ref.putFile(file, SettableMetadata(contentType: _contentType(file.path)));

    final subscription = task.snapshotEvents.listen((snapshot) {
      if (snapshot.totalBytes > 0) {
        onProgress?.call(snapshot.bytesTransferred / snapshot.totalBytes);
      }
    });

    try {
      await task;
    } finally {
      await subscription.cancel();
    }
    onProgress?.call(1);
    return ref.getDownloadURL();
  }

  /// Apaga um ficheiro pelo caminho. Ignora se já não existir.
  Future<void> deleteImage(String path) async {
    try {
      await _storage.ref(path).delete();
    } on FirebaseException catch (error) {
      if (error.code != 'object-not-found') rethrow;
    }
  }

  /// Apaga um ficheiro a partir do URL de download.
  Future<void> deleteImageByUrl(String url) => deleteImage(pathFromUrl(url));

  /// Converte um URL de download no caminho dentro do bucket (sem rede).
  String pathFromUrl(String url) => _storage.refFromURL(url).fullPath;

  /// Apaga uma pasta inteira (o Storage não tem "pastas", apaga cada ficheiro).
  Future<void> deleteFolder(String path) async {
    final result = await _storage.ref(path).listAll();
    for (final item in result.items) {
      await deleteImage(item.fullPath);
    }
    for (final prefix in result.prefixes) {
      await deleteFolder(prefix.fullPath);
    }
  }

  /// Todos os ficheiros de imagens de notas do utilizador.
  Future<List<Reference>> listNoteImageRefs(String uid) async {
    final notesRoot = await _storage.ref('users/$uid/notes').listAll();
    final refs = <Reference>[...notesRoot.items];
    for (final folder in notesRoot.prefixes) {
      final files = await folder.listAll();
      refs.addAll(files.items);
    }
    return refs;
  }

  /// URLs de todas as imagens de notas do utilizador.
  Future<List<String>> getUserImages(String uid) async {
    final refs = await listNoteImageRefs(uid);
    return Future.wait(refs.map((ref) => ref.getDownloadURL()));
  }

  String _contentType(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.heic')) return 'image/heic';
    return 'image/jpeg';
  }
}