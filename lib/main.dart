import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'firebase_options.dart';
import 'providers/auth_provider.dart';
import 'providers/notes_provider.dart';
import 'providers/quote_provider.dart';
import 'providers/settings_provider.dart';
import 'repositories/auth_repository.dart';
import 'repositories/notes_repository.dart';
import 'services/api_service.dart';
import 'services/auth_service.dart';
import 'services/cache_service.dart';
import 'services/firestore_service.dart';
import 'services/native_service.dart';
import 'services/storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Uma instância de cada serviço, partilhada pelos repositórios e providers.
  final authService = AuthService();
  final firestoreService = FirestoreService();
  final storageService = StorageService();
  final cacheService = CacheService();
  final nativeService = NativeService();

  final authRepository = AuthRepository(
    authService: authService,
    firestoreService: firestoreService,
    storageService: storageService,
  );
  final notesRepository = NotesRepository(
    firestore: firestoreService,
    storage: storageService,
  );

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AuthProvider(repository: authRepository),
        ),
        ChangeNotifierProvider(
          create: (_) => SettingsProvider(
            firestoreService: firestoreService,
            authService: authService,
            cacheService: cacheService,
          ),
        ),
        // As notas dependem das Definições (ordenação da lista).
        ChangeNotifierProxyProvider<SettingsProvider, NotesProvider>(
          create: (_) => NotesProvider(
            repository: notesRepository,
            authService: authService,
            nativeService: nativeService,
          ),
          update: (_, settings, notes) =>
          notes!..setSortOrder(settings.settings.sortOrder),
        ),
        ChangeNotifierProvider(
          create: (_) => QuoteProvider(
            apiService: ApiService(cache: cacheService),
          ),
        ),
      ],
      child: const NotesApp(),
    ),
  );
}