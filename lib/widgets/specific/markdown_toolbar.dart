import 'package:flutter/material.dart';

/// Barra de formatação para o editor (Markdown):
/// negrito, itálico, título, lista, lista numerada e citação.
class MarkdownToolbar extends StatelessWidget {
  final TextEditingController controller;
  final bool showPreview;
  final VoidCallback onTogglePreview;

  const MarkdownToolbar({
    super.key,
    required this.controller,
    required this.showPreview,
    required this.onTogglePreview,
  });

  /// Envolve o texto selecionado (ou insere marcas vazias no cursor).
  void _wrap(String marker) {
    final value = controller.value;
    final selection = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    final selected = selection.textInside(value.text);
    final replacement = '$marker$selected$marker';
    final newText = value.text.replaceRange(selection.start, selection.end, replacement);
    final cursor = selected.isEmpty
        ? selection.start + marker.length
        : selection.start + replacement.length;
    controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: cursor),
    );
  }

  /// Acrescenta um prefixo no início de cada linha selecionada.
  void _prefixLines(String Function(int index) prefix) {
    final value = controller.value;
    final text = value.text;
    final selection = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: text.length);

    final lineStart = text.lastIndexOf('\n', selection.start == 0 ? 0 : selection.start - 1) + 1;
    var lineEnd = text.indexOf('\n', selection.end);
    if (lineEnd == -1) lineEnd = text.length;

    final lines = text.substring(lineStart, lineEnd).split('\n');
    final updated = [
      for (var i = 0; i < lines.length; i++) '${prefix(i)}${lines[i]}',
    ].join('\n');

    final newText = text.replaceRange(lineStart, lineEnd, updated);
    controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: lineStart + updated.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final buttons = <(IconData, String, VoidCallback)>[
      (Icons.format_bold, 'Negrito', () => _wrap('**')),
      (Icons.format_italic, 'Itálico', () => _wrap('_')),
      (Icons.title, 'Título', () => _prefixLines((_) => '## ')),
      (Icons.format_list_bulleted, 'Lista', () => _prefixLines((_) => '- ')),
      (Icons.format_list_numbered, 'Lista numerada', () => _prefixLines((i) => '${i + 1}. ')),
      (Icons.format_quote, 'Citação', () => _prefixLines((_) => '> ')),
    ];

    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final (icon, tooltip, action) in buttons)
              IconButton(
                tooltip: tooltip,
                icon: Icon(icon),
                onPressed: showPreview ? null : action,
              ),
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: onTogglePreview,
              icon: Icon(showPreview ? Icons.edit : Icons.visibility),
              label: Text(showPreview ? 'Editar' : 'Pré-visualizar'),
            ),
          ],
        ),
      ),
    );
  }
}