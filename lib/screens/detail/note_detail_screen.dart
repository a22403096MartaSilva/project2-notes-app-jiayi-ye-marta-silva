import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:provider/provider.dart';

import '../../models/note.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notes_provider.dart';
import '../../services/native_service.dart';
import '../../utils/helpers.dart';
import '../../widgets/common/app_dialogs.dart';
import '../../widgets/common/error_widget.dart';
import '../../widgets/common/loading_indicator.dart';
import '../../widgets/specific/note_card.dart';
import '../../widgets/specific/note_images.dart';
import 'image_viewer_screen.dart';
import 'note_editor_screen.dart';

/// Detalhe de uma nota, em tempo real. Notas protegidas pedem biometria
/// (ou o PIN do telemóvel / palavra-passe da conta) antes de mostrar.
class NoteDetailScreen extends StatefulWidget {
  final Note note;
  const NoteDetailScreen({super.key, required this.note});

  @override
  State<NoteDetailScreen> createState() => _NoteDetailScreenState();
}

class _NoteDetailScreenState extends State<NoteDetailScreen> {
  late final Stream<Note?> _noteStream;
  bool _unlocked = false;
  bool _isUnlocking = false;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _noteStream = context.read<NotesProvider>().watchNote(widget.note.id);
    if (widget.note.locked) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
    }
  }

  /// Biometria -> (se indisponível) palavra-passe da conta.
  Future<void> _unlock() async {
    if (_isUnlocking || !mounted) return;
    setState(() => _isUnlocking = true);
    final notes = context.read<NotesProvider>();
    final auth = context.read<AuthProvider>();

    try {
      final ok = await notes.authenticateForLockedNote();
      if (mounted && ok) setState(() => _unlocked = true);
    } on BiometricException catch (error) {
      if (!mounted) return;
      if (error.unavailable && auth.hasPasswordProvider) {
        await _unlockWithPassword(auth);
      } else {
        showAppSnackBar(context, error.message, isError: true);
      }
    } finally {
      if (mounted) setState(() => _isUnlocking = false);
    }
  }

  Future<void> _unlockWithPassword(AuthProvider auth) async {
    final password = await showPasswordDialog(
      context,
      message: 'Este telemóvel não tem biometria configurada. '
          'Confirma a palavra-passe da tua conta.',
    );
    if (password == null || password.isEmpty || !mounted) return;
    try {
      await auth.verifyPassword(password);
      if (mounted) setState(() => _unlocked = true);
    } catch (error) {
      if (mounted) showAppSnackBar(context, friendlyErrorMessage(error), isError: true);
    }
  }

  Future<void> _toggleLock(Note note) async {
    try {
      final locked = await context.read<NotesProvider>().toggleLock(note.id);
      if (!mounted) return;
      showAppSnackBar(context, locked ? 'Nota protegida.' : 'Proteção removida.');
    } catch (error) {
      if (mounted) showAppSnackBar(context, friendlyErrorMessage(error), isError: true);
    }
  }

  void _edit(Note note) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => NoteEditorScreen(note: note)),
    );
  }

  Future<void> _delete(Note note) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Apagar nota?',
      message: 'A nota "${note.title}" e as suas imagens vão ser apagadas. '
          'Esta ação não pode ser desfeita.',
      confirmLabel: 'Apagar',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;

    setState(() => _isDeleting = true);
    try {
      await context.read<NotesProvider>().deleteNote(note);
      if (!mounted) return;
      showAppSnackBar(context, 'Nota apagada.');
      Navigator.pop(context);
    } on TimeoutException catch (error) {
      if (!mounted) return;
      showAppSnackBar(context, friendlyErrorMessage(error));
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isDeleting = false);
      showAppSnackBar(context, friendlyErrorMessage(error), isError: true);
    }
  }

  void _openImage(List<String> urls, int index) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ImageViewerScreen(urls: urls, initialIndex: index),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isDeleting) {
      return const Scaffold(body: LoadingIndicator(message: 'A apagar…'));
    }

    return StreamBuilder<Note?>(
      stream: _noteStream,
      initialData: widget.note,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(),
            body: ErrorState(message: friendlyErrorMessage(snapshot.error!)),
          );
        }

        final note = snapshot.data;
        if (note == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              icon: Icons.delete_outline,
              title: 'Esta nota já não existe.',
            ),
          );
        }

        if (note.locked && !_unlocked) return _buildLocked(note);
        return _buildContent(note);
      },
    );
  }

  Widget _buildLocked(Note note) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(note.title, overflow: TextOverflow.ellipsis)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.fingerprint, size: 72, color: theme.colorScheme.primary),
              const SizedBox(height: 16),
              Text('Nota protegida', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              const Text(
                'Usa a impressão digital, o rosto ou o PIN do telemóvel para abrir.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _isUnlocking ? null : _unlock,
                icon: const Icon(Icons.lock_open),
                label: Text(_isUnlocking ? 'A verificar…' : 'Desbloquear'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(Note note) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(note.title, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: note.locked ? 'Remover proteção' : 'Proteger com biometria',
            icon: Icon(note.locked ? Icons.lock : Icons.lock_open_outlined),
            onPressed: () => _toggleLock(note),
          ),
          IconButton(
            tooltip: 'Editar nota',
            icon: const Icon(Icons.edit),
            onPressed: () => _edit(note),
          ),
          IconButton(
            tooltip: 'Apagar nota',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _delete(note),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(note.title, style: theme.textTheme.headlineSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              LabelChip(label: note.category, icon: Icons.folder_outlined),
              for (final tag in note.tags) LabelChip(label: tag, icon: Icons.tag),
            ],
          ),
          if (note.imageUrls.isNotEmpty) ...[
            const SizedBox(height: 16),
            NoteImageGallery(
              urls: note.imageUrls,
              onOpen: (index) => _openImage(note.imageUrls, index),
            ),
          ],
          const SizedBox(height: 16),
          MarkdownBody(
            data: note.content,
            selectable: true,
            styleSheet: MarkdownStyleSheet.fromTheme(theme),
          ),
          const Divider(height: 32),
          _DateRow(icon: Icons.add_circle_outline, label: 'Criada em', date: note.createdAt),
          const SizedBox(height: 4),
          _DateRow(icon: Icons.update, label: 'Última alteração', date: note.updatedAt),
        ],
      ),
    );
  }
}

class _DateRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final DateTime? date;

  const _DateRow({required this.icon, required this.label, this.date});

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    final value = date;
    return Row(
      children: [
        Icon(icon, size: 16, color: style?.color),
        const SizedBox(width: 6),
        Text('$label: ${value == null ? 'a sincronizar…' : formatDateTime(value)}',
            style: style),
      ],
    );
  }
}