import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/app_settings.dart';
import '../../providers/notes_provider.dart';
import '../../providers/quote_provider.dart';
import '../../providers/settings_provider.dart';
import '../../utils/helpers.dart';
import '../../widgets/common/app_dialogs.dart';

/// Preferências guardadas em users/{uid}/settings/preferences.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _cleaning = false;

  Future<void> _cleanupOrphans() async {
    setState(() => _cleaning = true);
    try {
      final deleted = await context.read<NotesProvider>().cleanupOrphanedImages();
      if (!mounted) return;
      showAppSnackBar(
        context,
        deleted == 0
            ? 'Não havia imagens órfãs.'
            : '$deleted ${deleted == 1 ? 'imagem órfã apagada' : 'imagens órfãs apagadas'}.',
      );
    } catch (error) {
      if (mounted) showAppSnackBar(context, friendlyErrorMessage(error), isError: true);
    } finally {
      if (mounted) setState(() => _cleaning = false);
    }
  }

  Future<void> _clearQuoteCache() async {
    await context.read<QuoteProvider>().clearCache();
    if (mounted) showAppSnackBar(context, 'Cache de citações limpa.');
  }

  @override
  Widget build(BuildContext context) {
    final settingsProvider = context.watch<SettingsProvider>();
    final settings = settingsProvider.settings;
    final theme = Theme.of(context);

    Widget header(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(text, style: theme.textTheme.titleSmall),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Definições')),
      body: ListView(
        children: [
          header('Aparência'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(
                    value: ThemeMode.system,
                    icon: Icon(Icons.brightness_auto),
                    label: Text('Sistema')),
                ButtonSegment(
                    value: ThemeMode.light,
                    icon: Icon(Icons.light_mode),
                    label: Text('Claro')),
                ButtonSegment(
                    value: ThemeMode.dark,
                    icon: Icon(Icons.dark_mode),
                    label: Text('Escuro')),
              ],
              selected: {settings.themeMode},
              onSelectionChanged: (selection) =>
                  settingsProvider.setThemeMode(selection.first),
            ),
          ),
          header('Ecrã inicial'),
          SwitchListTile(
            secondary: const Icon(Icons.format_quote),
            title: const Text('Mostrar citação do dia'),
            value: settings.showDailyQuote,
            onChanged: settingsProvider.setShowDailyQuote,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.sort),
                const SizedBox(width: 16),
                const Expanded(child: Text('Ordenar notas')),
                SegmentedButton<NoteSortOrder>(
                  segments: const [
                    ButtonSegment(value: NoteSortOrder.recent, label: Text('Recentes')),
                    ButtonSegment(value: NoteSortOrder.title, label: Text('A–Z')),
                  ],
                  selected: {settings.sortOrder},
                  onSelectionChanged: (selection) =>
                      settingsProvider.setSortOrder(selection.first),
                ),
              ],
            ),
          ),
          header('Armazenamento'),
          ListTile(
            leading: const Icon(Icons.cleaning_services_outlined),
            title: const Text('Limpar imagens órfãs'),
            subtitle: const Text(
                'Apaga do Firebase Storage imagens que já não pertencem a nenhuma nota.'),
            trailing: _cleaning
                ? const SizedBox(
                width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : null,
            onTap: _cleaning ? null : _cleanupOrphans,
          ),
          ListTile(
            leading: const Icon(Icons.delete_sweep_outlined),
            title: const Text('Limpar cache de citações'),
            subtitle: const Text('As citações voltam a ser pedidas à API ZenQuotes.'),
            onTap: _clearQuoteCache,
          ),
          header('Sobre'),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('Notas de Estudo — Projeto 2'),
            subtitle: Text('Sistemas Móveis Empresariais · ULHT\n'
                'Citações: ZenQuotes (zenquotes.io)'),
            isThreeLine: true,
          ),
        ],
      ),
    );
  }
}