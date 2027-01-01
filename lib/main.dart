import 'package:flutter/material.dart';
import 'home/home_screen.dart';
import 'services/calibration_service.dart';
import 'services/currency_service.dart';
import 'services/rating_service.dart';
import 'services/storage_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await StorageService.instance.init();
  await CurrencyService.instance.init();
  await RatingService.instance.init();
  await CalibrationService.instance.init();
  runApp(const PuzzleCollectionApp());
}

class PuzzleCollectionApp extends StatefulWidget {
  const PuzzleCollectionApp({super.key});

  @override
  State<PuzzleCollectionApp> createState() => _PuzzleCollectionAppState();
}

class _PuzzleCollectionAppState extends State<PuzzleCollectionApp> {
  final ThemeController _themeController = ThemeController();

  @override
  void initState() {
    super.initState();
    _themeController.loadFromStorage();
  }

  @override
  void dispose() {
    _themeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _themeController,
      builder: (context, _) {
        return MaterialApp(
          title: '谜题集',
          debugShowCheckedModeBanner: false,
          themeMode: _themeController.themeMode,
          theme: _themeController.buildTheme(Brightness.light),
          darkTheme: _themeController.buildTheme(Brightness.dark),
          home: HomeScreen(themeController: _themeController),
        );
      },
    );
  }
}
