import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/user_model.dart';
import '../repositories/auth_repository.dart';

/// Estado de autenticação da app inteira.
/// Os erros são propagados para os ecrãs mostrarem a mensagem certa.
class AuthProvider extends ChangeNotifier {
  AuthProvider({AuthRepository? repository})
      : _repository = repository ?? AuthRepository() {
    _user = _repository.currentUser;
    _subscription = _repository.authStateChanges.listen((user) {
      _user = user;
      notifyListeners();
    });
  }

  final AuthRepository _repository;
  StreamSubscription<User?>? _subscription;

  User? _user;
  bool _isLoading = false;
  double? _avatarUploadProgress;

  User? get user => _user;
  String? get uid => _user?.uid;
  bool get isSignedIn => _user != null;
  bool get isLoading => _isLoading;
  double? get avatarUploadProgress => _avatarUploadProgress;

  /// Usado pelo AuthGate (StreamBuilder) para decidir o ecrã inicial.
  Stream<User?> get authStateChanges => _repository.authStateChanges;

  bool get hasPasswordProvider =>
      _user?.providerData.any((p) => p.providerId == 'password') ?? false;

  /// Contas de email ainda não confirmadas (o Google já vem verificado).
  bool get needsEmailVerification =>
      _user != null && hasPasswordProvider && !_user!.emailVerified;

  List<String> get providerIds =>
      _user?.providerData.map((p) => p.providerId).toList() ?? const [];

  Stream<UserProfile?> watchProfile() {
    final uid = this.uid;
    if (uid == null) return Stream.value(null);
    return _repository.watchProfile(uid);
  }

  Future<void> signIn(String email, String password) =>
      _run(() => _repository.signIn(email.trim(), password));

  Future<void> signUp(String name, String email, String password) =>
      _run(() => _repository.signUp(name.trim(), email.trim(), password));

  Future<void> signInWithGoogle() => _run(_repository.signInWithGoogle);

  Future<void> sendPasswordReset(String email) =>
      _run(() => _repository.sendPasswordReset(email.trim()));

  Future<void> resendVerificationEmail() =>
      _run(_repository.sendEmailVerification);

  /// Volta a ler o utilizador (ex.: depois de clicar no link do email).
  Future<void> refreshUser() async {
    await _run(() async {
      _user = await _repository.reloadUser();
    });
  }

  Future<void> updateDisplayName(String name) async {
    await _run(() async {
      await _repository.updateDisplayName(name.trim());
      _user = await _repository.reloadUser();
    });
  }

  Future<void> uploadAvatar(File file) async {
    _avatarUploadProgress = 0;
    notifyListeners();
    try {
      await _repository.uploadAvatar(file, onProgress: (progress) {
        _avatarUploadProgress = progress;
        notifyListeners();
      });
      _user = await _repository.reloadUser();
    } finally {
      _avatarUploadProgress = null;
      notifyListeners();
    }
  }

  Future<void> removeAvatar() async {
    await _run(() async {
      await _repository.removeAvatar();
      _user = await _repository.reloadUser();
    });
  }

  /// Alternativa à biometria: confirma a palavra-passe da conta.
  Future<void> verifyPassword(String password) =>
      _run(() => _repository.reauthenticate(password));

  Future<void> signOut() => _run(_repository.signOut);

  Future<void> _run(Future<void> Function() action) async {
    _isLoading = true;
    notifyListeners();
    try {
      await action();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}