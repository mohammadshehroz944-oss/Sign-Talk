// Keep the SDK Material import compatible with Flutter 3.38+ installations.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../app.dart';
import '../theme/app_theme.dart';
import '../ui/brand.dart';
import '../ui/components.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.preferences});
  final AppPreferences preferences;
  @override
  Widget build(BuildContext context) => PageBody(
    child: ListenableBuilder(
      listenable: preferences,
      builder: (context, _) => ListView(
        children: [
          const PageHeading('Settings'),
          const SizedBox(height: 16),
          _section('APPEARANCE'),
          SignCard(
            borderColor: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.75),
            child: Row(
              children: [
                const _TileIcon(Icons.dark_mode_outlined),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Dark Mode',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        preferences.dark
                            ? 'Dark theme enabled'
                            : 'Light theme enabled',
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: preferences.dark,
                  activeThumbColor: SignColors.teal,
                  onChanged: (value) async {
                    try {
                      await preferences.setDark(value);
                    } catch (_) {
                      if (context.mounted) {
                        showMessage(
                          context,
                          'Theme changed, but could not be saved.',
                        );
                      }
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          _section('ACCOUNT'),
          SignCard(
            borderColor: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.75),
            onTap: () => showDialog<void>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('No account connected'),
                content: const Text(
                  'This restored copy works locally. Your original account service has not been recovered, so there is no active account to log out of.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('OK'),
                  ),
                ],
              ),
            ),
            child: Row(
              children: [
                const _TileIcon(Icons.logout_rounded, color: Color(0xffef565e)),
                const SizedBox(width: 14),
                const Expanded(
                  child: Text(
                    'Log out',
                    style: TextStyle(color: Color(0xffef565e), fontSize: 17),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          _section('ABOUT'),
          SignCard(
            borderColor: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.75),
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _about(context, Icons.apps_rounded, 'App', 'Sign Talk'),
                Divider(
                  height: 1,
                  indent: 62,
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.75),
                ),
                _about(context, Icons.tag_rounded, 'Version', '1.0.0'),
                Divider(
                  height: 1,
                  indent: 62,
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.75),
                ),
                _about(
                  context,
                  Icons.shield_outlined,
                  'Build',
                  'Reconstructed',
                ),
              ],
            ),
          ),
          const SizedBox(height: 45),
          const Center(child: SignLogo(size: 54)),
          const SizedBox(height: 14),
          const Center(
            child: Text(
              'Sign Talk',
              style: TextStyle(color: SignColors.muted, letterSpacing: 2),
            ),
          ),
          const SizedBox(height: 6),
          const Center(child: Text('v1.0.0')),
          const SizedBox(height: 40),
        ],
      ),
    ),
  );

  Widget _section(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(
      text,
      style: const TextStyle(
        color: SignColors.muted,
        letterSpacing: 1.8,
        fontSize: 12,
      ),
    ),
  );
  Widget _about(
    BuildContext context,
    IconData icon,
    String label,
    String value,
  ) => Padding(
    padding: const EdgeInsets.all(14),
    child: Row(
      children: [
        _TileIcon(icon),
        const SizedBox(width: 14),
        Text(label, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(width: 12),
        Expanded(child: Text(value, textAlign: TextAlign.right)),
      ],
    ),
  );
}

class _TileIcon extends StatelessWidget {
  const _TileIcon(this.icon, {this.color});
  final IconData icon;
  final Color? color;
  @override
  Widget build(BuildContext context) => Container(
    width: 34,
    height: 34,
    decoration: BoxDecoration(
      color:
          color?.withValues(alpha: 0.09) ??
          Theme.of(context).scaffoldBackgroundColor,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Icon(
      icon,
      color: color ?? Theme.of(context).colorScheme.onSurfaceVariant,
      size: 23,
    ),
  );
}
