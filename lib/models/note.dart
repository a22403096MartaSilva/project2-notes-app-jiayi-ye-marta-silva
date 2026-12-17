import 'package:cloud_firestore/cloud_firestore.dart';

/// Nota guardada em users/{uid}/notes/{noteId}.
/// O conteúdo está em Markdown (negrito, itálico, títulos, listas).
class Note {
  final String id;
  final String title;
  final String content;
  final String category;
  final List<String> tags;
  final List<String> imageUrls;
  final bool locked;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const Note({
    required this.id,
    required this.title,
    required this.content,
    required this.category,
    this.tags = const [],
    this.imageUrls = const [],
    this.locked = false,
    this.createdAt,
    this.updatedAt,
  });

  /// Lê um documento; campos em falta ficam com valor por defeito.
  factory Note.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};

    String readString(String key) {
      final value = data[key];
      return value is String ? value : '';
    }

    List<String> readList(String key) {
      final value = data[key];
      return value is List ? value.whereType<String>().toList() : const [];
    }

    DateTime? readDate(String key) {
      final value = data[key];
      return value is Timestamp ? value.toDate() : null;
    }

    return Note(
      id: doc.id,
      title: readString('title'),
      content: readString('content'),
      category: readString('category'),
      tags: readList('tags'),
      imageUrls: readList('imageUrls'),
      locked: data['locked'] == true,
      createdAt: readDate('createdAt'),
      updatedAt: readDate('updatedAt'),
    );
  }

  /// Campos editáveis. `titleLower` existe só para a pesquisa por prefixo
  /// no Firestore (as queries são sensíveis a maiúsculas).
  /// As datas são preenchidas pelo serviço com a hora do servidor.
  Map<String, dynamic> toFirestore() {
    return {
      'title': title,
      'titleLower': title.toLowerCase(),
      'content': content,
      'category': category,
      'tags': tags,
      'imageUrls': imageUrls,
      'locked': locked,
    };
  }

  Note copyWith({
    String? title,
    String? content,
    String? category,
    List<String>? tags,
    List<String>? imageUrls,
    bool? locked,
  }) {
    return Note(
      id: id,
      title: title ?? this.title,
      content: content ?? this.content,
      category: category ?? this.category,
      tags: tags ?? this.tags,
      imageUrls: imageUrls ?? this.imageUrls,
      locked: locked ?? this.locked,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  /// Texto sem marcas de Markdown, para pré-visualização na lista.
  String get plainPreview => content
      .replaceAll(RegExp(r'[#*_>`]'), '')
      .replaceAll(RegExp(r'^\s*(?:[-+]|\d+[.)])\s+', multiLine: true), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}