import 'package:firebase_auth/firebase_auth.dart';

/// Operação que precisa de um utilizador com sessão iniciada.
class NotSignedInException implements Exception {
  const NotSignedInException();

  @override
  String toString() => 'NotSignedInException';
}

/// Acesso ao Firebase Authentication. Sem código de interface.
class AuthService {
  AuthService({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance {
    // Emails de verificação e de recuperação em português.
    _auth.setLanguageCode('pt');
  }

  final FirebaseAuth _auth;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  /// Cria a conta, guarda o nome e envia o email de verificação.
  Future<UserCredential> signUpWithEmail({
    required String name,
    required String email,
    required String password,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    final user = credential.user;
    if (user != null) {
      await user.updateDisplayName(name);
      await user.sendEmailVerification();
      await user.reload();
    }
    return credential;
  }

  Future<UserCredential> signInWithEmail(String email, String password) {
    return _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  /// Login com Google através do Firebase Auth (abre o ecrã de contas Google).
  /// Requer o fornecedor Google ativo e o SHA-1 registado no Firebase.
  Future<UserCredential> signInWithGoogle() {
    final provider = GoogleAuthProvider()..addScope('email');
    return _auth.signInWithProvider(provider);
  }

  Future<void> sendPasswordReset(String email) {
    return _auth.sendPasswordResetEmail(email: email);
  }

  Future<void> sendEmailVerification() async {
    await _auth.currentUser?.sendEmailVerification();
  }

  /// Volta a ler o utilizador do servidor (ex.: depois de confirmar o email).
  Future<User?> reloadUser() async {
    await _auth.currentUser?.reload();
    return _auth.currentUser;
  }

  Future<void> updateDisplayName(String name) async {
    await _auth.currentUser?.updateDisplayName(name);
  }

  Future<void> updatePhotoUrl(String? url) async {
    await _auth.currentUser?.updatePhotoURL(url);
  }

  /// Confirma a palavra-passe da conta (alternativa à biometria).
  Future<void> reauthenticateWithPassword(String password) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) throw const NotSignedInException();
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: email, password: password),
    );
  }

  Future<void> signOut() => _auth.signOut();
}