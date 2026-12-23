import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../../bible/services/verse_of_the_day_service.dart';

// Gene - Dec, 23, 2026: offline loader and model for the bundled MIT Bible trivia quiz
enum QuizTestamentFilter {
  all,
  oldTestament,
  newTestament;

  String get label {
    switch (this) {
      case QuizTestamentFilter.all:
        return 'All';
      case QuizTestamentFilter.oldTestament:
        return 'Old Testament';
      case QuizTestamentFilter.newTestament:
        return 'New Testament';
    }
  }
}

class TriviaQuizQuestion {
  final String id;
  final String question;
  final List<String> options;
  final int answerIndex;
  final VerseReference ref;
  final String refLabel;
  final String testament;

  const TriviaQuizQuestion({
    required this.id,
    required this.question,
    required this.options,
    required this.answerIndex,
    required this.ref,
    required this.refLabel,
    required this.testament,
  });

  String get correctAnswer => options[answerIndex];

  String get testamentLabel =>
      testament == 'old' ? 'Old Testament' : 'New Testament';

  String shareText({bool revealAnswer = false, String? versePreview}) {
    final buffer = StringBuffer()..writeln(question);
    const letters = <String>['A', 'B', 'C', 'D'];
    for (var i = 0; i < options.length; i++) {
      final prefix = i < letters.length ? letters[i] : '${i + 1}';
      buffer.writeln('$prefix. ${options[i]}');
    }
    if (revealAnswer) {
      buffer.writeln();
      buffer.writeln('Answer: $correctAnswer ($refLabel)');
      final preview = versePreview?.trim();
      if (preview != null && preview.isNotEmpty) {
        buffer.writeln('"$preview"');
      }
    }
    return buffer.toString().trimRight();
  }

  static TriviaQuizQuestion? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final question = raw['question'];
    final optionsRaw = raw['options'];
    final answer = raw['answer'];
    final book = raw['book'];
    final chapter = raw['chapter'];
    final verse = raw['verse'];
    final refLabel = raw['ref'];
    final testament = raw['testament'];

    if (id is! String ||
        question is! String ||
        optionsRaw is! List ||
        optionsRaw.length != 4 ||
        answer is! int ||
        answer < 0 ||
        answer >= 4 ||
        book is! String ||
        chapter is! int ||
        chapter <= 0 ||
        verse is! int ||
        verse <= 0 ||
        testament is! String) {
      return null;
    }

    final cleanId = id.trim();
    final cleanQuestion = question.trim();
    final cleanBook = book.trim();
    final cleanTestament = testament.trim().toLowerCase();
    if (cleanId.isEmpty ||
        cleanQuestion.isEmpty ||
        cleanBook.isEmpty ||
        (cleanTestament != 'old' && cleanTestament != 'new')) {
      return null;
    }

    final options = <String>[];
    final seen = <String>{};
    for (final entry in optionsRaw) {
      if (entry is! String) return null;
      final trimmed = entry.trim();
      if (trimmed.isEmpty || !seen.add(trimmed.toLowerCase())) {
        return null;
      }
      options.add(trimmed);
    }

    final label = refLabel is String && refLabel.trim().isNotEmpty
        ? refLabel.trim()
        : '$cleanBook $chapter:$verse';

    return TriviaQuizQuestion(
      id: cleanId,
      question: cleanQuestion,
      options: List<String>.unmodifiable(options),
      answerIndex: answer,
      ref: VerseReference(cleanBook, chapter, verse),
      refLabel: label,
      testament: cleanTestament,
    );
  }
}

class BibleTriviaQuizService {
  static const String assetPath = 'assets/bible_trivia.json';
  static const String attributionLabel = 'samuel-adekunle/bible-quiz (MIT)';

  static List<TriviaQuizQuestion>? _cachedQuestions;

  static void clearCache() {
    _cachedQuestions = null;
  }

  static List<TriviaQuizQuestion> parseJson(String rawJson) {
    final decoded = jsonDecode(rawJson);
    final List<dynamic> items;
    if (decoded is Map && decoded['questions'] is List) {
      items = decoded['questions'] as List<dynamic>;
    } else if (decoded is List) {
      items = decoded;
    } else {
      return const <TriviaQuizQuestion>[];
    }

    final parsed = <TriviaQuizQuestion>[];
    for (final item in items) {
      final question = TriviaQuizQuestion.fromJson(item);
      if (question != null) {
        parsed.add(question);
      }
    }
    return List<TriviaQuizQuestion>.unmodifiable(parsed);
  }

  static Future<List<TriviaQuizQuestion>> loadQuestions() async {
    final cached = _cachedQuestions;
    if (cached != null) return cached;

    final raw = await rootBundle.loadString(assetPath);
    final loaded = parseJson(raw);
    _cachedQuestions = loaded;
    return loaded;
  }

  static List<TriviaQuizQuestion> filter(
    List<TriviaQuizQuestion> all,
    QuizTestamentFilter filter,
  ) {
    switch (filter) {
      case QuizTestamentFilter.all:
        return all;
      case QuizTestamentFilter.oldTestament:
        return all
            .where((TriviaQuizQuestion q) => q.testament == 'old')
            .toList(growable: false);
      case QuizTestamentFilter.newTestament:
        return all
            .where((TriviaQuizQuestion q) => q.testament == 'new')
            .toList(growable: false);
    }
  }
}
