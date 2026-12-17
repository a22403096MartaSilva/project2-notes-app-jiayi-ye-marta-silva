import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:local_auth/local_auth.dart';

import '../utils/constants.dart';

/// Erro da biometria com mensagem pronta para o utilizador.
class BiometricException implements Exception {
  final String message;

  /// `true` quando o aparelho não tem biometria nem PIN configurado:
  /// nesse caso a app oferece a palavra-passe da conta como alternativa.
  final bool unavailable;

  const BiometricException(this.message, {this.unavailable = false});

  @override
  String toString() => 'BiometricException: $message';
}

/// Funcionalidades nativas do telemóvel:
///  - Câmara e galeria (image_picker), com compressão antes do envio.
///  - Autenticação biométrica (local_auth) com alternativa por PIN/padrão.
class NativeService {
  NativeService({ImagePicker? picker, LocalAuthentication? localAuth})
      : _picker = picker ?? ImagePicker(),
        _localAuth = localAuth ?? LocalAuthentication();

  final ImagePicker _picker;
  final LocalAuthentication _localAuth;

  // ---------------- Câmara e galeria ----------------

  /// Tira uma foto. A imagem já vem redimensionada e comprimida (JPEG).
  Future<File?> takePhoto() async {
    final file = await _picker.pickImage(
      source: ImageSource.camera,
      maxWidth: AppConstants.imageMaxSize,
      maxHeight: AppConstants.imageMaxSize,
      imageQuality: AppConstants.imageQuality,
    );
    return file == null ? null : File(file.path);
  }

  /// Escolhe uma imagem da galeria (comprimida).
  Future<File?> pickFromGallery() async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: AppConstants.imageMaxSize,
      maxHeight: AppConstants.imageMaxSize,
      imageQuality: AppConstants.imageQuality,
    );
    return file == null ? null : File(file.path);
  }

  /// Escolhe várias imagens da galeria (comprimidas).
  Future<List<File>> pickMultipleFromGallery() async {
    final files = await _picker.pickMultiImage(
      maxWidth: AppConstants.imageMaxSize,
      maxHeight: AppConstants.imageMaxSize,
      imageQuality: AppConstants.imageQuality,
    );
    return files.map((file) => File(file.path)).toList();
  }

  // ---------------- Biometria ----------------

  /// O aparelho tem impressão digital, rosto ou pelo menos PIN/padrão?
  Future<bool> canAuthenticate() async {
    try {
      return await _localAuth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  /// Pede impressão digital / rosto. Se falhar ou não existir, o sistema
  /// permite usar o PIN, padrão ou palavra-passe do telemóvel.
  /// Devolve `true` se o utilizador foi autenticado.
  Future<bool> authenticate(String reason) async {
    if (!await canAuthenticate()) {
      throw const BiometricException(
        'Este telemóvel não tem biometria nem bloqueio de ecrã configurado.',
        unavailable: true,
      );
    }

    try {
      return await _localAuth.authenticate(
        localizedReason: reason,
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
    } on LocalAuthException catch (error) {
      throw BiometricException(
        _messageFor(error.code.name),
        unavailable: _isUnavailable(error.code.name),
      );
    } catch (_) {
      throw const BiometricException('Não foi possível usar a biometria.');
    }
  }

  // Comparamos pelo nome do código para não depender da lista exata
  // de valores do enum, que muda entre versões do local_auth.
  String _messageFor(String code) {
    switch (code) {
      case 'noBiometricHardware':
      case 'noBiometricsEnrolled':
      case 'noCredentialsSet':
        return 'Não há biometria nem PIN configurado neste telemóvel.';
      case 'temporaryLockout':
        return 'Demasiadas tentativas. Espera um pouco e tenta outra vez.';
      case 'biometricLockout':
        return 'Biometria bloqueada. Desbloqueia o telemóvel com o PIN primeiro.';
      case 'userCanceled':
      case 'systemCanceled':
        return 'Autenticação cancelada.';
      default:
        return 'Não foi possível confirmar a tua identidade.';
    }
  }

  bool _isUnavailable(String code) =>
      code == 'noBiometricHardware' ||
          code == 'noBiometricsEnrolled' ||
          code == 'noCredentialsSet';
}