import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_settings.dart';
import '../models/note.dart';
import '../models/user_model.dart';
import '../utils/constants.dart';

/// Acesso ao Cloud Firestore. Todos os dados ficam isolados por utilizador:
///
/// users/{uid}                         -> perfil
/// users/{uid}/notes/{noteId}          -> notas
/// users/{uid}/settings/preferences    -> preferências
class FirestoreService {
  FirestoreService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _db.collection(AppConstants.usersCollection).doc(uid);

  CollectionReference<Map<String, dynamic>> _notes(String uid) =>
      _userDoc(uid).collection(AppConstants.notesCollection);

  DocumentReference<Map<String, dynamic>> _settingsDoc(String uid) => _userDoc(uid)
      .collection(AppConstants.settingsCollection)
      .doc(AppConstants.preferencesDoc);

  // ======================= Perfil =======================

  Stream<UserProfile?> watchProfile(String uid) {
    return _userDoc(uid)
        .snapshots()
        .map((doc) => doc.exists ? UserProfile.fromFirestore(doc) : null);
  }

  /// Chamado em cada login. TRANSAÇÃO: lê o perfil e, na mesma operação
  /// atómica, cria-o (primeiro login) ou atualiza o último login e
  /// incrementa o contador de logins.
  Future<void> ensureProfile(User user) {
    final ref = _userDoc(user.uid);
    final providers = user.providerData.map((p) => p.providerId).toList();

    return _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(ref);
      if (!snapshot.exists) {
        transaction.set(ref, {
          'displayName': user.displayName ?? '',
          'email': user.email ?? '',
          'photoUrl': user.photoURL,
          'providers': providers,
          'noteCount': 0,
          'loginCount': 1,
          'createdAt': FieldValue.serverTimestamp(),
          'lastLoginAt': FieldValue.serverTimestamp(),
        });
        // Preferências por defeito no primeiro login.
        transaction.set(_settingsDoc(user.uid), const AppSettings().toMap());
      } else {
        final current = snapshot.data() ?? const <String, dynamic>{};
        final count = current['loginCount'];
        transaction.update(ref, {
          'providers': providers,
          'email': user.email ?? current['email'] ?? '',
          'loginCount': (count is num ? count.toInt() : 0) + 1,
          'lastLoginAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }

  Future<void> updateProfile(String uid, Map<String, dynamic> data) {
    return _userDoc(uid).set(data, SetOptions(merge: true));
  }

  // ======================= Notas =======================

  /// ID novo, gerado no telemóvel, para poder enviar imagens para
  /// users/{uid}/notes/{noteId}/ antes de a nota existir.
  String newNoteId(String uid) => _notes(uid).doc().id;

  /// Notas em tempo real, com paginação por `limit`.
  /// - Sem etiqueta: orderBy(data ou título) + limit.
  /// - Com etiqueta: where(tags arrayContains) + limit, ordenado no
  ///   telemóvel (evita ter de criar um índice composto no Firebase).
  Stream<List<Note>> watchNotes(
      String uid, {
        required int limit,
        NoteSortOrder sortOrder = NoteSortOrder.recent,
        String? tag,
      }) {
    Query<Map<String, dynamic>> query = _notes(uid);

    if (tag != null) {
      query = query.where('tags', arrayContains: tag).limit(limit);
      return query.snapshots().map((snapshot) {
        final notes = snapshot.docs.map(Note.fromFirestore).toList();
        _sortLocally(notes, sortOrder);
        return notes;
      });
    }

    query = sortOrder == NoteSortOrder.title
        ? query.orderBy('titleLower')
        : query.orderBy('updatedAt', descending: true);

    return query
        .limit(limit)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(Note.fromFirestore).toList());
  }

  void _sortLocally(List<Note> notes, NoteSortOrder sortOrder) {
    if (sortOrder == NoteSortOrder.title) {
      notes.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    } else {
      // Notas ainda sem data do servidor (acabadas de criar) ficam no topo.
      final pending = DateTime(9999);
      notes.sort((a, b) =>
          (b.updatedAt ?? pending).compareTo(a.updatedAt ?? pending));
    }
  }

  Stream<Note?> watchNote(String uid, String noteId) {
    return _notes(uid)
        .doc(noteId)
        .snapshots()
        .map((doc) => doc.exists ? Note.fromFirestore(doc) : null);
  }

  /// Pesquisa por início do título (ex.: "mat" encontra "Matemática").
  Future<List<Note>> searchNotes(String uid, String query) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    final snapshot = await _notes(uid)
        .orderBy('titleLower')
        .startAt([q])
        .endAt(['$q\uf8ff'])
        .limit(AppConstants.searchResultsLimit)
        .get();
    return snapshot.docs.map(Note.fromFirestore).toList();
  }

  /// Todas as notas (usado na limpeza de imagens órfãs).
  Future<List<Note>> getAllNotes(String uid) async {
    final snapshot = await _notes(uid).get();
    return snapshot.docs.map(Note.fromFirestore).toList();
  }

  /// BATCH: cria a nota e incrementa o contador do perfil numa só escrita.
  Future<void> addNote(String uid, Note note) {
    final batch = _db.batch()
      ..set(_notes(uid).doc(note.id), {
        ...note.toFirestore(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      })
      ..set(
        _userDoc(uid),
        {'noteCount': FieldValue.increment(1)},
        SetOptions(merge: true),
      );
    return batch.commit().timeout(AppConstants.firestoreWriteTimeout);
  }

  Future<void> updateNote(String uid, Note note) {
    return _notes(uid)
        .doc(note.id)
        .update({
      ...note.toFirestore(),
      'updatedAt': FieldValue.serverTimestamp(),
    })
        .timeout(AppConstants.firestoreWriteTimeout);
  }

  /// BATCH: apaga a nota e decrementa o contador do perfil.
  Future<void> deleteNote(String uid, String noteId) {
    final batch = _db.batch()
      ..delete(_notes(uid).doc(noteId))
      ..set(
        _userDoc(uid),
        {'noteCount': FieldValue.increment(-1)},
        SetOptions(merge: true),
      );
    return batch.commit().timeout(AppConstants.firestoreWriteTimeout);
  }

  /// TRANSAÇÃO: lê o estado atual e inverte o bloqueio, garantindo que
  /// dois aparelhos não deixam a nota num estado inconsistente.
  /// Devolve o novo valor de `locked`.
  Future<bool> toggleNoteLock(String uid, String noteId) {
    final ref = _notes(uid).doc(noteId);
    return _db.runTransaction<bool>((transaction) async {
      final snapshot = await transaction.get(ref);
      if (!snapshot.exists) {
        throw FirebaseException(plugin: 'cloud_firestore', code: 'not-found');
      }
      final newValue = snapshot.data()?['locked'] != true;
      transaction.update(ref, {
        'locked': newValue,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return newValue;
    });
  }

  // ======================= Preferências =======================

  Stream<AppSettings> watchSettings(String uid) {
    return _settingsDoc(uid)
        .snapshots()
        .map((doc) => AppSettings.fromMap(doc.data()));
  }

  Future<void> saveSettings(String uid, AppSettings settings) {
    return _settingsDoc(uid)
        .set(settings.toMap(), SetOptions(merge: true))
        .timeout(AppConstants.firestoreWriteTimeout);
  }
}