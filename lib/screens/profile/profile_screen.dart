import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notes_provider.dart';
import '../../utils/helpers.dart';
import '../../utils/validators.dart';
import '../../widgets/common/app_dialogs.dart';
import '../../widgets/specific/user_avatar.dart';
import '../settings/settings_screen.dart';

/// Perfil: foto (câmara/galeria -> Storage), nome, email, métodos de login,
/// estatísticas da conta e terminar sessão.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final Stream<UserProfile?> _profileStream;
  late final Future<int> _imageCount;

  @override
  void initState() {
    super.initState();
    _profileStream = context.read<AuthProvider>().watchProfile();
    _imageCount = context.read<NotesProvider>().countUserImages();
  }

  Future<void> _changePhoto() async {
    final auth = context.read<AuthProvider>();
    final notes = context.read<NotesProvider>();
    final choice = await showImageSourceSheet(
      context,
      allowRemove: auth.user?.photoURL != null,
    );
    if (choice == null || !mounted) return;

    try {
      if (choice == ImageSourceChoice.remove) {
        await auth.removeAvatar();
        if (mounted) showAppSnackBar(context, 'Foto removida.');
        return;
      }
      final file = choice == ImageSourceChoice.camera
          ? await notes.takePhoto()
          : await notes.pickSingleImage();
      if (file == null) return;
      await auth.uploadAvatar(file);
      if (mounted) showAppSnackBar(context, 'Foto de perfil atualizada.');
    } catch (error) {
      if (mounted) showAppSnackBar(context, friendlyErrorMessage(error), isError: true);
    }
  }

  Future<void> _editName(String current) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(initialName: current),
    );
    if (name == null || name == current || !mounted) return;

    try {
      await context.read<AuthProvider>().updateDisplayName(name);
      if (mounted) showAppSnackBar(context, 'Nome atualizado.');
    } catch (error) {
      if (mounted) showAppSnackBar(context, friendlyErrorMessage(error), isError: true);
    }
  }

  Future<void> _signOut() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Terminar sessão?',
      confirmLabel: 'Sair',
    );
    if (!confirmed || !mounted) return;
    final auth = context.read<AuthProvider>();
    // Fecha os ecrãs abertos; o AuthGate mostra depois o login.
    Navigator.of(context).popUntil((route) => route.isFirst);
    await auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    final theme = Theme.of(context);
    final progress = auth.avatarUploadProgress;

    if (user == null) return const Scaffold();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Perfil'),
        actions: [
          IconButton(
            tooltip: 'Definições',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: StreamBuilder<UserProfile?>(
        stream: _profileStream,
        builder: (context, snapshot) {
          final profile = snapshot.data;
          final name = user.displayName?.isNotEmpty == true
              ? user.displayName!
              : (profile?.displayName.isNotEmpty == true ? profile!.displayName : 'Sem nome');
          final createdAt = profile?.createdAt ?? user.metadata.creationTime;
          final lastLogin = profile?.lastLoginAt ?? user.metadata.lastSignInTime;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    UserAvatar(photoUrl: user.photoURL, name: name, radius: 52),
                    if (progress != null)
                      SizedBox(
                        width: 112,
                        height: 112,
                        child: CircularProgressIndicator(value: progress, strokeWidth: 4),
                      ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: IconButton.filled(
                        tooltip: 'Alterar foto',
                        onPressed: progress != null ? null : _changePhoto,
                        icon: const Icon(Icons.photo_camera, size: 20),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(name,
                          style: theme.textTheme.headlineSmall,
                          overflow: TextOverflow.ellipsis),
                    ),
                    IconButton(
                      tooltip: 'Alterar nome',
                      icon: const Icon(Icons.edit, size: 20),
                      onPressed: auth.isLoading ? null : () => _editName(name),
                    ),
                  ],
                ),
              ),
              Center(child: Text(user.email ?? '', style: theme.textTheme.bodyMedium)),
              const SizedBox(height: 8),
              Center(
                child: Chip(
                  avatar: Icon(
                    user.emailVerified ? Icons.verified : Icons.error_outline,
                    size: 18,
                  ),
                  label: Text(user.emailVerified ? 'Email confirmado' : 'Email por confirmar'),
                ),
              ),
              const SizedBox(height: 16),
              _Section(
                title: 'Métodos de login',
                children: [
                  for (final id in auth.providerIds)
                    ListTile(
                      leading: Icon(id == 'google.com' ? Icons.g_mobiledata : Icons.email_outlined),
                      title: Text(UserProfile.providerLabel(id)),
                      subtitle: Text(id),
                    ),
                ],
              ),
              _Section(
                title: 'A tua conta',
                children: [
                  ListTile(
                    leading: const Icon(Icons.note_alt_outlined),
                    title: const Text('Notas'),
                    trailing: Text('${profile?.noteCount ?? 0}'),
                  ),
                  FutureBuilder<int>(
                    future: _imageCount,
                    builder: (context, imageSnapshot) => ListTile(
                      leading: const Icon(Icons.image_outlined),
                      title: const Text('Imagens guardadas'),
                      trailing: Text(imageSnapshot.hasData
                          ? '${imageSnapshot.data}'
                          : imageSnapshot.hasError
                          ? '—'
                          : '…'),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.login),
                    title: const Text('Número de logins'),
                    trailing: Text('${profile?.loginCount ?? 1}'),
                  ),
                  if (createdAt != null)
                    ListTile(
                      leading: const Icon(Icons.cake_outlined),
                      title: const Text('Membro desde'),
                      trailing: Text(formatDate(createdAt)),
                    ),
                  if (lastLogin != null)
                    ListTile(
                      leading: const Icon(Icons.schedule),
                      title: const Text('Último login'),
                      trailing: Text(formatDateTime(lastLogin)),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: auth.isLoading ? null : _signOut,
                icon: const Icon(Icons.logout),
                label: const Text('Terminar sessão'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _Section({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          Card(child: Column(children: children)),
        ],
      ),
    );
  }
}

/// Diálogo para alterar o nome (gere o próprio controller).
class _NameDialog extends StatefulWidget {
  final String initialName;
  const _NameDialog({required this.initialName});

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller =
  TextEditingController(text: widget.initialName);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      Navigator.pop(context, _controller.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Alterar nome'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Nome',
            border: OutlineInputBorder(),
          ),
          validator: Validators.name,
          onFieldSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Guardar')),
      ],
    );
  }
}