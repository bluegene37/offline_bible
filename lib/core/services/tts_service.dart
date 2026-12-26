import 'dart:async';
import 'dart:io' show Platform;

// Gene - Dec, 25, 2026: guard Platform.isIOS with kIsWeb so Web TTS init does not throw
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_tts/flutter_tts.dart';

enum TtsState { playing, stopped, paused }

class TtsService {
  static final TtsService _instance = TtsService._internal();
  factory TtsService() => _instance;
  TtsService._internal();

  FlutterTts? _flutterTts;
  TtsState _ttsState = TtsState.stopped;
  double _speechRate = 0.5; // Default flutter_tts rate
  // Gene - Dec, 26, 2026: make pitch configurable and add natural chapter-end callback for auto-advance
  // final double _pitch = 1.0;
  double _pitch = 1.0;
  int _currentVerseIndex = 0;
  List<String> _currentVersesText = [];
  void Function(int index)? _onVerseChanged;
  void Function(TtsState state)? _onStateChanged;
  void Function()? _onChapterCompleted;

  TtsState get state => _ttsState;
  bool get isPlaying => _ttsState == TtsState.playing;
  bool get isPaused => _ttsState == TtsState.paused;
  bool get isStopped => _ttsState == TtsState.stopped;
  double get speechRate => _speechRate;
  double get pitch => _pitch;
  int get currentVerseIndex => _currentVerseIndex;

  Future<void> init() async {
    if (_flutterTts != null) {
      return;
    }
    _flutterTts = FlutterTts();

    // Gene - Dec, 26, 2026: guard native TTS setup calls so headless or unsupported platforms degrade safely
    try {
      // Gene - Dec, 25, 2026: skip Platform.isIOS check on Web
      // if (Platform.isIOS) {
      if (!kIsWeb && Platform.isIOS) {
        // Without a shared session in the playback category, iOS silences TTS
        // the moment the app leaves the foreground or the screen locks.
        await _flutterTts!.setSharedInstance(true);
        await _flutterTts!.setIosAudioCategory(
          IosTextToSpeechAudioCategory.playback,
          [
            IosTextToSpeechAudioCategoryOptions.allowBluetooth,
            IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
            IosTextToSpeechAudioCategoryOptions.allowAirPlay,
          ],
          IosTextToSpeechAudioMode.spokenAudio,
        );
      }

      await _flutterTts!.setLanguage("en-US");
      await _flutterTts!.setSpeechRate(_speechRate);
      await _flutterTts!.setPitch(_pitch);

      _flutterTts!.setCompletionHandler(() {
        _onSpeechCompleted();
      });

      _flutterTts!.setErrorHandler((msg) {
        _updateState(TtsState.stopped);
      });
    } catch (_) {
      // Native TTS plugin is unavailable in this environment.
    }
  }

  void _updateState(TtsState newState) {
    _ttsState = newState;
    _onStateChanged?.call(_ttsState);
  }

  // Gene - Dec, 26, 2026: fire onChapterCompleted when the last verse finishes naturally
  // void _onSpeechCompleted() {
  //   if (_ttsState == TtsState.playing &&
  //       _currentVerseIndex + 1 < _currentVersesText.length) {
  //     _currentVerseIndex++;
  //     _onVerseChanged?.call(_currentVerseIndex);
  //     _speakCurrentVerse();
  //   } else {
  //     _updateState(TtsState.stopped);
  //     _currentVerseIndex = 0;
  //   }
  // }
  void _onSpeechCompleted() {
    if (_ttsState == TtsState.playing &&
        _currentVerseIndex + 1 < _currentVersesText.length) {
      _currentVerseIndex++;
      _onVerseChanged?.call(_currentVerseIndex);
      _speakCurrentVerse();
    } else {
      final reachedEnd = _ttsState == TtsState.playing &&
          _currentVersesText.isNotEmpty &&
          _currentVerseIndex + 1 >= _currentVersesText.length;
      _updateState(TtsState.stopped);
      _currentVerseIndex = 0;
      if (reachedEnd) {
        _onChapterCompleted?.call();
      }
    }
  }

