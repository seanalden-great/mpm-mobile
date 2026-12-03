// import 'package:flutter/material.dart';
// import 'package:mpm_mobile/screens/main_shell.dart';
// import 'package:provider/provider.dart';
// import '../../core/providers/auth_provider.dart';
// import '../../core/providers/language_provider.dart';
// import 'screens/auth/login_screen.dart';
// import 'screens/dashboard/dashboard_screen.dart';

// void main() async {
//   WidgetsFlutterBinding.ensureInitialized();

//   final authProvider = AuthProvider();
//   final langProvider = LanguageProvider();
//   await Future.wait([authProvider.init(), langProvider.loadSavedLocale()]);

//   runApp(
//     MultiProvider(
//       providers: [
//         ChangeNotifierProvider.value(value: authProvider),
//         ChangeNotifierProvider.value(value: langProvider),
//       ],
//       child: const MpmErpApp(),
//     ),
//   );
// }

// class MpmErpApp extends StatelessWidget {
//   const MpmErpApp({super.key});

//   @override
//   Widget build(BuildContext context) {
//     final auth = context.watch<AuthProvider>();

//     return MaterialApp(
//       title: 'MPM Mobile',
//       debugShowCheckedModeBanner: false,
//       theme: ThemeData(
//         useMaterial3: true,
//         colorSchemeSeed: const Color(0xFF2563EB),
//         scaffoldBackgroundColor: const Color(0xFFF8FAFC),
//       ),
//       // home: auth.isAuthenticated
//       //     ? const DashboardScreen()
//       //     : const LoginScreen(),

//       home: auth.isAuthenticated ? const MainShell() : const LoginScreen(),
//     );
//   }
// }

// lib/main.dart
import 'package:flutter/material.dart';
import 'package:mpm_mobile/screens/main_shell.dart';
import 'package:mpm_mobile/widgets/idle_logout_wrapper.dart';
import 'package:provider/provider.dart';
import 'core/providers/auth_provider.dart';
import 'core/providers/language_provider.dart';
import 'screens/auth/login_screen.dart';

final GlobalKey<ScaffoldMessengerState> rootScaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final authProvider = AuthProvider();
  final langProvider = LanguageProvider();
  await Future.wait([authProvider.init(), langProvider.loadSavedLocale()]);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: authProvider),
        ChangeNotifierProvider.value(value: langProvider),
      ],
      child: const MpmErpApp(),
    ),
  );
}

class MpmErpApp extends StatelessWidget {
  const MpmErpApp({super.key});

  static const int idleTimeoutMinutes = 15; // Ubah sesuai kebutuhan

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return MaterialApp(
      title: 'MPM Mobile',
      scaffoldMessengerKey: rootScaffoldMessengerKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF2563EB),
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),
      ),
      home: auth.isAuthenticated
          ? IdleLogoutWrapper(
              timeout: const Duration(minutes: idleTimeoutMinutes),
              onTimeout: () {
                rootScaffoldMessengerKey.currentState?.showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Sesi berakhir. Anda otomatis keluar karena tidak ada aktivitas selama $idleTimeoutMinutes menit.',
                    ),
                    backgroundColor: Color(0xFF2563EB),
                    behavior: SnackBarBehavior.floating,
                    duration: Duration(seconds: 5),
                  ),
                );
              },
              child: const MainShell(),
            )
          : const LoginScreen(),
    );
  }
}