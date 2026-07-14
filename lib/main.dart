import 'package:flutter/material.dart';
import 'package:zihin_notu/theme.dart';
import 'package:zihin_notu/screens/home_page.dart';
import 'package:zihin_notu/screens/login_page.dart';
import 'package:zihin_notu/services/auth_service.dart';
import 'package:zihin_notu/services/storage_service.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:zihin_notu/models/note_adapter.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('Firebase initialization failed: $e');
  }
  await Hive.initFlutter();
  Hive.registerAdapter(NoteAdapter());
  await initializeDateFormatting('tr_TR', null);
  
  final authService = AuthService();
  final currentUserEmail = await authService.getCurrentUserEmail();

  final storage = StorageService();
  final savedTheme = await storage.getThemeMode();
  ThemeMode initialThemeMode;
  if (savedTheme == 'light') {
    initialThemeMode = ThemeMode.light;
  } else if (savedTheme == 'dark') {
    initialThemeMode = ThemeMode.dark;
  } else {
    initialThemeMode = ThemeMode.system;
  }
  MyApp.themeNotifier.value = initialThemeMode;

  runApp(MyApp(initialUserEmail: currentUserEmail));
}

class MyApp extends StatelessWidget {
  final String? initialUserEmail;
  static final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.system);

  const MyApp({super.key, this.initialUserEmail});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (_, ThemeMode currentMode, __) {
        return MaterialApp(
          title: 'Zihin Notu',
          debugShowCheckedModeBanner: false,
          theme: lightTheme,
          darkTheme: darkTheme,
          themeMode: currentMode,
          home: initialUserEmail != null 
              ? HomePage(userId: initialUserEmail!) 
              : const LoginPage(),
        );
      },
    );
  }
}

