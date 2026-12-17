import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../utils/helpers.dart';
import '../common/app_dialogs.dart';

/// Aviso no ecrã inicial enquanto o email não estiver confirmado.
class EmailVerificationBanner extends StatelessWidget {
  const EmailVerificationBanner({super.key});

  Future<void> _resend(BuildContext context) async {
    try {
      await context.read<AuthProvider>().resendVerificationEmail();
      if (context.mounted) showAppSnackBar(context, 'Email de confirmação reenviado.');
    } catch (error) {
      if (context.mounted) {
        showAppSnackBar(context, friendlyErrorMessage(error), isError: true);
      }
    }
  }

  Future<void> _check(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    try {
      await auth.refreshUser();
      if (!context.mounted) return;
      showAppSnackBar(
        context,
        auth.needsEmailVerification
            ? 'O email ainda não foi confirmado.'
            : 'Email confirmado. Obrigado!',
      );
    } catch (error) {
      if (context.mounted) {
        showAppSnackBar(context, friendlyErrorMessage(error), isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!auth.needsEmailVerification) return const SizedBox.shrink();

    return MaterialBanner(
      leading: const Icon(Icons.mark_email_unread_outlined),
      content: Text(
        'Confirma o teu email (${auth.user?.email ?? ''}). '
            'Enviámos-te um link de verificação.',
      ),
      actions: [
        TextButton(
          onPressed: auth.isLoading ? null : () => _resend(context),
          child: const Text('Reenviar'),
        ),
        TextButton(
          onPressed: auth.isLoading ? null : () => _check(context),
          child: const Text('Já confirmei'),
        ),
      ],
    );
  }
}