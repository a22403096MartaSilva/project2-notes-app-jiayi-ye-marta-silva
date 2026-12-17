import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/native_service.dart';

/// 16/12/2026 15:30
String formatDateTime(DateTime date) {
  final local = date.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(local.day)}/${two(local.month)}/${local.year} '
      '${two(local.hour)}:${two(local.minute)}';
}

/// 16/12/2026
String formatDate(DateTime date) {
  final local = date.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(local.day)}/${two(local.month)}/${local.year}';
}

/// Iniciais para o avatar quando não há foto: "Jiayi Ye" -> "JY".
String initialsOf(String? name) {
  final parts = (name ?? '').trim().split(RegExp(r'\s+'))
    ..removeWhere((part) => part.isEmpty);
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first[0].toUpperCase();
  return (parts.first[0] + parts.last[0]).toUpperCase();
}

/// Converte qualquer erro numa mensagem em português para o utilizador.
String friendlyErrorMessage(Object error) {
  if (error is QuoteException) return error.message;
  if (error is BiometricException) return error.message;
  if (error is NotSignedInException) {
    return 'A tua sessão terminou. Entra novamente.';
  }

  if (error is TimeoutException) {
    return 'Sem ligação ao servidor. A alteração ficou guardada no '
        'telemóvel e será sincronizada quando voltares a ter internet.';
  }

  if (error is FirebaseAuthException) return _authMessage(error.code);

  if (error is FirebaseException) {
    switch (error.code) {
      case 'permission-denied':
      case 'unauthorized':
        return 'Não tens permissão para fazer esta operação.';
      case 'unavailable':
      case 'deadline-exceeded':
      case 'retry-limit-exceeded':
        return 'O servidor não está disponível. Verifica a tua ligação à internet.';
      case 'not-found':
      case 'object-not-found':
        return 'O elemento já não existe.';
      case 'resource-exhausted':
      case 'quota-exceeded':
        return 'Limite de utilização atingido. Tenta mais tarde.';
      case 'unauthenticated':
        return 'A tua sessão expirou. Entra novamente.';
      case 'canceled':
        return 'Operação cancelada.';
      case 'aborted':
        return 'A nota foi alterada ao mesmo tempo noutro sítio. Tenta outra vez.';
      default:
        return 'Ocorreu um erro no Firebase (${error.code}).';
    }
  }

  return 'Ocorreu um erro inesperado. Tenta novamente.';
}

String _authMessage(String code) {
  switch (code) {
    case 'invalid-email':
      return 'O email não é válido.';
    case 'user-disabled':
      return 'Esta conta foi desativada.';
    case 'user-not-found':
    case 'wrong-password':
    case 'invalid-credential':
    case 'INVALID_LOGIN_CREDENTIALS':
      return 'Email ou palavra-passe incorretos.';
    case 'email-already-in-use':
      return 'Já existe uma conta com este email.';
    case 'weak-password':
      return 'A palavra-passe é demasiado fraca.';
    case 'too-many-requests':
      return 'Demasiadas tentativas. Espera um pouco e tenta outra vez.';
    case 'network-request-failed':
      return 'Sem ligação à internet.';
    case 'operation-not-allowed':
      return 'Este método de login não está ativo no Firebase.';
    case 'account-exists-with-different-credential':
      return 'Já existe uma conta com este email usando outro método de login.';
    case 'web-context-canceled':
    case 'web-context-already-presented':
    case 'canceled':
      return 'Login cancelado.';
    case 'requires-recent-login':
      return 'Por segurança, sai e volta a entrar antes de fazer isto.';
    default:
      return 'Erro de autenticação ($code).';
  }
}