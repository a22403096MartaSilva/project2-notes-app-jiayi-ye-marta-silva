import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:provider/provider.dart';

import '../../models/note.dart';
import '../../providers/notes_provider.dart';
import '../../providers/quote_provider.dart';
import '../../utils/constants.dart';
import '../../utils/helpers.dart';
import '../../utils/validators.dart';
import '../../widgets/common/app_dialogs.dart';
import '../../widgets/specific/markdown_toolbar.dart';
import '../../widgets/specific/note_images.dart';

/// Criar (note == null) ou editar uma nota: texto com formatação,
/// etiquetas, imagens (câmara/galeria), proteção biométrica e citações.
/// O estado do formulário é local, por isso usa setState.
class NoteEditorScreen extends StatefulWidget {
  final Note? note;
  const NoteEditorScreen({super.key, this.note});

  bool get isEditing => note != null;

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _categoryController;
  late final TextEditingController _tagsController;
  late final TextEditingController _contentController;

  /// ID definido logo à partida para as imagens irem para a pasta certa.
  late final String _noteId;
  late final List<String> _keptUrls;
  final List<String> _removedUrls = [];
  final List<File> _newImages = [];
  late bool _locked;

  bool _showPreview = false;
  bool _isSaving = false;
  bool _isFetchingQuote = false;
  bool _dirty = false;

  int get _imageCount => _keptUrls.length + _newImages.length;

  @override
  void initState() {
    super.initState();
    final note = widget.note;
    _noteId = note?.id ?? context.read<NotesProvider>().newNoteId();
    _titleController = TextEditingController(text: note?.title);
    _categoryController = TextEditingController(text: note?.category);
    _tagsController = TextEditingController(text: note?.tags.join(', '));
    _contentController = TextEditingController(text: note?.content);
    _keptUrls = [...?note?.imageUrls];
    _locked = note?.locked ?? false;

    for (final controller in [
      _titleController,
      _categoryController,
      _tagsController,
      _contentController,
    ]) {
      controller.addListener(_markDirty);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _categoryController.dispose();
    _tagsController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  void _markDirty() {
    if (!_dirty) setState(() => _dirty = true);
  }

  // ---------------- Imagens ----------------

  Future<void> _addImages() async {
    final remaining = AppConstants.maxImagesPerNote - _imageCount;
    if (remaining <= 0) {
      showAppSnackBar(context, 'Máximo de ${AppConstants.maxImagesPerNote} imagens por nota.');
      return;
    }
    final choice = await showImageSourceSheet(context);
    if (choice == null || !mounted) return;

    final notes = context.read<NotesProvider>();
    try {
      final List<File> picked;
      if (choice == ImageSourceChoice.camera) {
        final photo = await notes.takePhoto();
        picked = photo == null ? const [] : [photo];
      } else {
        picked = await notes.pickImages();
      }
      if (!mounted || picked.isEmpty) return;

      final accepted = picked.take(remaining).toList();
      setState(() {
        _newImages.addAll(accepted);
        _dirty = true;
      });
      if (picked.length > accepted.length) {
        showAppSnackBar(context,
            'Só foram adicionadas $remaining imagens (máximo ${AppConstants.maxImagesPerNote}).');
      }
    } catch (error) {
      if (mounted) {
        showAppSnackBar(context, 'Não foi possível abrir a câmara/galeria.', isError: true);
      }
    }
  }

  void _removeExisting(String url) {
    setState(() {
      _keptUrls.remove(url);
      _removedUrls.add(url);
      _dirty = true;
    });
  }

  void _removeNew(File file) {
    setState(() {
      _newImages.remove(file);
      _dirty = true;
    });
  }

  // ---------------- Citação da API ----------------

  Future<void> _insertQuote() async {
    setState(() => _isFetchingQuote = true);
    try {
      final quote = await context.read<QuoteProvider>().fetchQuoteForNote();
      if (!mounted) return;
      final current = _contentController.text.trimRight();
      final newText = current.isEmpty ? quote.markdown : '$current\n\n${quote.markdown}';
      _contentController.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: newText.length),
      );
      showAppSnackBar(context, 'Citação inserida.');
    } catch (error) {
      if (mounted) showAppSnackBar(context, friendlyErrorMessage(error), isError: true);
    } finally {
      if (mounted) setState(() => _isFetchingQuote = false);
    }
  }

