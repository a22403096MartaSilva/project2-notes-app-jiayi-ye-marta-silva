import 'package:flutter/material.dart';

/// Barra horizontal para filtrar por etiqueta (query `arrayContains`).
class TagFilterBar extends StatelessWidget {
  final List<String> tags;
  final String? selected;
  final ValueChanged<String?> onSelected;

  const TagFilterBar({
    super.key,
    required this.tags,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    if (tags.isEmpty && selected == null) return const SizedBox.shrink();
    final all = {...tags, ?selected}.toList()..sort();

    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          ChoiceChip(
            label: const Text('Todas'),
            selected: selected == null,
            onSelected: (_) => onSelected(null),
          ),
          for (final tag in all)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: ChoiceChip(
                avatar: const Icon(Icons.tag, size: 16),
                label: Text(tag),
                selected: selected == tag,
                onSelected: (_) => onSelected(tag),
              ),
            ),
        ],
      ),
    );
  }
}