import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';

import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/storage_service.dart';

/// Junta o Firebase Auth, o Firestore (perfil) e o Storage (avatar)
/// numa interface única para o AuthProvider.
class AuthRepository {
  AuthRepository({
    AuthService? authService,
    FirestoreService? firestoreService,
    StorageService? storageService,
  })  : _auth = authService ?? AuthService(),
        _firestore = firestoreService ?? FirestoreService(),
        _storage = storageService ?? StorageService();

  final AuthService _auth;
  final FirestoreService _firestore;
  final StorageService _storage;

  Stream<User?> get authStateChanges => _auth.authStateChanges;
  User? get currentUser => _auth.currentUser;

  Stream<UserProfile?> watchProfile(String uid) => _firestore.watchProfile(uid);

  Future<void> signUp(String name, String email, String password) async {
    final credential = await _auth.signUpWithEmail(
      name: name,
      email: email,
      password: password,
    );
    await _syncProfile(credential.user);
  }

  Future<void> signIn(String email, String password) async {
    final credential = await _auth.signInWithEmail(email, password);
    await _syncProfile(credential.user);
  }

  Future<void> signInWithGoogle() async {
    final credential = await _auth.signInWithGoogle();
    await _syncProfile(credential.user);
  }

  Future<void> sendPasswordReset(String email) => _auth.sendPasswordReset(email);
  Future<void> sendEmailVerification() => _auth.sendEmailVerification();
  Future<User?> reloadUser() => _auth.reloadUser();
  Future<void> reauthenticate(String password) =>
      _auth.reauthenticateWithPassword(password);
  Future<void> signOut() => _auth.signOut();

  Future<void> updateDisplayName(String name) async {
    final user = _auth.currentUser;
    if (user == null) return;
    await _auth.updateDisplayName(name);
    await _firestore.updateProfile(user.uid, {'displayName': name});
  }

  /// Envia a foto de perfil e atualiza o Auth e o documento do perfil.
  Future<String> uploadAvatar(File file, {void Function(double)? onProgress}) async {
    final user = _auth.currentUser;
    if (user == null) throw const NotSignedInException();
    final url = await _storage.uploadImage(
      StorageService.avatarPath(user.uid),
      file,
      onProgress: onProgress,
    );
    await _auth.updatePhotoUrl(url);
    await _firestore.updateProfile(user.uid, {'photoUrl': url});
    return url;
  }

  Future<void> removeAvatar() async {
    final user = _auth.currentUser;
    if (user == null) return;
    await _storage.deleteImage(StorageService.avatarPath(user.uid));
    await _auth.updatePhotoUrl(null);
    await _firestore.updateProfile(user.uid, {'photoUrl': null});
  }

  /// Cria/atualiza o perfil no Firestore (transação). Se falhar, o login
  /// continua válido: o perfil é sincronizado no próximo login.
  Future<void> _syncProfile(User? user) async {
    if (user == null) return;
    try {
      await _firestore.ensureProfile(user);
    } catch (_) {
      // Sem impacto para o utilizador.
    }
  }
}