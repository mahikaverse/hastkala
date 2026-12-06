import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class LearnedFaqEntry {
  final String question;
  final String normalizedQuestion;
  final String answer;
  final String role;
  final String language;
  final String? highlightActionId;
  final String? targetRoute;

  const LearnedFaqEntry({
    required this.question,
    required this.normalizedQuestion,
    required this.answer,
    required this.role,
    required this.language,
    this.highlightActionId,
    this.targetRoute,
  });

  Map<String, dynamic> toJson() => {
        'question': question,
        'normalizedQuestion': normalizedQuestion,
        'answer': answer,
        'role': role,
        'language': language,
        if (highlightActionId != null) 'highlightActionId': highlightActionId,
        if (targetRoute != null) 'targetRoute': targetRoute,
      };

  factory LearnedFaqEntry.fromJson(Map<String, dynamic> json) {
    return LearnedFaqEntry(
      question: (json['question'] ?? '').toString(),
      normalizedQuestion: (json['normalizedQuestion'] ?? '').toString(),
      answer: (json['answer'] ?? '').toString(),
      role: (json['role'] ?? 'seller').toString(),
      language: (json['language'] ?? 'en').toString(),
      highlightActionId: json['highlightActionId']?.toString(),
      targetRoute: json['targetRoute']?.toString(),
    );
  }
}

/// Persistent local cache of previously AI-answered new questions.
/// Once a new question is answered by AI, subsequent asks reuse the stored
/// answer directly without making any API call.
class LearnedFaqCache {
  static final LearnedFaqCache _instance = LearnedFaqCache._internal();
  factory LearnedFaqCache() => _instance;
  LearnedFaqCache._internal();

  static const String _prefsKey = 'hastkala_learned_faq_cache_v1';
  static const int _maxEntries = 200;

  List<LearnedFaqEntry> _entries = [];
  bool _loaded = false;

  static String normalize(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'[?!.,।"\u2018\u2019\u201C\u201D]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  Future<void> _ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        _entries = decoded
            .whereType<Map<String, dynamic>>()
            .map(LearnedFaqEntry.fromJson)
            .where((e) => e.normalizedQuestion.isNotEmpty && e.answer.isNotEmpty)
            .toList();
      }
    } catch (_) {
      _entries = [];
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode(_entries.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<LearnedFaqEntry?> findMatch({
    required String query,
    required String role,
    required String language,
  }) async {
    await _ensureLoaded();
    final norm = normalize(query);
    if (norm.isEmpty) return null;

    // 1. Exact normalized match
    for (final entry in _entries) {
      if (entry.role == role &&
          entry.language == language &&
          entry.normalizedQuestion == norm) {
        return entry;
      }
    }

    // 2. High token-overlap match (>= 70% overlap) for rephrased repeats
    final queryTokens = norm.split(' ').where((t) => t.length >= 2).toSet();
    if (queryTokens.isEmpty) return null;

    LearnedFaqEntry? best;
    double bestRatio = 0;
    for (final entry in _entries) {
      if (entry.role != role || entry.language != language) continue;
      final entryTokens = entry.normalizedQuestion
          .split(' ')
          .where((t) => t.length >= 2)
          .toSet();
      if (entryTokens.isEmpty) continue;
      final overlap = queryTokens.intersection(entryTokens).length;
      final denom = queryTokens.length > entryTokens.length
          ? queryTokens.length
          : entryTokens.length;
      final ratio = overlap / denom;
      if (ratio >= 0.7 && ratio > bestRatio) {
        bestRatio = ratio;
        best = entry;
      }
    }
    return best;
  }

  Future<void> save({
    required String question,
    required String answer,
    required String role,
    required String language,
    String? highlightActionId,
    String? targetRoute,
  }) async {
    await _ensureLoaded();
    final norm = normalize(question);
    if (norm.isEmpty || answer.trim().isEmpty) return;

    _entries.removeWhere((e) =>
        e.role == role &&
        e.language == language &&
        e.normalizedQuestion == norm);

    _entries.insert(
      0,
      LearnedFaqEntry(
        question: question.trim(),
        normalizedQuestion: norm,
        answer: answer.trim(),
        role: role,
        language: language,
        highlightActionId: highlightActionId,
        targetRoute: targetRoute,
      ),
    );

    if (_entries.length > _maxEntries) {
      _entries = _entries.sublist(0, _maxEntries);
    }
    await _persist();
  }

  Future<void> clearAll() async {
    _entries.clear();
    _loaded = true;
    await _persist();
  }
}
