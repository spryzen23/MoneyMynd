import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:moneymynd/xtrascreens/splashscreen.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MoneyMynd',
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(1.0), // Lock text scale to 1.0
          ),
          child: child!,
        );
      },
      theme: ThemeData(
        fontFamilyFallback: const ['AppleColorEmoji'],
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF008B8B)), //Colors.pinkAccent),
        useMaterial3: true,
        snackBarTheme: SnackBarThemeData(
          contentTextStyle: TextStyle(fontFamily: "Montserrat_500"),
        ),
        textTheme: const TextTheme(
          displayMedium: TextStyle(fontFamily: "Montserrat_400"), // Year picker
          titleLarge: TextStyle(fontFamily: "Montserrat_400"), // Month picker
          bodyLarge: TextStyle(fontFamily: "Montserrat_400"), // Dates
          bodyMedium: TextStyle(fontFamily: "Montserrat_400"),
          bodySmall: TextStyle(fontFamily: "Montserrat_400"),
          displayLarge: TextStyle(fontFamily: "Montserrat_400"),
          displaySmall: TextStyle(fontFamily: "Montserrat_400"),
          headlineMedium: TextStyle(fontFamily: "Montserrat_400"),
          titleSmall: TextStyle(fontFamily: "Montserrat_400"),
          titleMedium: TextStyle(fontFamily: "Montserrat_400"),
          headlineLarge: TextStyle(fontFamily: "Montserrat_400"),
          headlineSmall: TextStyle(fontFamily: "Montserrat_400"),
          labelLarge: TextStyle(fontFamily: "Montserrat_400"),
          labelSmall: TextStyle(fontFamily: "Montserrat_400"),
          labelMedium: TextStyle(fontFamily: "Montserrat_400"),
        ),
      ),
      home: const MyHomePage(title: 'Flutter Demo Home Page'),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});

  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  @override
  Widget build(BuildContext context) {
    return Splash();
  }
}

