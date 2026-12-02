// Keep the SDK Material import compatible with Flutter 3.38+ installations.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../app.dart';
import '../theme/app_theme.dart';
import '../ui/brand.dart';
import '../ui/components.dart';
import 'alphabet_screen.dart';
import 'interpreter_screen.dart';
import 'settings_screen.dart';
import 'voice_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.preferences});
  final AppPreferences preferences;
  void _open(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  @override
  Widget build(BuildContext context) => PageBody(
    child: ListView(
      children: [
        const SizedBox(height: 22),
        Row(
          children: [
            const SignLogo(size: 38),
            const SizedBox(width: 12),
            Text('Sign Talk', style: Theme.of(context).textTheme.titleLarge),
            const Spacer(),
            IconButton.outlined(
              tooltip: 'Settings',
              onPressed: () =>
                  _open(context, SettingsScreen(preferences: preferences)),
              style: IconButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.settings_outlined),
            ),
          ],
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Flexible(
              child: Text(
                'Hello, Shehroz',
                style: Theme.of(
                  context,
                ).textTheme.headlineLarge?.copyWith(fontSize: 27),
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.waving_hand_rounded,
              color: Color(0xffffcd42),
              size: 30,
            ),
          ],
        ),
        const SizedBox(height: 26),
        Container(
          decoration: BoxDecoration(
            gradient: SignColors.gradient,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: () => _open(context, const InterpreterScreen()),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    const SignLogo(size: 66),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.19),
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.circle,
                                  size: 6,
                                  color: Colors.white,
                                ),
                                SizedBox(width: 5),
                                Text(
                                  'LIVE',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    letterSpacing: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Live Interpreter',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 7),
                          const Text(
                            'Real-time sign language recognition',
                            style: TextStyle(
                              color: Color(0xffd3e9f5),
                              fontSize: 12,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () =>
                                _open(context, const InterpreterScreen()),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.15,
                              ),
                              side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.4),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: const Icon(
                              Icons.play_arrow_rounded,
                              size: 18,
                            ),
                            label: const Text('Start'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 30),
        const Text(
          'MORE FEATURES',
          style: TextStyle(
            fontSize: 11,
            letterSpacing: 1.6,
            color: SignColors.muted,
          ),
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _FeatureCard(
                  title: 'Sign Alphabet',
                  subtitle: 'Browse A–Z signs',
                  icon: Icons.abc_rounded,
                  color: SignColors.purple,
                  onTap: () => _open(context, const AlphabetScreen()),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _FeatureCard(
                  title: 'Voice to Text',
                  subtitle: 'Speak and see your words',
                  icon: Icons.mic_none_rounded,
                  color: const Color(0xff3d9be9),
                  onTap: () => _open(context, const VoiceScreen()),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 32),
      ],
    ),
  );
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });
  final String title, subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => SignCard(
    onTap: onTap,
    padding: const EdgeInsets.all(16),
    color: Theme.of(context).brightness == Brightness.dark
        ? (color == SignColors.purple
              ? const Color(0xff241631)
              : const Color(0xff0b1a2a))
        : Color.alphaBlend(
            color.withValues(alpha: 0.09),
            Theme.of(context).colorScheme.surface,
          ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.13),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: color, size: 22),
        ),
        const SizedBox(height: 32),
        Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontSize: 15),
        ),
        const SizedBox(height: 7),
        Text(subtitle, style: const TextStyle(fontSize: 12, height: 1.5)),
      ],
    ),
  );
}
