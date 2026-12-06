import '../models/user_role.dart';
import 'help_faq_model.dart';
import 'help_guidance_repository.dart';

class FaqMatchResult {
  final HelpFAQModel? faq;
  final int score;

  const FaqMatchResult({this.faq, this.score = 0});

  bool get matched => faq != null;
}

/// Pure deterministic matcher:
/// 1. Exact question match across all 7 languages.
/// 2. Keyword / synonym phrase match & token overlap scoring.
/// Zero LLM or external API calls.
class FAQIntentMatcher {
  FAQIntentMatcher._();

  static String _normalize(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'[?!.,।"\u2018\u2019\u201C\u201D]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static FaqMatchResult match({
    required String query,
    required UserRole role,
  }) {
    final normQuery = _normalize(query);
    if (normQuery.isEmpty) return const FaqMatchResult();

    final candidates = HelpGuidanceRepository.faqsForRole(role);

    // 1. Exact question match in any supported language
    for (final faq in candidates) {
      for (final q in faq.question.values) {
        if (_normalize(q) == normQuery) {
          return FaqMatchResult(faq: faq, score: 100);
        }
      }
    }

    // 2. Deterministic keyword + token overlap scoring
    final queryTokens =
        normQuery.split(' ').where((t) => t.length >= 2).toSet();

    HelpFAQModel? bestFaq;
    int bestScore = 0;

    for (final faq in candidates) {
      int score = 0;

      // Phrase/synonym keywords (highest weight)
      for (final kw in faq.keywords) {
        final normKw = _normalize(kw);
        if (normKw.isEmpty) continue;
        if (normQuery.contains(normKw)) {
          score += normKw.contains(' ') ? 12 : 8;
        }
      }

      // Token overlap against all translated questions + topic
      final searchable = [
        faq.topic,
        ...faq.question.values,
      ].map(_normalize).join(' ');

      for (final token in queryTokens) {
        if (searchable.contains(token)) {
          score += 3;
        }
      }

      if (score > bestScore) {
        bestScore = score;
        bestFaq = faq;
      }
    }

    if (bestFaq != null && bestScore >= 6) {
      return FaqMatchResult(faq: bestFaq, score: bestScore);
    }
    return const FaqMatchResult();
  }
}
