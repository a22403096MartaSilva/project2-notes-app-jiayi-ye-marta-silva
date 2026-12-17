import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/note.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notes_provider.dart';
import '../../providers/quote_provider.dart';
import '../../providers/settings_provider.dart';
import '../../utils/constants.dart';
import '../../utils/helpers.dart';
import '../../widgets/common/error_widget.dart';
import '../../widgets/specific/email_verification_banner.dart';
import '../../widgets/specific/note_card.dart';
import '../../widgets/specific/quote_card.dart';
import '../../widgets/specific/tag_filter_bar.dart';
import '../../widgets/specific/user_avatar.dart';
import '../detail/note_detail_screen.dart';
import '../detail/note_editor_screen.dart';
import '../profile/profile_screen.dart';
import '../quotes/quotes_screen.dart';

/// Ecrã inicial: citação do dia, pesquisa, filtro por etiqueta e lista de
/// notas em tempo real, com paginação ("Carregar mais").
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController =
        TextEditingController(text: context.read<NotesProvider>().searchQuery);
    // Citação do dia (vem da cache se já foi pedida hoje).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<QuoteProvider>().loadToday();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openNote(Note note) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => NoteDetailScreen(note: note)),
    );
  }

  void _newNote() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const NoteEditorScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final notes = context.watch<NotesProvider>();
    final auth = context.watch<AuthProvider>();
    final showQuote = context.select<SettingsProvider, bool>(
            (settings) => settings.settings.showDailyQuote);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConstants.appTitle),
        actions: [
          IconButton(
            tooltip: 'Explorar citações',
            icon: const Icon(Icons.format_quote),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const QuotesScreen()),
            ),
          ),
          IconButton(
            tooltip: 'Perfil',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProfileScreen()),
            ),
            icon: UserAvatar(
              photoUrl: auth.user?.photoURL,
              name: auth.user?.displayName ?? auth.user?.email,
              radius: 16,
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _newNote,
        icon: const Icon(Icons.add),
        label: const Text('Nova nota'),
      ),
      body: CustomScrollView(
        slivers: [
          const SliverToBoxAdapter(child: EmailVerificationBanner()),
          if (showQuote) const SliverToBoxAdapter(child: QuoteCard()),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                controller: _searchController,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  labelText: 'Pesquisar pelo título',
                  prefixIcon: const Icon(Icons.search),
                  border: const OutlineInputBorder(),
                  suffixIcon: notes.searchQuery.isEmpty
                      ? null
                      : IconButton(
                    tooltip: 'Limpar pesquisa',
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _searchController.clear();
                      notes.setSearchQuery('');
                    },
                  ),
                ),
                onChanged: notes.setSearchQuery,
              ),
            ),
          ),
          if (notes.isSearchActive)
            ..._searchSlivers(notes)
          else ...[
            SliverToBoxAdapter(
              child: TagFilterBar(
                tags: notes.knownTags,
                selected: notes.selectedTag,
                onSelected: notes.selectTag,
              ),
            ),
            _NotesStreamSliver(onOpen: _openNote),
          ],
          // Espaço para o botão flutuante não tapar a última nota.
          const SliverToBoxAdapter(child: SizedBox(height: 96)),
        ],
      ),
    );
  }

  List<Widget> _searchSlivers(NotesProvider notes) {
    if (notes.isSearching) {
      return const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          ),
        ),
      ];
    }
    if (notes.searchError != null) {
      return [
        SliverToBoxAdapter(child: ErrorState(message: notes.searchError!)),
      ];
    }
    final results = notes.searchResults ?? const <Note>[];
    if (results.isEmpty) {
      return const [
        SliverToBoxAdapter(
          child: EmptyState(
            icon: Icons.search_off,
            title: 'Nenhuma nota encontrada.',
            subtitle: 'A pesquisa procura notas cujo título começa pelo texto escrito.',
          ),
        ),
      ];
    }
    return [_NotesGrid(notes: results, onOpen: _openNote)];
  }
}

/// Lista em tempo real (StreamBuilder) com estados de loading/erro/vazio.
class _NotesStreamSliver extends StatelessWidget {
  final ValueChanged<Note> onOpen;
  const _NotesStreamSliver({required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotesProvider>();

    return StreamBuilder<List<Note>>(
      stream: provider.notesStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return SliverToBoxAdapter(
            child: ErrorState(
              message: friendlyErrorMessage(snapshot.error!),
              onRetry: provider.retry,
            ),
          );
        }
        if (!snapshot.hasData) {
          return const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }

        final notes = snapshot.data!;
        if (provider.selectedTag == null) provider.rememberTags(notes);

        if (notes.isEmpty) {
          return SliverToBoxAdapter(
            child: EmptyState(
              icon: Icons.note_alt_outlined,
              title: provider.selectedTag == null
                  ? 'Ainda não há notas.'
                  : 'Sem notas com a etiqueta "${provider.selectedTag}".',
              subtitle: provider.selectedTag == null
                  ? 'Toca em "Nova nota" para criar a primeira.'
                  : null,
            ),
          );
        }

        final hasMore = provider.hasMore(notes.length);
        final isLoadingMore =
            snapshot.connectionState == ConnectionState.waiting;

        return SliverMainAxisGroup(
          slivers: [
            _NotesGrid(notes: notes, onOpen: onOpen),
            if (hasMore)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: isLoadingMore
                        ? const CircularProgressIndicator()
                        : OutlinedButton.icon(
                      onPressed: provider.loadMore,
                      icon: const Icon(Icons.expand_more),
                      label: const Text('Carregar mais'),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Lista numa coluna no telemóvel; grelha de 2 ou 3 colunas em ecrãs largos.
class _NotesGrid extends StatelessWidget {
  final List<Note> notes;
  final ValueChanged<Note> onOpen;

  const _NotesGrid({required this.notes, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.crossAxisExtent;
        final columns = width >= AppConstants.threeColumnBreakpoint
            ? 3
            : width >= AppConstants.twoColumnBreakpoint
            ? 2
            : 1;

        Widget card(int index) =>
            NoteCard(note: notes[index], onTap: () => onOpen(notes[index]));

        if (columns == 1) {
          return SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            sliver: SliverList.builder(
              itemCount: notes.length,
              itemBuilder: (context, index) => card(index),
            ),
          );
        }
        return SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisExtent: 168,
            ),
            itemCount: notes.length,
            itemBuilder: (context, index) => card(index),
          ),
        );
      },
    );
  }
}