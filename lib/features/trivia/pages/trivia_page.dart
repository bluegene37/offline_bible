import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/controllers/app_controller.dart';
import '../../../core/services/storage_service.dart';
import '../../bible/services/bible_service.dart';
import '../../bible/services/verse_of_the_day_service.dart';
import '../services/bible_trivia_quiz_service.dart';
import '../services/bible_trivia_service.dart';

// Gene - Dec, 20, 2026: trivia screen showing Bible stats, records, and facts
// class TriviaPage extends StatefulWidget {
//   final BibleTriviaSnapshot? initialSnapshot;
//   final void Function(VerseReference ref)? onOpenReference;
//
//   const TriviaPage({
//     super.key,
//     this.initialSnapshot,
//     this.onOpenReference,
//   });
//
//   @override
//   State<TriviaPage> createState() => _TriviaPageState();
// }
// Gene - Dec, 23, 2026: accept optional quiz questions and seed for offline quiz mode and tests
class TriviaPage extends StatefulWidget {
  final BibleTriviaSnapshot? initialSnapshot;
  final void Function(VerseReference ref)? onOpenReference;
  final List<TriviaQuizQuestion>? initialQuizQuestions;
  final int? quizRandomSeed;

  const TriviaPage({
    super.key,
    this.initialSnapshot,
    this.onOpenReference,
    this.initialQuizQuestions,
    this.quizRandomSeed,
  });

  @override
  State<TriviaPage> createState() => _TriviaPageState();
}

// Gene - Dec, 26, 2026: add Endless, 10-Question Sprint, and Timed Blitz quiz modes
enum _QuizMode {
  endless('Endless'),
  sprint('10-Q Sprint'),
  blitz('Timed Blitz');

  final String label;
  const _QuizMode(this.label);
}

class _TriviaPageState extends State<TriviaPage> {
  static const int _collapseThreshold = 180;
  static const String _bestStreakSettingKey = 'triviaQuizBestStreak';
  static const String _bestSprintSettingKey = 'triviaQuizBestSprint';
  static const String _lifetimeAnsweredKey = 'triviaQuizLifetimeAnswered';
  static const String _lifetimeCorrectKey = 'triviaQuizLifetimeCorrect';
  static const int _sprintLength = 10;
  static const int _blitzSecondsPerQuestion = 15;
  static const List<String> _optionLabels = <String>['A', 'B', 'C', 'D'];
  static const List<TriviaCategory> _orderedSections = <TriviaCategory>[
    TriviaCategory.verses,
    TriviaCategory.chapters,
    TriviaCategory.books,
    TriviaCategory.facts,
  ];

  TriviaCategory _selectedCategory = TriviaCategory.all;
  final Set<String> _expandedIds = <String>{};
  bool _isLoading = false;
  String? _loadError;

  // Gene - Dec, 23, 2026: state for shuffled no-repeat Bible trivia quiz session
  late final Random _quizRandom;
  List<TriviaQuizQuestion>? _allQuizQuestions;
  bool _isLoadingQuiz = false;
  String? _quizLoadError;
  QuizTestamentFilter _quizFilter = QuizTestamentFilter.all;
  List<TriviaQuizQuestion> _quizQueue = <TriviaQuizQuestion>[];
  int _quizCursor = 0;
  int? _selectedOptionIndex;
  int _quizAnswered = 0;
  int _quizCorrect = 0;
  int _quizStreak = 0;
  int _quizBestStreak = 0;
  // Gene - Dec, 26, 2026: state for Sprint mode summary, Timed Blitz countdown, and lifetime quiz stats
  _QuizMode _quizMode = _QuizMode.endless;
  int _quizBestSprint = 0;
  int _lifetimeAnswered = 0;
  int _lifetimeCorrect = 0;
  bool _sprintFinished = false;
  final List<TriviaQuizQuestion> _missedQuestions = <TriviaQuizQuestion>[];
  Timer? _blitzTimer;
  int _blitzRemainingSeconds = _blitzSecondsPerQuestion;
  bool _blitzTimedOut = false;

  @override
  void initState() {
    super.initState();
    _quizRandom = widget.quizRandomSeed != null
        ? Random(widget.quizRandomSeed)
        : Random();
    _quizBestStreak = _readIntSetting(_bestStreakSettingKey);
    _quizBestSprint = _readIntSetting(_bestSprintSettingKey);
    _lifetimeAnswered = _readIntSetting(_lifetimeAnsweredKey);
    _lifetimeCorrect = _readIntSetting(_lifetimeCorrectKey);
    final seededQuestions = widget.initialQuizQuestions;
    if (seededQuestions != null) {
      _allQuizQuestions = seededQuestions;
      _rebuildQuizQueue();
    }
    if (widget.initialSnapshot == null && !BibleService.isInitialized) {
      _loadBibleData();
    }
  }

  @override
  void dispose() {
    _blitzTimer?.cancel();
    super.dispose();
  }

  int _readIntSetting(String key) {
    try {
      final stored = StorageService.getSetting<int>(key, 0);
      return stored < 0 ? 0 : stored;
    } catch (_) {
      return 0;
    }
  }

  void _saveIntSetting(String key, int value) {
    try {
      unawaited(StorageService.setSetting<int>(key, value));
    } catch (_) {
      // Ignore storage errors in headless contexts.
    }
  }

