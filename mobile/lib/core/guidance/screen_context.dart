import 'package:flutter/material.dart';

class GuidanceAction {
  final String id;
  final String label;
  final String description;
  final String? route;
  final GlobalKey? targetKey;
  final VoidCallback? onTrigger;

  const GuidanceAction({
    required this.id,
    required this.label,
    required this.description,
    this.route,
    this.targetKey,
    this.onTrigger,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'description': description,
        if (route != null) 'route': route,
      };
}

class GuidanceHighlight {
  final GlobalKey targetKey;
  final String label;
  final String message;
  final String? actionId;

  const GuidanceHighlight({
    required this.targetKey,
    required this.label,
    required this.message,
    this.actionId,
  });
}

class ScreenContextData {
  final String route;
  final String screenId;
  final String title;
  final String purpose;
  final String? currentStep;
  final List<GuidanceAction> availableActions;
  final List<String> completedActions;
  final List<String> pendingActions;
  final List<String> validationErrors;
  final Map<String, dynamic> formState;
  final String? nextRecommendedActionId;
  final bool isPlaceholderOrLimited;

  const ScreenContextData({
    required this.route,
    required this.screenId,
    required this.title,
    required this.purpose,
    this.currentStep,
    this.availableActions = const [],
    this.completedActions = const [],
    this.pendingActions = const [],
    this.validationErrors = const [],
    this.formState = const {},
    this.nextRecommendedActionId,
    this.isPlaceholderOrLimited = false,
  });

  GuidanceAction? findAction(String? id) {
    if (id == null) return null;
    for (final action in availableActions) {
      if (action.id == id) return action;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'route': route,
        'screen_id': screenId,
        'title': title,
        'purpose': purpose,
        if (currentStep != null) 'current_step': currentStep,
        'available_actions': availableActions.map((a) => a.toJson()).toList(),
        'completed_actions': completedActions,
        'pending_actions': pendingActions,
        'validation_errors': validationErrors,
        'form_state': formState,
        if (nextRecommendedActionId != null)
          'next_recommended_action_id': nextRecommendedActionId,
        'is_placeholder_or_limited': isPlaceholderOrLimited,
      };
}

/// Global registry for the active screen context, visual spotlight highlights,
/// one-time per-session screen introductions, and mic recording lock.
class ScreenContextController extends ChangeNotifier {
  static final ScreenContextController _instance =
      ScreenContextController._internal();
  factory ScreenContextController() => _instance;
  ScreenContextController._internal();

  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  final ValueNotifier<GuidanceHighlight?> highlightNotifier =
      ValueNotifier<GuidanceHighlight?>(null);

  final List<ScreenContextData> _stack = [];
  final Map<String, DateTime> _introducedAt = {};
  Duration introCooldown = const Duration(seconds: 30);
  bool _isRecordingExternal = false;
  bool _welcomeShownThisSession = false;

  ScreenContextData? get currentContext =>
      _stack.isNotEmpty ? _stack.last : null;

  bool get isRecordingExternal => _isRecordingExternal;
  bool get welcomeShownThisSession => _welcomeShownThisSession;

  void markWelcomeShown() {
    _welcomeShownThisSession = true;
  }

  void resetSession() {
    _introducedAt.clear();
    _welcomeShownThisSession = false;
    clearHighlight();
  }

  bool hasBeenIntroduced(String screenId) {
    final ts = _introducedAt[screenId];
    if (ts == null) return false;
    return DateTime.now().difference(ts) < introCooldown;
  }

  void markIntroduced(String screenId) {
    _introducedAt[screenId] = DateTime.now();
  }

  void registerContext(ScreenContextData data) {
    _stack.removeWhere((item) => item.screenId == data.screenId);
    _stack.add(data);
    clearHighlight();
    notifyListeners();
  }

  void updateContext(ScreenContextData data) {
    final idx = _stack.indexWhere((item) => item.screenId == data.screenId);
    if (idx >= 0) {
      _stack[idx] = data;
    } else {
      _stack.add(data);
    }
    notifyListeners();
  }

  void unregisterContext(String screenId) {
    final wasTop =
        _stack.isNotEmpty && _stack.last.screenId == screenId;
    _stack.removeWhere((item) => item.screenId == screenId);
    if (wasTop) {
      clearHighlight();
    }
    notifyListeners();
  }

  void pauseForRecording() {
    _isRecordingExternal = true;
    notifyListeners();
  }

  void resumeAfterRecording() {
    _isRecordingExternal = false;
    notifyListeners();
  }

  Future<void> highlightAction(
    String actionId, {
    String? customMessage,
  }) async {
    final ctx = currentContext;
    final action = ctx?.findAction(actionId);
    final key = action?.targetKey;
    if (action == null || key == null) return;

    final targetContext = key.currentContext;
    if (targetContext != null) {
      try {
        await Scrollable.ensureVisible(
          targetContext,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeInOut,
          alignment: 0.35,
        );
      } catch (_) {}
    }

    highlightNotifier.value = GuidanceHighlight(
      targetKey: key,
      label: action.label,
      message: customMessage ?? action.description,
      actionId: action.id,
    );
  }

  void clearHighlight() {
    if (highlightNotifier.value != null) {
      highlightNotifier.value = null;
    }
  }
}
