import 'package:flutter/material.dart';

import '../../models/note.dart';
import '../../utils/helpers.dart';

/// Etiqueta pequena (categoria ou tag).
class LabelChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  const LabelChip({super.key, required this.label, this.icon});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: colors.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: colors.onSecondaryContainer),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: colors.onSecondaryContainer, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

/// Cartão de uma nota na lista. Notas bloqueadas não mostram o conteúdo.
class NoteCard extends StatelessWidget {
  final Note note;
  final VoidCallback onTap;

  const NoteCard({super.key, required this.note, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = note.updatedAt ?? note.createdAt;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (note.locked) ...[
                    Icon(Icons.lock, size: 18, color: theme.colorScheme.primary),
                    const SizedBox(width: 6),
                  ],
                  Expanded(
                    child: Text(
                      note.title,
                      style: theme.textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (note.imageUrls.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Icon(Icons.image_outlined, size: 18, color: theme.colorScheme.outline),
                    Text(' ${note.imageUrls.length}', style: theme.textTheme.bodySmall),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Text(
                note.locked ? 'Nota protegida — toca para desbloquear.' : note.plainPreview,
                style: note.locked
                    ? theme.textTheme.bodyMedium?.copyWith(fontStyle: FontStyle.italic)
                    : theme.textTheme.bodyMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Flexible(child: LabelChip(label: note.category)),
                  const Spacer(),
                  Text(
                    date == null ? 'A sincronizar…' : formatDateTime(date),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}