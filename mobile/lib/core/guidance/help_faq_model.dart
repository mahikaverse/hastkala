enum HelpRoleScope {
  seller,
  buyer,
  both,
}

class HelpFAQModel {
  final String id;
  final HelpRoleScope roleScope;
  final String topic;
  final Map<String, String> question;
  final Map<String, String> answer;
  final Map<String, String> shortVoice;
  final Map<String, List<String>> steps;
  final String? targetRoute;
  final List<String> controls;
  final String? highlightActionId;
  final List<String> keywords;
  final List<String> relatedIds;

  const HelpFAQModel({
    required this.id,
    required this.roleScope,
    required this.topic,
    required this.question,
    required this.answer,
    required this.shortVoice,
    required this.steps,
    this.targetRoute,
    this.controls = const [],
    this.highlightActionId,
    this.keywords = const [],
    this.relatedIds = const [],
  });

  String questionFor(String langCode) =>
      question[langCode] ?? question['en'] ?? '';

  String answerFor(String langCode) => answer[langCode] ?? answer['en'] ?? '';

  String shortVoiceFor(String langCode) =>
      shortVoice[langCode] ?? shortVoice['en'] ?? '';

  List<String> stepsFor(String langCode) =>
      steps[langCode] ?? steps['en'] ?? const [];
}
