import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'providers/providers.dart';
import 'screens/auth_screens.dart';
import 'models/models.dart';
import 'screens/business/craftsman_app.dart';
import 'screens/business/designer_app.dart';
import 'screens/business/store_app.dart';
import 'screens/shell.dart';
import 'services/firebase_services.dart';
import 'theme/app_theme.dart';
import 'widgets/common.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent));
  String? initError;
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  } catch (e) {
    initError = '$e';
  }
  if (initError != null) {
    runApp(_ConfigErrorApp(initError));
    return;
  }
  final db = DbService();
  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => SessionProvider(AuthService(), db)),
      ChangeNotifierProvider(create: (_) => CatalogProvider(db)),
    ],
    child: const GadedlyApp(),
  ));
}

class GadedlyApp extends StatelessWidget {
  const GadedlyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Gadedly',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const AuthGate(),
      );
}

/// Shows splash → onboarding/login or the main app depending on Firebase Auth state.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<SessionProvider>();
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 600),
      child: !s.ready
          ? const SplashScreen()
          : s.user == null
              ? const WelcomeScreen()
              : !s.profileLoaded
                  ? const SplashScreen()
                  : switch (s.isBusiness ? s.role : Roles.customer) {
                      Roles.store => StoreShell(key: ValueKey('store-${s.linkedId}')),
                      Roles.craftsman => CraftsmanShell(key: ValueKey('craft-${s.linkedId}')),
                      Roles.designer => DesignerShell(key: ValueKey('designer-${s.linkedId}')),
                      _ => const MainShell(),
                    },
    );
  }
}

class _ConfigErrorApp extends StatelessWidget {
  final String error;
  const _ConfigErrorApp(this.error);
  @override
  Widget build(BuildContext context) => MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: EmptyState(icon: Icons.cloud_off_rounded, title: 'Couldn’t connect to Firebase', text: error.replaceFirst('Unsupported operation: ', '')),
        ),
      );
}
