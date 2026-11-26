import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'config/app_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/cart_provider.dart';
import 'providers/theme_provider.dart';
import 'screens/auth/login_screen.dart';
import 'screens/main_shell.dart';
import 'screens/splash_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final theme = ThemeProvider();
  final cart = CartProvider();
  await Future.wait([theme.load(), cart.load()]);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()..bootstrap()),
        ChangeNotifierProvider.value(value: cart),
        ChangeNotifierProvider.value(value: theme),
      ],
      child: const FoodExpressApp(),
    ),
  );
}

class FoodExpressApp extends StatelessWidget {
  const FoodExpressApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeMode = context.watch<ThemeProvider>().mode;
    final status = context.watch<AuthProvider>().status;

    return MaterialApp(
      title: 'FoodExpress',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      home: switch (status) {
        AuthStatus.unknown => const SplashScreen(),
        AuthStatus.signedOut => const LoginScreen(),
        AuthStatus.signedIn => const MainShell(),
      },
    );
  }
}
