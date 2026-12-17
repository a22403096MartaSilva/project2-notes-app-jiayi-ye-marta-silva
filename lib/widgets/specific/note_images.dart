import 'dart:io';

import 'package:flutter/material.dart';

/// Miniatura de imagem: da rede (já no Storage) ou local (ainda por enviar).
class ImageThumbnail extends StatelessWidget {
  final String? url;
  final File? file;
  final double size;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  const ImageThumbnail({
    super.key,
    this.url,
    this.file,
    this.size = 96,
    this.onTap,
    this.onRemove,
  }) : assert(url != null || file != null);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final Widget image = file != null
        ? Image.file(file!, fit: BoxFit.cover, width: size, height: size)
        : Image.network(
      url!,
      fit: BoxFit.cover,
      width: size,
      height: size,
      loadingBuilder: (context, child, progress) => progress == null
          ? child
          : SizedBox(
        width: size,
        height: size,
        child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      errorBuilder: (context, error, stack) => Container(
        width: size,
        height: size,
        color: colors.surfaceContainerHighest,
        child: const Icon(Icons.broken_image_outlined),
      ),
    );

    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: InkWell(onTap: onTap, child: image),
        ),
        if (file != null)
          Positioned(
            left: 4,
            bottom: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: colors.tertiary,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text('Nova',
                  style: TextStyle(color: colors.onTertiary, fontSize: 10)),
            ),
          ),
        if (onRemove != null)
          Positioned(
            right: 2,
            top: 2,
            child: Material(
              color: Colors.black54,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onRemove,
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.close, size: 16, color: Colors.white),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Grelha horizontal de imagens de uma nota (ecrã de detalhe).
class NoteImageGallery extends StatelessWidget {
  final List<String> urls;
  final ValueChanged<int> onOpen;

  const NoteImageGallery({super.key, required this.urls, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    if (urls.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 120,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: urls.length,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) => Hero(
          tag: urls[index],
          child: ImageThumbnail(
            url: urls[index],
            size: 120,
            onTap: () => onOpen(index),
          ),
        ),
      ),
    );
  }
}

/// Barra de progresso do envio de imagens para o Storage.
class UploadProgressBar extends StatelessWidget {
  final double progress;
  const UploadProgressBar({super.key, required this.progress});

  @override
  Widget build(BuildContext context) {
    final percent = (progress * 100).clamp(0, 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('A enviar imagens… $percent%'),
        const SizedBox(height: 6),
        LinearProgressIndicator(value: progress),
      ],
    );
  }
}