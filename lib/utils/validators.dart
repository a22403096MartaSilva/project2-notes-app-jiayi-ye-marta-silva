import 'constants.dart';

/// Validações dos formulários. Devolvem `null` se o valor for válido,
/// ou a mensagem de erro a mostrar por baixo do campo.
class Validators {
  Validators._();

  static final RegExp _emailPattern =
  RegExp(r'^[\w.+\-]+@[\w\-]+(\.[\w\-]+)+$');
  static final RegExp _categoryPattern =
  RegExp(r'^[\p{L}\p{N} _\-]+$', unicode: true);

  static String? email(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Escreve o teu email.';
    if (!_emailPattern.hasMatch(text)) return 'Email inválido.';
    return null;
  }

  static String? password(String? value) {
    final text = value ?? '';
    if (text.isEmpty) return 'Escreve a palavra-passe.';
    if (text.length < AppConstants.passwordMinLength) {
      return 'Mínimo de ${AppConstants.passwordMinLength} caracteres.';
    }
    return null;
  }

  /// Palavra-passe nova no registo: tamanho + pelo menos uma letra e um número.
  static String? newPassword(String? value) {
    final basic = password(value);
    if (basic != null) return basic;
    final text = value!;
    if (!text.contains(RegExp(r'[A-Za-z]')) || !text.contains(RegExp(r'\d'))) {
      return 'Usa pelo menos uma letra e um número.';
    }
    return null;
  }

  static String? Function(String?) confirmPassword(String Function() original) {
    return (value) {
      if (value == null || value.isEmpty) return 'Confirma a palavra-passe.';
      if (value != original()) return 'As palavras-passe não coincidem.';
      return null;
    };
  }

  static String? name(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Escreve o teu nome.';
    if (text.length < 2) return 'Nome demasiado curto.';
    if (text.length > AppConstants.nameMaxLength) {
      return 'Máximo de ${AppConstants.nameMaxLength} caracteres.';
    }
    return null;
  }

  static String? title(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Escreve um título.';
    if (text.length < 2) return 'O título tem de ter pelo menos 2 caracteres.';
    if (text.length > AppConstants.titleMaxLength) {
      return 'Máximo de ${AppConstants.titleMaxLength} caracteres.';
    }
    return null;
  }

  static String? content(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Escreve o conteúdo da nota.';
    if (text.length > AppConstants.contentMaxLength) {
      return 'Máximo de ${AppConstants.contentMaxLength} caracteres.';
    }
    return null;
  }

  static String? category(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Indica uma categoria.';
    if (text.length > AppConstants.categoryMaxLength) {
      return 'Máximo de ${AppConstants.categoryMaxLength} caracteres.';
    }
    if (!_categoryPattern.hasMatch(text)) {
      return 'Usa só letras, números, espaços ou hífen.';
    }
    return null;
  }

  /// Etiquetas separadas por vírgulas.
  static String? tags(String? value) {
    final tags = parseTags(value ?? '');
    if (tags.length > AppConstants.maxTags) {
      return 'Máximo de ${AppConstants.maxTags} etiquetas.';
    }
    for (final tag in tags) {
      if (tag.length > AppConstants.tagMaxLength) {
        return 'Cada etiqueta pode ter até ${AppConstants.tagMaxLength} caracteres.';
      }
      if (!_categoryPattern.hasMatch(tag)) {
        return 'Etiqueta inválida: "$tag".';
      }
    }
    return null;
  }

  /// "Matemática, exame , matemática" -> ["matemática", "exame"]
  static List<String> parseTags(String raw) {
    final seen = <String>{};
    return raw
        .split(',')
        .map((tag) => tag.trim().toLowerCase())
        .where((tag) => tag.isNotEmpty && seen.add(tag))
        .toList();
  }
}