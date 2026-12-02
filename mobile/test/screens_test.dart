import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sign_talk/app.dart';
import 'package:sign_talk/camera/interpreter_session.dart';
import 'package:sign_talk/screens/alphabet_screen.dart';
import 'package:sign_talk/screens/home_screen.dart';
import 'package:sign_talk/screens/interpreter_screen.dart';
import 'package:sign_talk/screens/settings_screen.dart';
import 'package:sign_talk/screens/splash_screen.dart';
import 'package:sign_talk/theme/app_theme.dart';

class MemoryPreferences extends AppPreferences {
  MemoryPreferences() : super((_) async {}, true);
  @override
  Future<void> setDark(bool value) async {
    dark = value;
    notifyListeners();
  }
}

// Presentation-only test double. Never used by the application or inference.
class PausedSession extends InterpreterSession {
  PausedSession() {
    status = SessionStatus.paused;
  }
  @override
  Future<void> setActive(bool active, {bool force = false}) async {}
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    // Load the SDK's actual fonts for visual review rather than the Ahem test font.
    final configFile = File('.dart_tool/package_config.json').absolute;
    final config = jsonDecode(await configFile.readAsString()) as Map;
    final flutter = (config['packages'] as List).cast<Map>().firstWhere(
      (p) => p['name'] == 'flutter',
    );
    final packageDir = Directory.fromUri(
      configFile.uri.resolve(flutter['rootUri'] as String),
    );
    final sdk = packageDir.parent.parent;
    final font = File(
      '${sdk.path}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
    );
    if (await font.exists()) {
      final loader = FontLoader('Roboto')
        ..addFont(Future.value(ByteData.sublistView(await font.readAsBytes())));
      await loader.load();
    }
    final icons = File(
      '${sdk.path}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    final iconLoader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(await icons.readAsBytes())));
    await iconLoader.load();
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter_tts'),
      (_) async => 1,
    );
  });

  for (final width in [360.0, 320.0]) {
    testWidgets('home, settings, and alphabet fit a $width-wide phone', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final preferences = MemoryPreferences();
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: signTheme(Brightness.dark),
          home: HomeScreen(preferences: preferences),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Sign Alphabet'));
      await tester.pumpAndSettle();
      expect(find.text('ASL A–Z Reference'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(preferences.dark, isFalse);
      expect(find.text('Light theme enabled'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'paused interpreter shows both models without manual Space control',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: signTheme(Brightness.dark),
          home: InterpreterScreen(session: PausedSession()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Camera paused'), findsOneWidget);
      expect(find.text('Space'), findsNothing);
      await tester.tap(find.text('CNN'));
      await tester.pumpAndSettle();
      expect(find.text('FNN · Landmark Model'), findsOneWidget);
      expect(
        find.text('Both models include a trained SPACE class.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<ListTile>(
              find.widgetWithText(ListTile, 'FNN · Landmark Model'),
            )
            .enabled,
        isFalse,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );

  testWidgets('layouts remain usable with enlarged text', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final screen in <Widget>[
      HomeScreen(preferences: MemoryPreferences()),
      SettingsScreen(preferences: MemoryPreferences()),
      const AlphabetScreen(),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: signTheme(Brightness.dark),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.4)),
            child: child!,
          ),
          home: screen,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('render reconstructed screens for manual screenshot review', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final screens = <String, Widget>{
      'home': HomeScreen(preferences: MemoryPreferences()),
      'settings': SettingsScreen(preferences: MemoryPreferences()),
      'alphabet': const AlphabetScreen(),
      'interpreter_paused': InterpreterScreen(session: PausedSession()),
      'splash': SplashScreen(preferences: MemoryPreferences()),
    };
    for (final entry in screens.entries) {
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: signTheme(Brightness.dark),
            home: entry.value,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      // Complete asynchronous asset decoding before capture.
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 150));
      });
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        final out = File('../reports/ui/${entry.key}.png');
        await out.parent.create(recursive: true);
        await out.writeAsBytes(data!.buffer.asUint8List());
        image.dispose();
      });
    }
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  });
}
