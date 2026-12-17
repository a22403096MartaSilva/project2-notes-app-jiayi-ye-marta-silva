import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/quote.dart';
import '../../providers/notes_provider.dart';
import '../../providers/quote_provider.dart';
import '../../utils/helpers.dart';
import '../../widgets/common/app_dialogs.dart';
import '../../widgets/common/error_widget.dart';
import '../../widgets/common/loading_indicator.dart';

/// Explorar citações (endpoint /quotes da ZenQuotes, em cache 24 h),
/// pesquisar e guardar as favoritas como notas rápidas.
class QuotesScreen extends StatefulWidget {
  const QuotesScreen({super.key});

  @override
  State<QuotesScreen> createState() => _QuotesScreenState();
}

class _QuotesScreenState extends State<QuotesScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    final provider = context.read<QuoteProvider>();
    _searchController = TextEditingController(text: provider.query);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<QuoteProvider>().loadBatch();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _saveAsNote(Quote quote) async {
    try {
      await context.read<NotesProvider>().saveQuoteAsNote(quote);
      if (mounted) showAppSnackBar(context, 'Guardada nas tuas notas (categoria Citações).');
    } on TimeoutException catch (error) {
      if (mounted) showAppSnackBar(context, friendlyErrorMessage(error));
    } catch (error) {
      if (mounted) showAppSnackBar(context, friendlyErrorMessage(error), isError: true);
    }
  }

  Future<void> _copy(Quote quote) async {
    await Clipboard.setData(ClipboardData(text: quote.formatted));
    if (mounted) showAppSnackBar(context, 'Citação copiada.');
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<QuoteProvider>();
    final quotes = provider.filteredQuotes;

    Widget body;
    if (provider.batchLoading && !provider.hasBatch) {
      body = const LoadingIndicator(message: 'A carregar citações…');
    } else if (!provider.hasBatch && provider.batchError != null) {
      body = ErrorState(
        message: provider.batchError!,
        onRetry: () => context.read<QuoteProvider>().loadBatch(forceRefresh: true),
      );
    } else if (quotes.isEmpty) {
      body = const EmptyState(
        icon: Icons.search_off,
        title: 'Nenhuma citação encontrada.',
        subtitle: 'Pesquisa por palavras da citação ou pelo nome do autor.',
      );
    } else {
      body = ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        itemCount: quotes.length,
        separatorBuilder: (context, index) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final quote = quotes[index];
          return Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 4, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('"${quote.text}"',
                      style: const TextStyle(fontStyle: FontStyle.italic)),
                  Row(
                    children: [
                      Expanded(
                        child: Text('— ${quote.author}',
                            style: Theme.of(context).textTheme.bodySmall),
                      ),
                      IconButton(
                        tooltip: 'Copiar',
                        icon: const Icon(Icons.copy, size: 20),
                        onPressed: () => _copy(quote),
                      ),
                      IconButton(
                        tooltip: 'Guardar como nota',
                        icon: const Icon(Icons.bookmark_add_outlined, size: 20),
                        onPressed: () => _saveAsNote(quote),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Explorar citações'),
        actions: [
          IconButton(
            tooltip: 'Atualizar',
            onPressed: provider.batchLoading
                ? null
                : () => context.read<QuoteProvider>().loadBatch(forceRefresh: true),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                labelText: 'Pesquisar citações ou autores',
                prefixIcon: const Icon(Icons.search),
                border: const OutlineInputBorder(),
                suffixIcon: provider.query.isEmpty
                    ? null
                    : IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _searchController.clear();
                    provider.setQuery('');
                  },
                ),
              ),
              onChanged: provider.setQuery,
            ),
          ),
          if (provider.batchError != null && provider.hasBatch)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                '${provider.batchError} A mostrar as citações guardadas.',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          Expanded(child: body),
        ],
      ),
    );
  }
}