  void _stopBlitzTimer() {
    _blitzTimer?.cancel();
    _blitzTimer = null;
  }

  void _startBlitzTimerIfNeeded() {
    _stopBlitzTimer();
    _blitzTimedOut = false;
    _blitzRemainingSeconds = _blitzSecondsPerQuestion;
    if (_quizMode != _QuizMode.blitz ||
        _selectedCategory != TriviaCategory.quiz ||
        _quizQueue.isEmpty ||
        _selectedOptionIndex != null) {
      return;
    }
    _blitzTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_blitzRemainingSeconds <= 1) {
        timer.cancel();
        _blitzTimer = null;
        final question = _quizQueue[_quizCursor];
        setState(() {
          _blitzRemainingSeconds = 0;
          _blitzTimedOut = true;
          _selectedOptionIndex = -1;
          _quizAnswered++;
          _quizStreak = 0;
          _lifetimeAnswered++;
          _missedQuestions.add(question);
        });
        _saveIntSetting(_lifetimeAnsweredKey, _lifetimeAnswered);
      } else {
        setState(() => _blitzRemainingSeconds--);
      }
    });
  }

  int get _effectiveSprintTarget =>
      _quizQueue.length < _sprintLength ? _quizQueue.length : _sprintLength;

  Future<void> _ensureQuizLoaded() async {
    if (_allQuizQuestions != null || _isLoadingQuiz) return;
    setState(() {
      _isLoadingQuiz = true;
      _quizLoadError = null;
    });
    try {
      final loaded = await BibleTriviaQuizService.loadQuestions();
      if (!mounted) return;
      setState(() {
        _allQuizQuestions = loaded;
        _isLoadingQuiz = false;
        _rebuildQuizQueue();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoadingQuiz = false;
        _quizLoadError = 'Could not load quiz questions.';
      });
    }
  }

  void _rebuildQuizQueue() {
    final all = _allQuizQuestions;
    if (all == null) {
      _quizQueue = <TriviaQuizQuestion>[];
      _quizCursor = 0;
      _selectedOptionIndex = null;
      return;
    }
    final filtered = BibleTriviaQuizService.filter(all, _quizFilter);
    final shuffled = List<TriviaQuizQuestion>.from(filtered);
    if (shuffled.length > 1) {
      shuffled.shuffle(_quizRandom);
    }
    _quizQueue = shuffled;
    _quizCursor = 0;
    _selectedOptionIndex = null;
  }

  void _selectCategory(TriviaCategory category) {
    setState(() {
      _selectedCategory = category;
    });
    if (category == TriviaCategory.quiz) {
      _ensureQuizLoaded();
      _startBlitzTimerIfNeeded();
    } else {
      _stopBlitzTimer();
    }
  }

  void _selectQuizMode(_QuizMode mode) {
    if (_quizMode == mode) return;
    _stopBlitzTimer();
    setState(() {
      _quizMode = mode;
      _quizAnswered = 0;
      _quizCorrect = 0;
      _quizStreak = 0;
      _sprintFinished = false;
      _missedQuestions.clear();
      _rebuildQuizQueue();
    });
    _startBlitzTimerIfNeeded();
  }

  void _selectQuizFilter(QuizTestamentFilter filter) {
    if (_quizFilter == filter) return;
    _stopBlitzTimer();
    setState(() {
      _quizFilter = filter;
      _sprintFinished = false;
      _missedQuestions.clear();
      _rebuildQuizQueue();
    });
    _startBlitzTimerIfNeeded();
  }

  // Gene - Dec, 26, 2026: stop blitz timer on answer, record lifetime accuracy, and collect missed questions for Sprint review
  // void _answerQuestion(TriviaQuizQuestion question, int optionIndex) {
  //   if (_selectedOptionIndex != null) return;
  //   final isCorrect = optionIndex == question.answerIndex;
  //   var nextBest = _quizBestStreak;
  //   setState(() {
  //     _selectedOptionIndex = optionIndex;
  //     _quizAnswered++;
  //     if (isCorrect) {
  //       _quizCorrect++;
  //       _quizStreak++;
  //       if (_quizStreak > nextBest) {
  //         nextBest = _quizStreak;
  //         _quizBestStreak = nextBest;
  //       }
  //     } else {
  //       _quizStreak = 0;
  //     }
  //   });
  //   if (isCorrect && nextBest == _quizStreak) {
  //     _saveBestStreak(nextBest);
  //   }
  // }
  void _answerQuestion(TriviaQuizQuestion question, int optionIndex) {
    if (_selectedOptionIndex != null) return;
    _stopBlitzTimer();
    final isCorrect = optionIndex == question.answerIndex;
    var nextBest = _quizBestStreak;
    setState(() {
      _selectedOptionIndex = optionIndex;
      _blitzTimedOut = false;
      _quizAnswered++;
      _lifetimeAnswered++;
      if (isCorrect) {
        _quizCorrect++;
        _lifetimeCorrect++;
        _quizStreak++;
        if (_quizStreak > nextBest) {
          nextBest = _quizStreak;
          _quizBestStreak = nextBest;
        }
      } else {
        _quizStreak = 0;
        _missedQuestions.add(question);
      }
    });
    _saveIntSetting(_lifetimeAnsweredKey, _lifetimeAnswered);
    if (isCorrect) {
      _saveIntSetting(_lifetimeCorrectKey, _lifetimeCorrect);
      if (nextBest == _quizStreak) {
        _saveIntSetting(_bestStreakSettingKey, nextBest);
      }
    }
  }

  // Gene - Dec, 26, 2026: finish 10-Q Sprint with summary card and restart blitz timer for next question
  // void _nextQuestion() {
  //   if (_quizQueue.isEmpty) return;
  //   setState(() {
  //     if (_quizCursor + 1 < _quizQueue.length) {
  //       _quizCursor++;
  //       _selectedOptionIndex = null;
  //     } else {
  //       _rebuildQuizQueue();
  //     }
  //   });
  // }
  void _nextQuestion() {
    if (_quizQueue.isEmpty) return;
    if (_quizMode == _QuizMode.sprint &&
        _quizAnswered >= _effectiveSprintTarget) {
      var updatedBestSprint = false;
      setState(() {
        _sprintFinished = true;
        if (_quizCorrect > _quizBestSprint) {
          _quizBestSprint = _quizCorrect;
          updatedBestSprint = true;
        }
      });
      if (updatedBestSprint) {
        _saveIntSetting(_bestSprintSettingKey, _quizBestSprint);
      }
      return;
    }
    setState(() {
      if (_quizCursor + 1 < _quizQueue.length) {
        _quizCursor++;
        _selectedOptionIndex = null;
        _blitzTimedOut = false;
      } else {
        _rebuildQuizQueue();
      }
    });
    _startBlitzTimerIfNeeded();
  }

  void _resetQuizSession() {
    _stopBlitzTimer();
    setState(() {
      _quizAnswered = 0;
      _quizCorrect = 0;
      _quizStreak = 0;
      _sprintFinished = false;
      _blitzTimedOut = false;
      _missedQuestions.clear();
      _rebuildQuizQueue();
    });
    _startBlitzTimerIfNeeded();
  }

  String? _lookupVersePreview(VerseReference ref) {
    if (!BibleService.isInitialized) return null;
    final verse = BibleService.verseOrNull(ref.book, ref.chapter, ref.verse);
    final text = verse?.text.trim();
    if (text == null || text.isEmpty) return null;
    return text;
  }

  Future<void> _loadBibleData() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      await BibleService().getBookTitles('all');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Could not load Bible data for trivia.';
      });
    }
  }

  void _openReference(AppController appController, VerseReference ref) {
    final handler = widget.onOpenReference;
    if (handler != null) {
      handler(ref);
      return;
    }
    appController.navigateToVerse(ref.book, ref.chapter, ref.verse);
  }

  @override
  Widget build(BuildContext context) {
    final appController = Get.find<AppController>();

    return PopScope(
      canPop: Navigator.of(context).canPop(),
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) {
          appController.navigateToPage(AppConstants.settingsPageIndex);
        }
      },
      child: Scaffold(
        body: GetBuilder<AppController>(
          builder: (AppController controller) {
            return Obx(() {
              // Touch bibleVersion so switching translations recomputes trivia.
              controller.bibleVersion.value;
              final fontFamily = controller.globalFont.value;
              final accentColor = controller.activeThemeColor;
              final isDark = Theme.of(context).brightness == Brightness.dark;

              final snapshot = widget.initialSnapshot ??
                  BibleTriviaService.forCurrentBible();

              if (_isLoading) {
                return const Center(child: CircularProgressIndicator());
              }

              if (_loadError != null || snapshot == null) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.lightbulb_outline_rounded,
                          size: 48,
                          color: isDark ? Colors.white54 : Colors.black45,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _loadError ?? 'Bible data is not ready yet.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: _loadBibleData,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                );
              }

              // Gene - Dec, 26, 2026: darken light-mode muted text from shade600 to shade800 for WCAG AA contrast
              // final mutedColor =
              //     isDark ? Colors.grey.shade400 : Colors.grey.shade600;
              final mutedColor =
                  isDark ? Colors.grey.shade300 : Colors.grey.shade800;
              final cardColor = Theme.of(context).cardTheme.color ??
                  (isDark ? const Color(0xFF1E1E1E) : Colors.white);
              final borderColor = isDark
                  ? Colors.white12
                  : Colors.black.withValues(alpha: 0.06);

              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  _buildHeader(snapshot, accentColor, mutedColor),
                  const SizedBox(height: 14),
                  _buildCategoryChips(accentColor, isDark),
                  // Gene - Dec, 23, 2026: show quiz mode or overview with quiz prompt
                  if (_selectedCategory == TriviaCategory.quiz) ...[
                    const SizedBox(height: 16),
                    ..._buildQuizSection(
                      appController: controller,
                      fontFamily: fontFamily,
                      accentColor: accentColor,
                      mutedColor: mutedColor,
                      cardColor: cardColor,
                      borderColor: borderColor,
                      isDark: isDark,
                    ),
                  ] else ...[
                    if (_selectedCategory == TriviaCategory.all) ...[
                      const SizedBox(height: 16),
                      _buildOverviewGrid(
                        snapshot.overview,
                        accentColor,
                        mutedColor,
                        cardColor,
                        borderColor,
                      ),
                      const SizedBox(height: 12),
                      _buildStartQuizCard(
                        accentColor: accentColor,
                        mutedColor: mutedColor,
                        cardColor: cardColor,
                        borderColor: borderColor,
                      ),
                    ],
                    const SizedBox(height: 8),
                    ..._buildTriviaSections(
                      snapshot: snapshot,
                      appController: controller,
                      fontFamily: fontFamily,
                      accentColor: accentColor,
                      mutedColor: mutedColor,
                      cardColor: cardColor,
                      borderColor: borderColor,
                      isDark: isDark,
                    ),
                  ],
                ],
              );
            });
          },
        ),
      ),
    );
  }

  Widget _buildHeader(
    BibleTriviaSnapshot snapshot,
    Color accentColor,
    Color mutedColor,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(Icons.lightbulb_rounded, color: accentColor, size: 26),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Bible Trivia',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                snapshot.versionAbbrev.toUpperCase(),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: accentColor,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        // Gene - Dec, 26, 2026: use w600 on header subtitle so 14px Raleway passes WCAG AA on Linux and Windows
        // Text(
        //   'Records, counts, and notable facts from your active translation.',
        //   style: TextStyle(fontSize: 14, color: mutedColor),
        // ),
        Text(
          'Records, counts, and notable facts from your active translation.',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: mutedColor,
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryChips(Color accentColor, bool isDark) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: TriviaCategory.values.map((TriviaCategory category) {
        final isSelected = _selectedCategory == category;
        return FilterChip(
          label: Text(category.label),
          selected: isSelected,
          onSelected: (bool selected) {
            if (selected) {
              // Gene - Dec, 23, 2026: trigger lazy quiz loading when switching to Quiz
              _selectCategory(category);
            }
          },
          backgroundColor: Colors.transparent,
          selectedColor: accentColor.withValues(alpha: 0.2),
          checkmarkColor: accentColor,
          // Gene - Dec, 25, 2026: use black87 instead of black54 on unselected light chips for WCAG AA contrast
          // labelStyle: TextStyle(
          //   color: isSelected
          //       ? accentColor
          //       : (isDark ? Colors.white70 : Colors.black54),
          //   fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          // ),
          labelStyle: TextStyle(
            color: isSelected
                ? accentColor
                : (isDark ? Colors.white : Colors.black),
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          side: BorderSide(
            // Gene - Dec, 25, 2026: pass side directly on FilterChip with WCAG-compliant border contrast
            // color: isSelected
            //     ? accentColor
            //     : (isDark ? Colors.white24 : Colors.black26),
            color: isSelected
                ? accentColor
                : (isDark ? Colors.white38 : Colors.grey.shade700),
          ),
        );
      }).toList(growable: false),
    );
  }

  Widget _buildOverviewGrid(
    BibleOverviewStats overview,
    Color accentColor,
    Color mutedColor,
    Color cardColor,
    Color borderColor,
  ) {
    final fmt = NumberFormat.decimalPattern();
    final cards = <Widget>[
      _OverviewStatCard(
        icon: Icons.library_books_outlined,
        label: 'Books',
        value: fmt.format(overview.books),
        subtitle:
            '${fmt.format(overview.otBooks)} OT, ${fmt.format(overview.ntBooks)} NT',
        accentColor: accentColor,
        mutedColor: mutedColor,
        cardColor: cardColor,
        borderColor: borderColor,
      ),
      _OverviewStatCard(
        icon: Icons.grid_view_outlined,
        label: 'Chapters',
        value: fmt.format(overview.chapters),
        subtitle:
            '${fmt.format(overview.otChapters)} OT, ${fmt.format(overview.ntChapters)} NT',
        accentColor: accentColor,
        mutedColor: mutedColor,
        cardColor: cardColor,
        borderColor: borderColor,
      ),
      _OverviewStatCard(
        icon: Icons.format_list_numbered_rounded,
        label: 'Verses',
        value: fmt.format(overview.verses),
        subtitle:
            '${fmt.format(overview.otVerses)} OT, ${fmt.format(overview.ntVerses)} NT',
        accentColor: accentColor,
        mutedColor: mutedColor,
        cardColor: cardColor,
        borderColor: borderColor,
      ),
      _OverviewStatCard(
        icon: Icons.subject_rounded,
        label: 'Words',
        value: fmt.format(overview.words),
        subtitle: 'Total word count',
        accentColor: accentColor,
        mutedColor: mutedColor,
        cardColor: cardColor,
        borderColor: borderColor,
      ),
    ];

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        if (constraints.maxWidth < 260) {
          return Column(
            children: [
              cards[0],
              const SizedBox(height: 10),
              cards[1],
              const SizedBox(height: 10),
              cards[2],
              const SizedBox(height: 10),
              cards[3],
            ],
          );
        }

        return Column(
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: 10),
                  Expanded(child: cards[1]),
                ],
              ),
            ),
            const SizedBox(height: 10),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: cards[2]),
                  const SizedBox(width: 10),
                  Expanded(child: cards[3]),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  // Gene - Dec, 23, 2026: entry card on the All view to jump into the offline quiz
  Widget _buildStartQuizCard({
    required Color accentColor,
    required Color mutedColor,
    required Color cardColor,
    required Color borderColor,
  }) {
    final loadedCount = _allQuizQuestions?.length;
    final subtitle = loadedCount != null
        ? 'Test your knowledge with $loadedCount offline questions linked to Scripture.'
        : 'Test your knowledge with 1,100+ offline questions linked to Scripture.';

    return Card(
      margin: EdgeInsets.zero,
      color: cardColor,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.quiz_outlined,
                    color: accentColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Bible Trivia Quiz',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      // Gene - Dec, 26, 2026: use w600 on 13.5px quiz card subtitle for Linux/Windows Raleway contrast
                      // Text(
                      //   subtitle,
                      //   style: TextStyle(
                      //     fontSize: 13.5,
                      //     height: 1.35,
                      //     color: mutedColor,
                      //   ),
                      // ),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                          color: mutedColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: accentColor,
                ),
                onPressed: () => _selectCategory(TriviaCategory.quiz),
                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                label: const Text('Start Quiz'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Gene - Dec, 23, 2026: interactive multiple-choice quiz section with score and verse check
  List<Widget> _buildQuizSection({
    required AppController appController,
    required String fontFamily,
    required Color accentColor,
    required Color mutedColor,
    required Color cardColor,
    required Color borderColor,
    required bool isDark,
  }) {
    if (_isLoadingQuiz) {
      return const <Widget>[
        Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }

    if (_quizLoadError != null) {
      return <Widget>[
        Card(
          margin: EdgeInsets.zero,
          color: cardColor,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: borderColor),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Text(
                  _quizLoadError!,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _ensureQuizLoaded,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      ];
    }

    final allQuestions = _allQuizQuestions;
    if (allQuestions == null) {
      return const <Widget>[
        Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }

    final poolCount = _quizQueue.length;
    final widgets = <Widget>[
      // Gene - Dec, 26, 2026: add Endless / 10-Q Sprint / Timed Blitz mode selector
      SizedBox(
        width: double.infinity,
        child: SegmentedButton<_QuizMode>(
          showSelectedIcon: false,
          style: const ButtonStyle(
            padding: WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: 6),
            ),
          ),
          segments: _QuizMode.values
              .map((m) => ButtonSegment(
                    value: m,
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(m.label),
                    ),
                  ))
              .toList(growable: false),
          selected: {_quizMode},
          onSelectionChanged: (sel) => _selectQuizMode(sel.first),
        ),
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final filter in QuizTestamentFilter.values)
            ChoiceChip(
              label: Text(filter.label),
              selected: _quizFilter == filter,
              onSelected: (bool selected) {
                if (selected) _selectQuizFilter(filter);
              },
              selectedColor: accentColor.withValues(alpha: 0.2),
              // Gene - Dec, 25, 2026: use black87 instead of black54 on unselected light quiz filter chips
              // labelStyle: TextStyle(
              //   color: _quizFilter == filter
              //       ? accentColor
              //       : (isDark ? Colors.white70 : Colors.black54),
              //   fontWeight:
              //       _quizFilter == filter ? FontWeight.bold : FontWeight.normal,
              // ),
              labelStyle: TextStyle(
                color: _quizFilter == filter
                    ? accentColor
                    : (isDark ? Colors.white70 : Colors.black87),
                fontWeight:
                    _quizFilter == filter ? FontWeight.bold : FontWeight.normal,
              ),
              side: BorderSide(
                // Gene - Dec, 25, 2026: raise unselected quiz filter chip border contrast
                // color: _quizFilter == filter
                //     ? accentColor
                //     : (isDark ? Colors.white24 : Colors.black26),
                color: _quizFilter == filter
                    ? accentColor
                    : (isDark ? Colors.white38 : Colors.grey.shade700),
              ),
            ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '${NumberFormat.decimalPattern().format(poolCount)} '
              '${poolCount == 1 ? 'question' : 'questions'}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: accentColor,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      _buildQuizScoreCard(
        accentColor: accentColor,
        mutedColor: mutedColor,
        cardColor: cardColor,
        borderColor: borderColor,
      ),
      const SizedBox(height: 12),
    ];

    if (_quizQueue.isEmpty) {
      widgets.add(
        Card(
          margin: EdgeInsets.zero,
          color: cardColor,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: borderColor),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              'No questions available for ${_quizFilter.label}.',
              style: TextStyle(color: mutedColor),
            ),
          ),
        ),
      );
      return widgets;
    }

    // Gene - Dec, 26, 2026: render Sprint round summary with missed questions review
    if (_quizMode == _QuizMode.sprint && _sprintFinished) {
      widgets.add(
        _buildSprintSummaryCard(
          appController: appController,
          accentColor: accentColor,
          mutedColor: mutedColor,
          cardColor: cardColor,
          borderColor: borderColor,
        ),
      );
      return widgets;
    }

    final question = _quizQueue[_quizCursor];
    final selectedIndex = _selectedOptionIndex;
    final hasAnswered = selectedIndex != null;
    final versePreview = hasAnswered ? _lookupVersePreview(question.ref) : null;
    // Gene - Dec, 25, 2026: darken light-mode green feedback color to meet WCAG AA 4.5:1 contrast on white and tinted backgrounds
    // final correctColor = isDark ? Colors.green.shade300 : Colors.green.shade700;
    final correctColor =
        isDark ? Colors.green.shade300 : const Color(0xFF1B5E20);
    final wrongColor = isDark ? Colors.red.shade300 : Colors.red.shade700;

    widgets.add(
      Card(
        margin: EdgeInsets.zero,
        color: cardColor,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: borderColor),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: accentColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            question.testamentLabel,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: accentColor,
                            ),
                          ),
                        ),
                        Text(
                          _quizMode == _QuizMode.sprint
                              ? 'Q${_quizCursor + 1} of $_effectiveSprintTarget'
                              : 'Q${_quizCursor + 1} of $poolCount',
                          style: TextStyle(
                            fontSize: 12,
                            color: mutedColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.copy_rounded, size: 20),
                    tooltip: 'Copy question',
                    onPressed: () {
                      final text = question.shareText(
                        revealAnswer: hasAnswered,
                        versePreview: versePreview,
                      );
                      Clipboard.setData(ClipboardData(text: text));
                      Get.snackbar('Copied', 'Question copied');
                    },
                  ),
                  Builder(
                    builder: (BuildContext buttonContext) => IconButton(
                      icon: const Icon(Icons.share_rounded, size: 20),
                      tooltip: 'Share question',
                      onPressed: () {
                        final box =
                            buttonContext.findRenderObject() as RenderBox?;
                        final origin = box != null && box.hasSize
                            ? box.localToGlobal(Offset.zero) & box.size
                            : null;
                        final text = question.shareText(
                          revealAnswer: hasAnswered,
                          versePreview: versePreview,
                        );
                        SharePlus.instance.share(
                          ShareParams(
                            text: text,
                            sharePositionOrigin: origin,
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_quizMode == _QuizMode.blitz) ...[
                Row(
                  children: [
                    Icon(
                      Icons.timer_outlined,
                      size: 16,
                      color: _blitzRemainingSeconds <= 5
                          ? wrongColor
                          : accentColor,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _blitzTimedOut
                          ? 'Time is up'
                          : '${_blitzRemainingSeconds}s remaining',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _blitzRemainingSeconds <= 5
                            ? wrongColor
                            : accentColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: (_blitzRemainingSeconds / _blitzSecondsPerQuestion)
                      .clamp(0.0, 1.0),
                  color: _blitzRemainingSeconds <= 5 ? wrongColor : accentColor,
                  backgroundColor: accentColor.withValues(alpha: 0.14),
                  minHeight: 5,
                  borderRadius: BorderRadius.circular(3),
                ),
                const SizedBox(height: 12),
              ],
              Text(
                question.question,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 14),
              for (var i = 0; i < question.options.length; i++)
                _buildQuizOptionTile(
                  label: _optionLabels[i],
                  text: question.options[i],
                  index: i,
                  answerIndex: question.answerIndex,
                  selectedIndex: selectedIndex,
                  accentColor: accentColor,
                  correctColor: correctColor,
                  wrongColor: wrongColor,
                  borderColor: borderColor,
                  isDark: isDark,
                  onTap: () => _answerQuestion(question, i),
                ),
              if (hasAnswered) ...[
                const SizedBox(height: 10),
                // Gene - Dec, 25, 2026: mark quiz answer feedback banner as a live region for screen readers
                Semantics(
                  liveRegion: true,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: (selectedIndex == question.answerIndex
                              ? correctColor
                              : wrongColor)
                          .withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: (selectedIndex == question.answerIndex
                                ? correctColor
                                : wrongColor)
                            .withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          selectedIndex == question.answerIndex
                              ? 'Correct - ${question.refLabel}'
                              : (_blitzTimedOut
                                  ? 'Time up - Answer: ${question.correctAnswer} (${question.refLabel})'
                                  : 'Answer: ${question.correctAnswer} (${question.refLabel})'),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: selectedIndex == question.answerIndex
                                ? correctColor
                                : wrongColor,
                          ),
                        ),
                        if (versePreview != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            versePreview,
                            style: TextStyle(
                              fontFamily: fontFamily,
                              fontSize: 14,
                              fontStyle: FontStyle.italic,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: [
                      TextButton.icon(
                        onPressed: () =>
                            _openReference(appController, question.ref),
                        icon: const Icon(Icons.menu_book_outlined, size: 18),
                        label: const Text('Read in Bible'),
                      ),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: accentColor,
                        ),
                        onPressed: _nextQuestion,
                        icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                        label: Text(
                          _quizMode == _QuizMode.sprint &&
                                  _quizAnswered >= _effectiveSprintTarget
                              ? 'See Results'
                              : 'Next Question',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    widgets.add(
      Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Text(
          'Questions adapted from ${BibleTriviaQuizService.attributionLabel}.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            color: mutedColor,
          ),
        ),
      ),
    );

    return widgets;
  }

  Widget _buildQuizScoreCard({
    required Color accentColor,
    required Color mutedColor,
    required Color cardColor,
    required Color borderColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _buildScoreMetric(
            label: 'Score',
            value: '$_quizCorrect / $_quizAnswered',
            mutedColor: mutedColor,
            accentColor: accentColor,
          ),
          _buildScoreMetric(
            label: 'Streak',
            value: '$_quizStreak',
            mutedColor: mutedColor,
            accentColor: accentColor,
          ),
          _buildScoreMetric(
            label: 'Best',
            value: '$_quizBestStreak',
            mutedColor: mutedColor,
            accentColor: accentColor,
          ),
          TextButton.icon(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: const Size(0, 36),
            ),
            onPressed: _resetQuizSession,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Reset'),
          ),
        ],
      ),
    );
  }

  Widget _buildScoreMetric({
    required String label,
    required String value,
    required Color mutedColor,
    required Color accentColor,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11.5, color: mutedColor),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: accentColor,
          ),
        ),
      ],
    );
  }

  Widget _buildSprintSummaryCard({
    required AppController appController,
    required Color accentColor,
    required Color mutedColor,
    required Color cardColor,
    required Color borderColor,
  }) {
    final total = _effectiveSprintTarget > 0 ? _effectiveSprintTarget : 1;
    final pct = ((_quizCorrect / total) * 100).round();
    final lifetimePct = _lifetimeAnswered > 0
        ? ((_lifetimeCorrect / _lifetimeAnswered) * 100).round()
        : 0;

    return Card(
      margin: EdgeInsets.zero,
      color: cardColor,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.emoji_events_rounded, color: accentColor, size: 28),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Sprint Complete',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'You scored $_quizCorrect out of $total ($pct%).',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              'Best sprint: $_quizBestSprint/$total  |  Lifetime accuracy: $lifetimePct%',
              style: TextStyle(fontSize: 13, color: mutedColor),
            ),
            if (_missedQuestions.isNotEmpty) ...[
              const Divider(height: 24),
              const Text(
                'Review missed questions',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ..._missedQuestions.map((q) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          q.question,
                          style: const TextStyle(
                              fontSize: 13.5, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        Wrap(
                          spacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Answer: ${q.correctAnswer} (${q.refLabel})',
                              style:
                                  TextStyle(fontSize: 12.5, color: mutedColor),
                            ),
                            TextButton(
                              onPressed: () =>
                                  _openReference(appController, q.ref),
                              child: const Text('Read Verse'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  )),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: accentColor),
                  onPressed: _resetQuizSession,
                  icon: const Icon(Icons.replay_rounded),
                  label: const Text('Play Another Sprint'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuizOptionTile({
    required String label,
    required String text,
    required int index,
    required int answerIndex,
    required int? selectedIndex,
    required Color accentColor,
    required Color correctColor,
    required Color wrongColor,
    required Color borderColor,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final hasAnswered = selectedIndex != null;
    final isCorrectOption = index == answerIndex;
    final isChosenWrong =
        hasAnswered && index == selectedIndex && !isCorrectOption;

    Color tileBorder = borderColor;
    Color tileBackground = isDark
        ? Colors.white.withValues(alpha: 0.03)
        : Colors.black.withValues(alpha: 0.02);
    Color badgeColor = accentColor;
    IconData? trailingIcon;
    Color? trailingColor;

    if (hasAnswered && isCorrectOption) {
      tileBorder = correctColor;
      tileBackground = correctColor.withValues(alpha: 0.12);
      badgeColor = correctColor;
      trailingIcon = Icons.check_circle_rounded;
      trailingColor = correctColor;
    } else if (isChosenWrong) {
      tileBorder = wrongColor;
      tileBackground = wrongColor.withValues(alpha: 0.12);
      badgeColor = wrongColor;
      trailingIcon = Icons.cancel_rounded;
      trailingColor = wrongColor;
    }

    // Gene - Dec, 25, 2026: expose quiz choice role and selected/result state for screen readers
    final stateHint = !hasAnswered
        ? ''
        : (isCorrectOption
            ? ', correct answer'
            : (isChosenWrong ? ', incorrect selection' : ''));
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        selected: selectedIndex == index,
        label: 'Option $label: $text$stateHint',
        child: Material(
          color: tileBackground,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: tileBorder,
              width:
                  hasAnswered && (isCorrectOption || isChosenWrong) ? 1.5 : 1,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: hasAnswered ? null : onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: badgeColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        text,
                        style: const TextStyle(fontSize: 14.5, height: 1.3),
                      ),
                    ),
                  ),
                  if (trailingIcon != null) ...[
                    const SizedBox(width: 8),
                    Icon(trailingIcon, size: 20, color: trailingColor),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildTriviaSections({
    required BibleTriviaSnapshot snapshot,
    required AppController appController,
    required String fontFamily,
    required Color accentColor,
    required Color mutedColor,
    required Color cardColor,
    required Color borderColor,
    required bool isDark,
  }) {
    final widgets = <Widget>[];
    if (_selectedCategory == TriviaCategory.all) {
      for (final section in _orderedSections) {
        final sectionItems = snapshot.itemsForCategory(section);
        if (sectionItems.isEmpty) continue;
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 8),
            child: Text(
              section.label,
              style: TextStyle(
                color: accentColor,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        );
        for (final item in sectionItems) {
          widgets.add(
            _buildTriviaCard(
              item: item,
              appController: appController,
              fontFamily: fontFamily,
              accentColor: accentColor,
              mutedColor: mutedColor,
              cardColor: cardColor,
              borderColor: borderColor,
              isDark: isDark,
            ),
          );
        }
      }
      return widgets;
    }

    final filtered = snapshot.itemsForCategory(_selectedCategory);
    widgets.add(const SizedBox(height: 8));
    for (final item in filtered) {
      widgets.add(
        _buildTriviaCard(
          item: item,
          appController: appController,
          fontFamily: fontFamily,
          accentColor: accentColor,
          mutedColor: mutedColor,
          cardColor: cardColor,
          borderColor: borderColor,
          isDark: isDark,
        ),
      );
    }
    return widgets;
  }

  Widget _buildTriviaCard({
    required TriviaItem item,
    required AppController appController,
    required String fontFamily,
    required Color accentColor,
    required Color mutedColor,
    required Color cardColor,
    required Color borderColor,
    required bool isDark,
  }) {
    final preview = item.versePreview;
    final hasLongPreview =
        preview != null && preview.length > _collapseThreshold;
    final isExpanded = _expandedIds.contains(item.id);
    final primaryRef = item.primaryRef;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: cardColor,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  item.title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    item.metric,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: accentColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              item.answer,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: accentColor,
              ),
            ),
            if (preview != null && preview.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.only(left: 12, top: 2, bottom: 2),
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(
                      color: accentColor.withValues(alpha: 0.6),
                      width: 3,
                    ),
                  ),
                ),
                child: Text(
                  preview,
                  maxLines: hasLongPreview && !isExpanded ? 4 : null,
                  overflow: hasLongPreview && !isExpanded
                      ? TextOverflow.ellipsis
                      : TextOverflow.visible,
                  style: TextStyle(
                    fontFamily: fontFamily,
                    fontSize: 14.5,
                    fontStyle: FontStyle.italic,
                    height: 1.4,
                  ),
                ),
              ),
              if (hasLongPreview)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      minimumSize: const Size(0, 36),
                    ),
                    onPressed: () {
                      setState(() {
                        if (isExpanded) {
                          _expandedIds.remove(item.id);
                        } else {
                          _expandedIds.add(item.id);
                        }
                      });
                    },
                    child: Text(
                      isExpanded ? 'Show less' : 'Show full verse',
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 8),
            // Gene - Dec, 26, 2026: use w600 on 13.5px trivia detail text for WCAG contrast on Linux and Windows
            // Text(
            //   item.detail,
            //   style: TextStyle(
            //     fontSize: 13.5,
            //     height: 1.35,
            //     color: mutedColor,
            //   ),
            // ),
            Text(
              item.detail,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                height: 1.35,
                color: mutedColor,
              ),
            ),
            if (item.links.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: item.links.map((TriviaLink link) {
                  return ActionChip(
                    avatar: Icon(
                      Icons.menu_book_outlined,
                      size: 16,
                      color: accentColor,
                    ),
                    label: Text(link.label),
                    backgroundColor: isDark
                        ? Colors.white.withValues(alpha: 0.06)
                        : accentColor.withValues(alpha: 0.06),
                    side: BorderSide(color: borderColor),
                    onPressed: () => _openReference(appController, link.ref),
                  );
                }).toList(growable: false),
              ),
            ],
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.copy_rounded, size: 20),
                    tooltip: 'Copy trivia',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: item.shareText));
                      Get.snackbar('Copied', 'Trivia copied');
                    },
                  ),
                  Builder(
                    builder: (BuildContext buttonContext) => IconButton(
                      icon: const Icon(Icons.share_rounded, size: 20),
                      tooltip: 'Share trivia',
                      onPressed: () {
                        final box =
                            buttonContext.findRenderObject() as RenderBox?;
                        final origin = box != null && box.hasSize
                            ? box.localToGlobal(Offset.zero) & box.size
                            : null;
                        SharePlus.instance.share(
                          ShareParams(
                            text: item.shareText,
                            sharePositionOrigin: origin,
                          ),
                        );
                      },
                    ),
                  ),
                  if (item.links.isEmpty && primaryRef != null)
                    // Gene - Dec, 26, 2026: use active accent and w600 on Read button so it stays legible on Linux/Windows
                    // TextButton.icon(
                    //   onPressed: () =>
                    //       _openReference(appController, primaryRef),
                    //   icon: const Icon(Icons.read_more_rounded, size: 18),
                    //   label: const FittedBox(
                    //     fit: BoxFit.scaleDown,
                    //     child: Text('Read'),
                    //   ),
                    // ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: accentColor,
                        textStyle: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      onPressed: () =>
                          _openReference(appController, primaryRef),
                      icon: const Icon(Icons.read_more_rounded, size: 18),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Read'),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverviewStatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String subtitle;
  final Color accentColor;
  final Color mutedColor;
  final Color cardColor;
  final Color borderColor;

  const _OverviewStatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.subtitle,
    required this.accentColor,
    required this.mutedColor,
    required this.cardColor,
    required this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: accentColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: mutedColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 4),
          // Gene - Dec, 26, 2026: use w600 on 11.5px stat subtitle so Raleway keeps WCAG contrast on Linux/Windows
          // Text(
          //   subtitle,
          //   style: TextStyle(
          //     fontSize: 11.5,
          //     color: mutedColor,
          //   ),
          // ),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: mutedColor,
            ),
          ),
        ],
      ),
    );
  }
}
