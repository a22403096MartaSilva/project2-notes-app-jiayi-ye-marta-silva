import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/notes_provider.dart';
import '../../providers/quote_provider.dart';
import '../../utils/helpers.dart';
import '../common/app_dialogs.dart';

/// Cartão do ecrã inicial com a citação do dia (API ZenQuotes).
class QuoteCard extends StatelessWidget {
  const QuoteCard({super.key});

  Future<void> _saveAsNote(BuildContext context) async {
    final quote = context.read<QuoteProvider>().featured;
    if (quote == null) return;
    try {
      await context.read<NotesProvider>().saveQuoteAsNote(quote);
      if (context.mounted) showAppSnackBar(context, 'Citação guardada como nota.');
    } on TimeoutException catch (error) {
      // Offline: fica em fila e sincroniza depois.
      if (context.mounted) showAppSnackBar(context, friendlyErrorMessage(error));
    } catch (error) {
      if (context.mounted) {
        showAppSnackBar(context, friendlyErrorMessage(error), isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<QuoteProvider>();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final quote = provider.featured;

    Widget body;
    if (provider.featuredLoading && quote == null) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: LinearProgressIndicator(),
      );
    } else if (quote != null) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('"${quote.text}"',
              style: theme.textTheme.bodyLarge?.copyWith(fontStyle: FontStyle.italic)),
          const SizedBox(height: 4),
          Text('— ${quote.author}', style: theme.textTheme.bodySmall),
          if (provider.featuredError != null) ...[
            const SizedBox(height: 4),
            Text(provider.featuredError!,
                style: theme.textTheme.bodySmall?.copyWith(color: colors.error)),
          ],
        ],
      );
    } else {
      body = Text(provider.featuredError ?? 'Sem citação disponível.');
    }

    return Card(
      color: colors.primaryContainer,
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 4, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.format_quote, color: colors.onPrimaryContainer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    provider.featuredIsToday ? 'Citação do dia' : 'Citação aleatória',
                    style: theme.textTheme.labelLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Guardar como nota',
                  onPressed: quote == null ? null : () => _saveAsNote(context),
                  icon: const Icon(Icons.bookmark_add_outlined),
                ),
                IconButton(
                  tooltip: 'Outra citação',
                  onPressed: provider.featuredLoading
                      ? null
                      : () => context.read<QuoteProvider>().loadRandom(),
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            Padding(padding: const EdgeInsets.only(right: 12), child: body),
          ],
        ),
      ),
    );
  }
}