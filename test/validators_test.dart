import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projeto_1/models/app_settings.dart';
import 'package:projeto_1/models/note.dart';
import 'package:projeto_1/models/quote.dart';
import 'package:projeto_1/utils/helpers.dart';
import 'package:projeto_1/utils/validators.dart';

void main() {
  group('Validators', () {
    test('email', () {
      expect(Validators.email(''), isNotNull);
      expect(Validators.email('sem-arroba'), isNotNull);
      expect(Validators.email('aluno@ulht.pt'), isNull);
    });

    test('nova palavra-passe precisa de letra e número', () {
      expect(Validators.newPassword('abc'), isNotNull);
      expect(Validators.newPassword('abcdefg'), isNotNull);
      expect(Validators.newPassword('abc123'), isNull);
    });

    test('confirmar palavra-passe', () {
      final validator = Validators.confirmPassword(() => 'abc123');
      expect(validator('abc124'), isNotNull);
      expect(validator('abc123'), isNull);
    });

    test('título e categoria', () {
      expect(Validators.title('a'), isNotNull);
      expect(Validators.title('Resumo'), isNull);
      expect(Validators.category('Matemática 2-B'), isNull);
      expect(Validators.category('a/b'), isNotNull);
    });

    test('etiquetas: separa, normaliza e remove repetidas', () {
      expect(Validators.parseTags(' Exame, resumo ,exame,, '), ['exame', 'resumo']);
      expect(Validators.tags('ok, inválida!'), isNotNull);
    });
  });

  group('Modelos', () {
    test('Note.toFirestore inclui titleLower', () {
      const note = Note(id: '1', title: 'Cálculo II', content: '**x**', category: 'Mat');
      final data = note.toFirestore();
      expect(data['titleLower'], 'cálculo ii');
      expect(data['locked'], false);
      expect(data['imageUrls'], isEmpty);
    });

    test('Note.plainPreview remove Markdown', () {
      const note = Note(id: '1', title: 't', content: '## Título\n- **um**\n- dois', category: 'c');
      expect(note.plainPreview, 'Título um dois');
    });

    test('Quote JSON ida e volta', () {
      final quote = Quote.fromZenQuotes({'q': ' Texto ', 'a': 'Autor'});
      expect(Quote.fromZenQuotes(quote.toJson()), quote);
      expect(quote.markdown, '> Texto\n>\n> — **Autor**');
      expect(quote.matches('aut'), isTrue);
    });

    test('AppSettings por defeito e a partir do mapa', () {
      expect(AppSettings.fromMap(null).themeMode, ThemeMode.system);
      final s = AppSettings.fromMap({'themeMode': 'dark', 'showDailyQuote': false, 'sortOrder': 'title'});
      expect(s.themeMode, ThemeMode.dark);
      expect(s.showDailyQuote, isFalse);
      expect(s.sortOrder, NoteSortOrder.title);
      expect(AppSettings.fromMap(s.toMap()).toMap(), s.toMap());
    });
  });

  group('Helpers', () {
    test('formatDateTime', () {
      expect(formatDateTime(DateTime(2026, 3, 5, 9, 7)), '05/03/2026 09:07');
    });
    test('initialsOf', () {
      expect(initialsOf('Jiayi Ye'), 'JY');
      expect(initialsOf('Marta'), 'M');
      expect(initialsOf(null), '?');
    });
  });
}