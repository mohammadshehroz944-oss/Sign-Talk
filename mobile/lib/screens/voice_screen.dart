import 'dart:async';
// Keep the SDK Material import compatible with Flutter 3.38+ installations.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../theme/app_theme.dart';
import '../ui/components.dart';

/// Proposed screen: only the Voice to Text home card was present in screenshots.
class VoiceScreen extends StatefulWidget {
  const VoiceScreen({super.key});
  @override
  State<VoiceScreen> createState() => _VoiceScreenState();
}

class _VoiceScreenState extends State<VoiceScreen> with WidgetsBindingObserver {
  final _speech = SpeechToText();
  String _text = '', _status = 'Tap the microphone to begin.';
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) unawaited(_speech.cancel());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_speech.cancel());
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (_speech.isListening) {
        await _speech.stop();
        return;
      }
      final available = await _speech.initialize(
        options: [SpeechToText.androidNoBluetooth],
        onStatus: (_) {
          if (mounted) {
            setState(
              () => _status = _speech.isListening
                  ? 'Listening…'
                  : 'Tap to speak again.',
            );
          }
        },
        onError: (e) {
          if (mounted) {
            setState(() => _status = 'Speech recognition: ${e.errorMsg}');
          }
        },
      );
      if (!mounted) return;
      if (!available) {
        setState(
          () => _status =
              'Speech recognition is unavailable. Check microphone permission and your Android speech service.',
        );
        return;
      }
      await _speech.listen(
        onResult: (result) {
          if (mounted) setState(() => _text = result.recognizedWords);
        },
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: true,
          listenFor: const Duration(seconds: 30),
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => _status = 'Could not start the microphone. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PageBody(
    child: ListView(
      children: [
        const PageHeading(
          'Voice to Text',
          subtitle: 'Speak and see your words',
        ),
        const SizedBox(height: 40),
        Center(
          child: IconButton.filled(
            onPressed: _busy ? null : _toggle,
            tooltip: _speech.isListening ? 'Stop listening' : 'Start listening',
            style: IconButton.styleFrom(
              backgroundColor: SignColors.teal,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.all(28),
            ),
            icon: Icon(
              _speech.isListening ? Icons.stop_rounded : Icons.mic_none_rounded,
              size: 44,
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text(_status, textAlign: TextAlign.center),
        const SizedBox(height: 32),
        SignCard(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 150),
            child: SelectableText(
              _text.isEmpty ? 'Your spoken words will appear here…' : _text,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
        ),
        const SizedBox(height: 16),
        TextButton.icon(
          onPressed: () => setState(() => _text = ''),
          icon: const Icon(Icons.clear_all),
          label: const Text('Clear'),
        ),
        const Text(
          'Uses your Android speech service, which may need an internet connection. Sign interpretation runs on your device.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
      ],
    ),
  );
}
