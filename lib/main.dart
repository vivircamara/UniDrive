import 'package:flutter/material.dart';

import 'core/config/supabase_config.dart';
import 'data/repositories/supabase_auth_repository.dart';
import 'data/sources/supabase/auth_data_source.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/auth_route_observer.dart';
import 'features/auth/auth_scope.dart';
import 'screens/cadastro.dart';
import 'screens/conta.dart';
import 'screens/descubra.dart';
import 'screens/historico.dart';
import 'screens/login.dart';
import 'screens/main_shell.dart';
import 'screens/welcome.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseConfig.initialize();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final AuthController _authController;
  late final AuthRouteObserver _authObserver;

  @override
  void initState() {
    super.initState();
    _authController = AuthController(SupabaseAuthRepository(AuthDataSource()));
    _authObserver = AuthRouteObserver(_authController);
  }

  @override
  void dispose() {
    _authObserver.dispose();
    _authController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthScope(
      controller: _authController,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'UniDrive',
        initialRoute: '/',
        navigatorObservers: [_authObserver],
        routes: {
          '/': (context) => const Welcome(),
          '/login': (context) => const Login(),
          '/cadastro': (context) => const Cadastro(),
          '/home': (context) => const MainShell(),
          '/descubra': (context) => const Descubra(),
          '/historico': (context) => const Historico(),
          '/conta': (context) => const Conta(),
        },
      ),
    );
  }
}
