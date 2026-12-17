import 'package:cloud_firestore/cloud_firestore.dart';

/// Perfil guardado no documento users/{uid}.
class UserProfile {
  final String uid;
  final String displayName;
  final String email;
  final String? photoUrl;
  final List<String> providers;
  final int noteCount;
  final int loginCount;
  final DateTime? createdAt;
  final DateTime? lastLoginAt;

  const UserProfile({
    required this.uid,
    required this.displayName,
    required this.email,
    this.photoUrl,
    this.providers = const [],
    this.noteCount = 0,
    this.loginCount = 0,
    this.createdAt,
    this.lastLoginAt,
  });

  factory UserProfile.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};

    int readInt(String key) {
      final value = data[key];
      return value is num ? value.toInt() : 0;
    }

    DateTime? readDate(String key) {
      final value = data[key];
      return value is Timestamp ? value.toDate() : null;
    }

    final providers = data['providers'];
    final photo = data['photoUrl'];
    final noteCount = readInt('noteCount');

    return UserProfile(
      uid: doc.id,
      displayName: data['displayName'] is String ? data['displayName'] as String : '',
      email: data['email'] is String ? data['email'] as String : '',
      photoUrl: photo is String && photo.isNotEmpty ? photo : null,
      providers: providers is List ? providers.whereType<String>().toList() : const [],
      // Nunca mostrar valores negativos se o contador se desalinhar.
      noteCount: noteCount < 0 ? 0 : noteCount,
      loginCount: readInt('loginCount'),
      createdAt: readDate('createdAt'),
      lastLoginAt: readDate('lastLoginAt'),
    );
  }

  /// Nome legÃvel do fornecedor de login do Firebase Auth.
  static String providerLabel(String providerId) {
    switch (providerId) {
      case 'password':
        return 'Email e palavra-passe';
      case 'google.com':
        return 'Google';
      default:
        return providerId;
    }
  }
}