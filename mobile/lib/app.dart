// Keep the SDK Material import compatible with Flutter 3.38+ installations.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/splash_screen.dart';
import 'theme/app_theme.dart';

class AppPreferences extends ChangeNotifier {
  AppPreferences(this._saveDark, this.dark);
  final Future<void> Function(bool) _saveDark;
  bool dark;

  static Future<AppPreferences> load() async {
    final store = SharedPreferencesAsync();
    bool dark = true;
    try {
      dark = await store.getBool('dark_mode') ?? true;
    } catch (_) {
      /* Dark is the original default. */
    }
    return AppPreferences((value) => store.setBool('dark_mode', value), dark);
  }

  Future<void> setDark(bool value) async {
    dark = value;
    notifyListeners();
    await _saveDark(value);
  }
}

class SignTalkApp extends StatelessWidget {
  const SignTalkApp({super.key, required this.preferences});
  final AppPreferences preferences;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: preferences,
    builder: (context, _) => MaterialApp(
      title: 'Sign Talk',
      debugShowCheckedModeBanner: false,
      theme: signTheme(Brightness.light),
      darkTheme: signTheme(Brightness.dark),
      themeMode: preferences.dark ? ThemeMode.dark : ThemeMode.light,
      home: SplashScreen(preferences: preferences),
    ),
  );
}