  // ---------------- Guardar ----------------

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) {
      // Mostra o campo com erro se estava em pré-visualização.
      if (_showPreview) setState(() => _showPreview = false);
      return;
    }

    final existing = widget.note;
    if (existing != null) {
      final confirmed = await showConfirmDialog(
        context,
        title: 'Guardar alterações?',
        message: 'A nota "${existing.title}" vai ser atualizada.',
        confirmLabel: 'Guardar',
      );
      if (!confirmed || !mounted) return;
    }

    final note = Note(
      id: _noteId,
      title: _titleController.text.trim(),
      content: _contentController.text.trim(),
      category: _categoryController.text.trim(),
      tags: Validators.parseTags(_tagsController.text),
      imageUrls: List.of(_keptUrls),
      locked: _locked,
      createdAt: existing?.createdAt,
    );

    setState(() => _isSaving = true);
    try {
      await context.read<NotesProvider>().saveNote(
        note: note,
        isNew: existing == null,
        newImages: List.of(_newImages),
        removedImageUrls: List.of(_removedUrls),
      );
      if (!mounted) return;
      showAppSnackBar(context, existing == null ? 'Nota criada.' : 'Nota atualizada.');
      Navigator.pop(context, true);
    } on TimeoutException catch (error) {
      if (!mounted) return;
      showAppSnackBar(context, friendlyErrorMessage(error));
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      showAppSnackBar(context, friendlyErrorMessage(error), isError: true);
    }
  }

  Future<void> _confirmDiscard() async {
    final discard = await showConfirmDialog(
      context,
      title: 'Descartar alterações?',
      message: 'As alterações que fizeste não vão ser guardadas.',
      confirmLabel: 'Descartar',
      isDestructive: true,
    );
    if (discard && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final uploadProgress = context.select<NotesProvider, double?>((p) => p.uploadProgress);

    return PopScope(
      canPop: !_dirty || _isSaving,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !_isSaving) _confirmDiscard();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.isEditing ? 'Editar nota' : 'Nova nota'),
          actions: [
            IconButton(
              tooltip: 'Guardar',
              onPressed: _isSaving ? null : _save,
              icon: const Icon(Icons.check),
            ),
          ],
        ),
        body: AbsorbPointer(
          absorbing: _isSaving,
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_isSaving && uploadProgress != null) ...[
                  UploadProgressBar(progress: uploadProgress),
                  const SizedBox(height: 16),
                ] else if (_isSaving) ...[
                  const LinearProgressIndicator(),
                  const SizedBox(height: 16),
                ],
                TextFormField(
                  controller: _titleController,
                  decoration: const InputDecoration(
                    labelText: 'Título',
                    border: OutlineInputBorder(),
                  ),
                  maxLength: AppConstants.titleMaxLength,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  validator: Validators.title,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _categoryController,
                  decoration: const InputDecoration(
                    labelText: 'Categoria',
                    hintText: 'Ex.: Matemática',
                    border: OutlineInputBorder(),
                  ),
                  maxLength: AppConstants.categoryMaxLength,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  validator: Validators.category,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _tagsController,
                  decoration: const InputDecoration(
                    labelText: 'Etiquetas (separadas por vírgulas)',
                    hintText: 'exame, resumo',
                    prefixIcon: Icon(Icons.tag),
                    border: OutlineInputBorder(),
                  ),
                  textInputAction: TextInputAction.next,
                  validator: Validators.tags,
                ),
                const SizedBox(height: 16),
                MarkdownToolbar(
                  controller: _contentController,
                  showPreview: _showPreview,
                  onTogglePreview: () => setState(() => _showPreview = !_showPreview),
                ),
                const SizedBox(height: 8),
                // O campo fica sempre na árvore (escondido na pré-visualização)
                // para continuar a ser validado ao guardar.
                if (_showPreview)
                  Container(
                    constraints: const BoxConstraints(minHeight: 160),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      border: Border.all(color: Theme.of(context).colorScheme.outline),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: MarkdownBody(
                      data: _contentController.text.isEmpty
                          ? '_Sem conteúdo._'
                          : _contentController.text,
                      styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context)),
                    ),
                  ),
                Offstage(
                  offstage: _showPreview,
                  child: TextFormField(
                    controller: _contentController,
                    decoration: const InputDecoration(
                      labelText: 'Conteúdo',
                      hintText: 'Usa a barra acima para negrito, títulos, listas…',
                      alignLabelWithHint: true,
                      border: OutlineInputBorder(),
                    ),
                    minLines: 8,
                    maxLines: 16,
                    keyboardType: TextInputType.multiline,
                    textCapitalization: TextCapitalization.sentences,
                    validator: Validators.content,
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: _isFetchingQuote || _showPreview ? null : _insertQuote,
                    icon: _isFetchingQuote
                        ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                        : const Icon(Icons.format_quote),
                    label: const Text('Inserir citação'),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Text('Imagens ($_imageCount/${AppConstants.maxImagesPerNote})',
                        style: Theme.of(context).textTheme.titleSmall),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _addImages,
                      icon: const Icon(Icons.add_a_photo_outlined),
                      label: const Text('Adicionar'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_imageCount == 0)
                  Text('Sem imagens. Tira uma foto ou escolhe da galeria.',
                      style: Theme.of(context).textTheme.bodySmall)
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final url in _keptUrls)
                        ImageThumbnail(url: url, onRemove: () => _removeExisting(url)),
                      for (final file in _newImages)
                        ImageThumbnail(file: file, onRemove: () => _removeNew(file)),
                    ],
                  ),
                const SizedBox(height: 16),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.fingerprint),
                  title: const Text('Proteger com biometria'),
                  subtitle: const Text('Pede impressão digital, rosto ou PIN para abrir.'),
                  value: _locked,
                  onChanged: (value) => setState(() {
                    _locked = value;
                    _dirty = true;
                  }),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _isSaving ? null : _save,
                  icon: const Icon(Icons.save),
                  label: Text(_isSaving ? 'A guardar…' : 'Guardar'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _isSaving ? null : () => Navigator.maybePop(context),
                  child: const Text('Cancelar'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}