import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../widgets/common/loading_indicator.dart';
import 'auth/login_screen.dart';
import 'home/home_screen.dart';

/// Decide o primeiro ecrã com base no estado de autenticação.
/// A sessão fica guardada no telemóvel: ao reabrir a app, o utilizador
/// continua autenticado.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final Stream<User?> _authStream;

  @override
  void initState() {
    super.initState();
    _authStream = context.read<AuthProvider>().authStateChanges;
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _authStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: LoadingIndicator());
        }
        final user = snapshot.data;
        // A key obriga a recriar o ecrã quando muda o utilizador.
        return user == null
            ? const LoginScreen()
            : HomeScreen(key: ValueKey(user.uid));
      },
    );
  }
}