  // Gene - Dec, 26, 2026: accept optional onChapterCompleted callback on speakVerses
  // Future<void> speakVerses({
  //   required List<String> versesText,
  //   int startIndex = 0,
  //   void Function(int index)? onVerseChanged,
  //   void Function(TtsState state)? onStateChanged,
  // }) async {
  Future<void> speakVerses({
    required List<String> versesText,
    int startIndex = 0,
    void Function(int index)? onVerseChanged,
    void Function(TtsState state)? onStateChanged,
    void Function()? onChapterCompleted,
  }) async {
    await init();
    if (versesText.isEmpty) {
      return;
    }

    _currentVersesText = versesText;
    _currentVerseIndex =
        (startIndex >= 0 && startIndex < versesText.length) ? startIndex : 0;
    _onVerseChanged = onVerseChanged;
    _onStateChanged = onStateChanged;
    _onChapterCompleted = onChapterCompleted;

    _onVerseChanged?.call(_currentVerseIndex);
    _updateState(TtsState.playing);
    await _speakCurrentVerse();
  }

  Future<void> _speakCurrentVerse() async {
    if (_flutterTts == null ||
        _currentVerseIndex >= _currentVersesText.length) {
      return;
    }
    final text = _currentVersesText[_currentVerseIndex];
    if (text.trim().isEmpty) {
      _onSpeechCompleted();
      return;
    }
    await _flutterTts!.speak(text);
  }

  Future<void> pause() async {
    if (_flutterTts != null && _ttsState == TtsState.playing) {
      await _flutterTts!.pause();
      _updateState(TtsState.paused);
    }
  }

  Future<void> resume() async {
    if (_flutterTts != null && _ttsState == TtsState.paused) {
      _updateState(TtsState.playing);
      await _speakCurrentVerse();
    }
  }

  Future<void> stop() async {
    if (_flutterTts != null) {
      await _flutterTts!.stop();
      _updateState(TtsState.stopped);
      _currentVerseIndex = 0;
    }
  }

  // Gene - Dec, 26, 2026: catch MissingPluginException when adjusting TTS rate or pitch on headless/unsupported hosts
  // Future<void> setRate(double rate) async {
  //   _speechRate = rate;
  //   if (_flutterTts != null) {
  //     await _flutterTts!.setSpeechRate(rate);
  //   }
  // }
  Future<void> setRate(double rate) async {
    _speechRate = rate;
    if (_flutterTts != null) {
      try {
        await _flutterTts!.setSpeechRate(rate);
      } catch (_) {}
    }
  }

  // Gene - Dec, 26, 2026: support pitch adjustments and listing/selecting offline English voices
  Future<void> setPitch(double pitch) async {
    _pitch = pitch.clamp(0.7, 1.3);
    if (_flutterTts != null) {
      try {
        await _flutterTts!.setPitch(_pitch);
      } catch (_) {}
    }
  }

  Future<List<Map<String, String>>> getEnglishVoices() async {
    try {
      await init();
      final dynamic raw = await _flutterTts?.getVoices;
      if (raw is! List) return const <Map<String, String>>[];
      final voices = <Map<String, String>>[];
      final seen = <String>{};
      for (final entry in raw) {
        if (entry is! Map) continue;
        final name = entry['name']?.toString().trim() ?? '';
        final locale = entry['locale']?.toString().trim() ?? '';
        if (name.isEmpty || !locale.toLowerCase().startsWith('en')) continue;
        if (seen.add('$name|$locale')) {
          voices.add({'name': name, 'locale': locale});
        }
      }
      voices.sort((a, b) => a['name']!.compareTo(b['name']!));
      return voices;
    } catch (_) {
      return const <Map<String, String>>[];
    }
  }

  Future<void> setVoice(Map<String, String>? voice) async {
    try {
      await init();
      if (voice == null) {
        await _flutterTts?.setLanguage('en-US');
        return;
      }
      await _flutterTts?.setVoice(voice);
    } catch (_) {
      // Ignore on engines that do not support explicit voice switching.
    }
  }

  void dispose() {
    stop();
  }
}
