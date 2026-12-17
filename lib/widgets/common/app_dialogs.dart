import 'package:flutter/material.dart';

/// Diálogo de confirmação. Devolve `true` só se o utilizador confirmar.
Future<bool> showConfirmDialog(
    BuildContext context, {
      required String title,
      String? message,
      required String confirmLabel,
      bool isDestructive = false,
    }) async {
  final colors = Theme.of(context).colorScheme;
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: message == null ? null : Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: isDestructive
              ? FilledButton.styleFrom(
            backgroundColor: colors.error,
            foregroundColor: colors.onError,
          )
              : null,
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// SnackBar com o mesmo aspeto em toda a app.
void showAppSnackBar(BuildContext context, String message, {bool isError = false}) {
  final colors = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? colors.error : null,
        behavior: SnackBarBehavior.floating,
      ),
    );
}

/// Pede a palavra-passe da conta (alternativa à biometria).
/// Devolve o texto escrito, ou `null` se cancelar.
Future<String?> showPasswordDialog(BuildContext context, {required String message}) {
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => _PasswordDialog(message: message),
  );
}

class _PasswordDialog extends StatefulWidget {
  final String message;
  const _PasswordDialog({required this.message});

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _controller = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Confirmar identidade'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.message),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            obscureText: _obscure,
            decoration: InputDecoration(
              labelText: 'Palavra-passe da conta',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            onSubmitted: (value) => Navigator.pop(context, value),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: const Text('Confirmar'),
        ),
      ],
    );
  }
}

/// Origem da imagem escolhida pelo utilizador.
enum ImageSourceChoice { camera, gallery, remove }

/// Folha inferior com "Tirar foto" / "Escolher da galeria" (e "Remover").
Future<ImageSourceChoice?> showImageSourceSheet(
    BuildContext context, {
      bool allowRemove = false,
    }) {
  return showModalBottomSheet<ImageSourceChoice>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Tirar foto'),
            onTap: () => Navigator.pop(sheetContext, ImageSourceChoice.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Escolher da galeria'),
            onTap: () => Navigator.pop(sheetContext, ImageSourceChoice.gallery),
          ),
          if (allowRemove)
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Remover foto'),
              onTap: () => Navigator.pop(sheetContext, ImageSourceChoice.remove),
            ),
        ],
      ),
    ),
  );
}