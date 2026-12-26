import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/controllers/app_controller.dart';
import '../../../core/services/tts_service.dart';
import '../controllers/bible_controller.dart';

class AudioSettingsSheet extends StatefulWidget {
  const AudioSettingsSheet({super.key});

  static void show(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AudioSettingsSheet(),
    );
  }

  static String formatSleepTimer(int seconds) {
    if (seconds < 0) return 'Ch end';
    final mins = seconds ~/ 60;
    final secs = seconds % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  @override
  State<AudioSettingsSheet> createState() => _AudioSettingsSheetState();
}

class _AudioSettingsSheetState extends State<AudioSettingsSheet> {
  static const List<({String label, double rate})> _speedOptions = [
    (label: '0.5x', rate: 0.2),
    (label: '0.75x', rate: 0.3),
    (label: '1.0x', rate: 0.5),
    (label: '1.25x', rate: 0.6),
    (label: '1.5x', rate: 0.7),
    (label: '1.75x', rate: 0.8),
    (label: '2.0x', rate: 0.9),
  ];

  static const List<({String label, int minutes})> _timerOptions = [
    (label: 'Off', minutes: 0),
    (label: 'End of chapter', minutes: -1),
    (label: '10 min', minutes: 10),
    (label: '15 min', minutes: 15),
    (label: '30 min', minutes: 30),
    (label: '45 min', minutes: 45),
    (label: '60 min', minutes: 60),
  ];

  late final Future<List<Map<String, String>>> _voicesFuture;

  @override
  void initState() {
    super.initState();
    _voicesFuture = TtsService().getEnglishVoices();
  }

  @override
  Widget build(BuildContext context) {
    final appController = Get.find<AppController>();
    final bibleController = Get.find<BibleController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = appController.activeThemeColor;

    return Material(
      color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.82,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Obx(() {
              final currentRate = bibleController.audioSpeechRate.value;
              final currentPitch = bibleController.audioPitch.value;
              final autoAdvance = bibleController.audioAutoAdvance.value;
              final sleepRemaining =
                  bibleController.sleepTimerRemainingSeconds.value;
              final activeVoice = bibleController.audioVoiceName.value;

              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white24 : Colors.black12,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Audio Settings',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        tooltip: 'Close',
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Playback Speed',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _speedOptions.map((opt) {
                      final selected = (currentRate - opt.rate).abs() < 0.05;
                      return ChoiceChip(
                        label: Text(opt.label),
                        selected: selected,
                        selectedColor: accent.withValues(alpha: 0.2),
                        onSelected: (_) =>
                            bibleController.setAudioRate(opt.rate),
                      );
                    }).toList(growable: false),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Voice Pitch: ${currentPitch.toStringAsFixed(2)}x',
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  Semantics(
                    label: 'Voice pitch',
                    child: Slider(
                      value: currentPitch.clamp(0.7, 1.3),
                      min: 0.7,
                      max: 1.3,
                      divisions: 12,
                      activeColor: accent,
                      label: '${currentPitch.toStringAsFixed(2)}x',
                      onChanged: (v) => bibleController.setAudioPitch(v),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Auto-advance chapters'),
                    subtitle: const Text(
                        'Keep reading into the next chapter when this one finishes'),
                    value: autoAdvance,
                    activeThumbColor: accent,
                    onChanged: bibleController.setAudioAutoAdvance,
                  ),
                  const Divider(height: 24),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Sleep Timer',
                          style: TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 14),
                        ),
                      ),
                      if (sleepRemaining != 0)
                        Text(
                          AudioSettingsSheet.formatSleepTimer(sleepRemaining),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: accent,
                            fontSize: 13,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _timerOptions.map((opt) {
                      final selected =
                          (opt.minutes == 0 && sleepRemaining == 0) ||
                              (opt.minutes == -1 && sleepRemaining == -1) ||
                              (opt.minutes > 0 &&
                                  sleepRemaining > 0 &&
                                  ((sleepRemaining + 59) ~/ 60) == opt.minutes);
                      return ChoiceChip(
                        label: Text(opt.label),
                        selected: selected,
                        selectedColor: accent.withValues(alpha: 0.2),
                        onSelected: (_) =>
                            bibleController.setSleepTimerMinutes(opt.minutes),
                      );
                    }).toList(growable: false),
                  ),
                  const Divider(height: 24),
                  const Text(
                    'Voice',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  FutureBuilder<List<Map<String, String>>>(
                    future: _voicesFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return Text(
                          'Loading available voices...',
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark
                                ? Colors.grey.shade400
                                : Colors.grey.shade700,
                          ),
                        );
                      }
                      final voices = snapshot.data ?? const [];
                      if (voices.isEmpty) {
                        return Text(
                          'Using your device default speech voice.',
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark
                                ? Colors.grey.shade400
                                : Colors.grey.shade700,
                          ),
                        );
                      }
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ChoiceChip(
                            label: const Text('System Default'),
                            selected: activeVoice.isEmpty,
                            selectedColor: accent.withValues(alpha: 0.2),
                            onSelected: (_) =>
                                bibleController.setAudioVoice(null),
                          ),
                          ...voices.take(12).map((voice) {
                            final name = voice['name'] ?? '';
                            final locale = voice['locale'] ?? '';
                            return ChoiceChip(
                              label: Text('$name ($locale)'),
                              selected: activeVoice == name,
                              selectedColor: accent.withValues(alpha: 0.2),
                              onSelected: (_) =>
                                  bibleController.setAudioVoice(voice),
                            );
                          }),
                        ],
                      );
                    },
                  ),
                ],
              );
            }),
          ),
        ),
      ),
    );
  }
}
