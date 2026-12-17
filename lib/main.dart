import 'package:material_ui/material_ui.dart';

import 'screens/login_screen.dart';

void main() {
  runApp(const RrhhApp());
}

class RrhhApp extends StatelessWidget {
  const RrhhApp({super.key});

  @override
  Widget build(BuildContext context) {
    const blue = Color(0xFF079BE5);

    return MaterialApp(
      title: 'RRHH Admin',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: blue,
          primary: blue,
          surface: const Color(0xFFF3F5F8),
        ),
        scaffoldBackgroundColor: const Color(0xFFF3F5F8),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
          filled: true,
          fillColor: Colors.white,
        ),
      ),
      home: const LoginScreen(),
    );
  }
}
