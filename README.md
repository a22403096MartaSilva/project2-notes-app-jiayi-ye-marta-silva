# Notas de Estudo — Projeto 2

> **Notas de aula seguras, com fotos e citações, sincronizadas na tua conta.**

**Sistemas Móveis Empresariais — ULHT** · Tema: **Notes App** (continuação do Projeto 1)

| Aluno | Número |
|---|---|
| Jiayi Ye | 22406151 |
| Marta Silva | 22403096 |

Repositório: `project2-notes-app-jiayi-ye-marta-silva`

---

## 1. Visão geral

A **Notas de Estudo** é uma app Flutter para estudantes guardarem notas de aulas na
cloud. O Projeto 2 parte do código do Projeto 1 (CRUD de notas no Firestore com
Provider e API de citações) e transforma-o numa app multi-utilizador:

- Cada pessoa tem **conta própria** (email/palavra-passe ou Google) e só vê as suas notas.
- As notas aceitam **formatação** (negrito, itálico, títulos, listas, citações) e
  **fotografias** tiradas com a câmara ou escolhidas da galeria, guardadas no Firebase Storage.
- Notas sensíveis podem ser **protegidas com biometria** (impressão digital/rosto, com o PIN
  do telemóvel ou a palavra-passe da conta como alternativa).
- A API **ZenQuotes** alimenta a citação do dia, um ecrã para explorar e pesquisar citações,
  e permite guardar citações como notas ou inseri-las no texto de uma nota.
- Preferências (tema claro/escuro, ordenação, citação do dia) ficam guardadas na conta.

A arquitetura separa **serviços → repositórios → providers → ecrãs/widgets**, e as regras de
segurança do Firestore e do Storage garantem que cada utilizador só acede aos seus dados.

**Capturas de ecrã:**


<img width="292" height="642" alt="image" src="https://github.com/user-attachments/assets/e1690e66-8e87-4d64-a66d-00c13543ee85" />
<img width="295" height="635" alt="image" src="https://github.com/user-attachments/assets/6668cd93-415c-444d-a289-8b7fae50d25c" />
<img width="281" height="641" alt="image" src="https://github.com/user-attachments/assets/357e2e0c-2f89-4369-8170-f8eb97fa9a71" />
<img width="283" height="642" alt="image" src="https://github.com/user-attachments/assets/69f18912-c4de-4e32-9bad-01c988e28a0c" />
<img width="292" height="651" alt="image" src="https://github.com/user-attachments/assets/fb789c0d-1b51-4a3c-9145-4761cb334aa4" />
<img width="280" height="636" alt="image" src="https://github.com/user-attachments/assets/dacd851a-0401-4b4d-9c18-229ae3d8071b" />
<img width="285" height="635" alt="image" src="https://github.com/user-attachments/assets/4b079fea-fcf4-4ea2-9f6b-203a892faa7b" />
<img width="282" height="636" alt="image" src="https://github.com/user-attachments/assets/ef2025da-dfbc-4ee1-8bc0-d9d4b38446ad" />
<img width="297" height="642" alt="image" src="https://github.com/user-attachments/assets/f0d86054-27e3-4a66-9150-9683a81b157d" />


## 2. Funcionalidades

### Autenticação (Firebase Authentication)
- Registo com nome, email e palavra-passe (validação: email válido, ≥ 6 caracteres com letra e número, confirmação).
- Login com email/palavra-passe e **login com Google**.
- Recuperação de palavra-passe por email.
- **Verificação de email**: enviada no registo; aviso no ecrã inicial com "Reenviar" e "Já confirmei".
- Sessão persistente entre aberturas da app; `StreamBuilder` em `authStateChanges` (AuthGate).
- Perfil com fornecedores de login, nome editável, foto, estatísticas e terminar sessão.
- Mensagens de erro em português para todos os códigos do Firebase Auth.

### Notas
- Criar, ver, editar e apagar notas (título, categoria, etiquetas, conteúdo em Markdown).
- **Editor de texto rico**: barra com negrito, itálico, título, lista, lista numerada e citação, com pré-visualização.
- Até 6 **imagens por nota** (câmara ou galeria), com barra de progresso no envio.
- **Notas protegidas** por biometria.
- Lista em tempo real, **paginação** ("Carregar mais"), filtro por etiqueta, ordenação (recentes / A–Z).
- **Pesquisa no servidor** pelo início do título.
- Layout responsivo (1, 2 ou 3 colunas) e **modo escuro**.
- Funciona offline: as alterações ficam em fila e sincronizam quando houver rede.

### Funcionalidades nativas (2 obrigatórias)
| Opção | Onde | Pacote |
|---|---|---|
| **A — Câmara e galeria** | Imagens das notas, foto de perfil | `image_picker` |
| **C — Autenticação biométrica** | Abrir/remover proteção de notas | `local_auth` |

### API REST — ZenQuotes
3 endpoints integrados no fluxo da app (detalhes na secção 6): citação do dia no ecrã inicial,
explorar/pesquisar citações, guardar citação como nota, inserir citação no editor. Cache local
e controlo do limite de pedidos.

