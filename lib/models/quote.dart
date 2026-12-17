/// Citação da API ZenQuotes.
/// Formato da resposta: [{"q": "texto", "a": "autor", "h": "html"}]
class Quote {
  final String text;
  final String author;

  const Quote({required this.text, required this.author});

  factory Quote.fromZenQuotes(Map<String, dynamic> json) {
    final text = json['q'];
    final author = json['a'];
    return Quote(
      text: text is String ? text.trim() : '',
      author: author is String && author.trim().isNotEmpty
          ? author.trim()
          : 'Desconhecido',
    );
  }

  /// Mesmo formato da API, para guardar em cache.
  Map<String, dynamic> toJson() => {'q': text, 'a': author};

  /// Texto pronto a inserir numa nota.
  String get formatted => '"$text" — $author';

  /// Bloco de citação em Markdown.
  String get markdown => '> $text\n>\n> — **$author**';

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return text.toLowerCase().contains(q) || author.toLowerCase().contains(q);
  }

  @override
  bool operator ==(Object other) =>
      other is Quote && other.text == text && other.author == author;

  @override
  int get hashCode => Object.hash(text, author);
}