### Serviços Firebase
Authentication · Cloud Firestore · Cloud Storage · Security Rules.

### Extras (bónus)
- **Dark mode** (sistema / claro / escuro, guardado na conta).
- **Offline**: escrita em fila no Firestore, citações em cache.
- **Pesquisa avançada**: pesquisa por título no servidor, filtro por etiqueta, ordenação.
- **Animações**: `Hero` entre a galeria da nota e o visualizador de imagens.

## 3. Arquitetura

```
lib/
├── main.dart                     # Firebase + criação de serviços/repositórios + MultiProvider
├── app.dart                      # MaterialApp, tema claro/escuro, AuthGate
├── firebase_options.dart
├── models/
│   ├── note.dart                 # Nota (Markdown, tags, imagens, locked)
│   ├── user_model.dart           # Perfil do utilizador
│   ├── quote.dart                # Citação da API
│   └── app_settings.dart         # Preferências
├── services/                     # Acesso a sistemas externos (sem UI, sem estado)
│   ├── auth_service.dart         # Firebase Auth
│   ├── firestore_service.dart    # Firestore (queries, batch, transações)
│   ├── storage_service.dart      # Firebase Storage (upload com progresso, apagar)
│   ├── api_service.dart          # ZenQuotes (3 endpoints, cache, limite)
│   ├── cache_service.dart        # SharedPreferences
│   └── native_service.dart       # Câmara/galeria + biometria
├── repositories/                 # Combinam vários serviços
│   ├── auth_repository.dart      # Auth + perfil Firestore + avatar Storage
│   └── notes_repository.dart     # Firestore + Storage (sem ficheiros órfãos)
├── providers/                    # Estado da app (ChangeNotifier)
│   ├── auth_provider.dart        # AuthProvider
│   ├── notes_provider.dart       # DataProvider (notas, filtros, pesquisa, upload)
│   ├── settings_provider.dart    # SettingsProvider (tema, preferências)
│   └── quote_provider.dart       # Citações
├── screens/
│   ├── auth_gate.dart
│   ├── auth/      (login, registo, recuperar palavra-passe)
│   ├── home/      (lista de notas)
│   ├── detail/    (detalhe, editor, visualizador de imagens)
│   ├── quotes/    (explorar citações)
│   ├── profile/   (perfil)
│   └── settings/  (definições)
├── widgets/
│   ├── common/    (diálogos, loading, erro/vazio, botões)
│   └── specific/  (NoteCard, QuoteCard, MarkdownToolbar, imagens, avatar, filtros, banner)
└── utils/         (constants, validators, helpers)
firebase_rules/
├── firestore.rules
└── storage.rules
```

### Gestão de estado
**Provider** com 4 `ChangeNotifier`. O `NotesProvider` depende do `SettingsProvider`
(ordenação) através de um `ChangeNotifierProxyProvider`. Os dados em tempo real chegam aos
ecrãs com `StreamBuilder`; o `setState` fica apenas para estado local (campos de formulário,
"a guardar…", pré-visualização).

### Padrões usados
- **Repository**: `NotesRepository` coordena Firestore + Storage (envio → gravação → limpeza).
- **Injeção de dependências**: cada serviço é criado uma vez no `main.dart` e passado aos repositórios e providers.
- **Separação de responsabilidades**: serviços não têm UI; providers não chamam o Firebase diretamente; ecrãs só usam providers.

```
Ecrã ──► Provider ──► Repository ──► Service ──► Firebase / API / Telemóvel
  ▲          │
  └─notify───┘
```

## 4. Instalação

**Pré-requisitos:** Flutter (stable, Dart ≥ 3.13), Android Studio com o plugin Flutter,
telemóvel Android 7.0+ com depuração USB, conta Firebase com plano **Blaze**
(obrigatório para o Cloud Storage; o uso desta app fica dentro da quota gratuita).

1. `flutter pub get`
2. Firebase Console → **Authentication → Sign-in method**: ativar **Email/Password** e **Google**.
3. **Project settings → Android app**: adicionar o **SHA-1** de debug
   (`cd android && ./gradlew signingReport`) e descarregar de novo o `google-services.json`
   para `android/app/`.
4. **Storage**: criar o bucket (requer plano Blaze).
5. Publicar as regras: `firebase deploy --only firestore:rules,storage`
6. `flutter run` com o telemóvel ligado.
7. Testes: `flutter test`

## 5. Configuração Firebase

### Firestore
```
users/{uid}                          displayName, email, photoUrl, providers,
                                     noteCount, loginCount, createdAt, lastLoginAt
users/{uid}/notes/{noteId}           title, titleLower, content (Markdown), category,
                                     tags[], imageUrls[], locked, createdAt, updatedAt
users/{uid}/settings/preferences     themeMode, showDailyQuote, sortOrder
```

| Operação | Onde |
|---|---|
| `orderBy` + `limit` (paginação) | lista de notas |
| `where('tags', arrayContains:)` | filtro por etiqueta |
| `orderBy` + `startAt`/`endAt` | pesquisa por prefixo do título |
| **Batch** | criar/apagar nota + atualizar `noteCount` do perfil |
| **Transação** | criar/atualizar perfil em cada login; ligar/desligar a proteção da nota |
| Tempo real | `StreamBuilder` na lista, no detalhe e no perfil |

### Storage
```
users/{uid}/profile/avatar.jpg
users/{uid}/notes/{noteId}/{timestamp}_{n}.jpg
```
- Imagens **comprimidas antes do envio** (máx. 1600 px, JPEG qualidade 70).
- Progresso do envio no editor e na foto de perfil.
- Ao apagar uma nota, apaga a pasta das imagens; ao remover uma imagem, apaga o ficheiro.
- Se a gravação da nota falhar, as imagens acabadas de enviar são apagadas.
- **Definições → Limpar imagens órfãs** compara o Storage com o Firestore e apaga o que sobrou.

### Regras de segurança (`firebase_rules/`)
- **Firestore:** só o dono (`request.auth.uid == userId`) lê/escreve em `users/{userId}/**`;
  notas validadas (tipos, tamanhos, ≤ 10 etiquetas, ≤ 6 imagens); perfil e preferências só
  aceitam os campos previstos; tudo o resto bloqueado.
- **Storage:** só o dono acede a `users/{userId}/**`; uploads só de imagens e com menos de 5 MB.

## 6. API — ZenQuotes

| Endpoint | Uso | Cache |
|---|---|---|
| `GET https://zenquotes.io/api/today` | Citação do dia (ecrã inicial) | até mudar o dia |
| `GET https://zenquotes.io/api/random` | "Outra citação" e "Inserir citação" no editor | usa o lote em cache se falhar |
| `GET https://zenquotes.io/api/quotes` | Explorar e pesquisar (50 citações) | 24 horas |

Exemplo de resposta:
```json
[{"q": "Your life does not get better by chance, it gets better by change.", "a": "Jim Rohn", "h": "<blockquote>…</blockquote>"}]
```

**Integração no fluxo:** citação → guardar como nota (categoria *Citações*, etiqueta *citação*);
citação → inserida como bloco Markdown no editor; pesquisa local por texto ou autor.

**Erros e limites:** sem internet, timeout de 10 s, HTTP ≠ 200, JSON inválido, respostas vazias.
A ZenQuotes permite 5 pedidos / 30 s; a app limita-se do seu lado e deteta a resposta falsa
que a API devolve quando o limite é excedido. Em qualquer falha usa a cache.

## 7. Tecnologias

| Pacote | Versão | Uso |
|---|---|---|
| Flutter / Dart | stable / ≥ 3.13 | |
| firebase_core | ^4.2.0 | |
| firebase_auth | ^6.7.1 | Email/palavra-passe, Google |
| cloud_firestore | ^6.0.3 | Dados |
| firebase_storage | ^13.0.0 | Imagens |
| provider | ^6.0.0 | Estado |
| http | ^1.1.0 | API ZenQuotes |
| image_picker | ^1.1.2 | Câmara e galeria |
| local_auth | ^3.0.0 | Biometria |
| shared_preferences | ^2.3.0 | Cache |
| flutter_markdown_plus | ^1.0.7 | Mostrar Markdown |

## 8. Desafios e soluções

| Desafio | Solução |
|---|---|
| Sem internet, as escritas do Firestore nunca terminam e a app ficava "a guardar" | Timeout de 8 s; a escrita fica em fila e o utilizador é avisado |
| Imagens no Storage sem nota correspondente (falhas a meio) | ID da nota gerado antes do envio; rollback das imagens se a gravação falhar; limpeza de órfãs |
| Pesquisa de texto no Firestore é sensível a maiúsculas | Campo `titleLower` + query `startAt`/`endAt` |
| Filtro por etiqueta com ordenação exigia índice composto | `arrayContains` + `limit` no servidor e ordenação no telemóvel |
| Limite de 5 pedidos/30 s da ZenQuotes | Cache local, controlo de pedidos e deteção da resposta de limite |
| Telemóveis sem biometria | `local_auth` com PIN do telemóvel; sem nenhum, pede a palavra-passe da conta |
| Contador de notas consistente | Batch: nota + `FieldValue.increment` na mesma escrita |

**O que aprendemos:** autenticação com vários fornecedores, modelação de dados por utilizador,
regras de segurança, coordenação Firestore + Storage, plugins nativos e arquitetura em camadas.

## 9. Melhorias futuras e limitações

- Notas de voz e localização GPS nas notas.
- Notificações locais (lembretes de estudo).
- Partilhar notas com colegas.
- Pesquisa de texto completo no conteúdo (requer um serviço como Algolia).
- **Limitações:** a pesquisa no servidor procura só o início do título; o desbloqueio
  biométrico não é guardado entre aberturas do ecrã; o Storage exige o plano Blaze.

## 10. Créditos

- [ZenQuotes API](https://zenquotes.io) — citações (gratuita, sem chave).
- [FlutterFire](https://firebase.flutter.dev) — documentação Firebase para Flutter.
- Documentação dos pacotes em [pub.dev](https://pub.dev): image_picker, local_auth, flutter_markdown_plus, shared_preferences.
- Ícones: Material Icons.
