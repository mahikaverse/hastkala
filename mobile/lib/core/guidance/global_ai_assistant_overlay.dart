import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app/router.dart';
import '../../app/theme/app_colors.dart';
import '../localization/language_provider.dart';
import '../models/user_role.dart';
import '../services/auth_service.dart';
import '../services/tts_service.dart';
import 'ai_guidance_service.dart';
import 'audio_lines_icon.dart';
import 'guidance_button_grid.dart';
import 'guidance_scripts.dart';
import 'screen_context.dart';
import 'voice_intent_router.dart';

const bool _enableDevControls =
    kDebugMode || bool.fromEnvironment('ENABLE_GUIDANCE_DEV');

/// Global non-intrusive Voice Guide overlay mounted at app root.
class GlobalAiAssistantOverlay extends StatefulWidget {
  final Widget child;
  const GlobalAiAssistantOverlay({super.key, required this.child});

  @override
  State<GlobalAiAssistantOverlay> createState() =>
      _GlobalAiAssistantOverlayState();
}

class _GlobalAiAssistantOverlayState extends State<GlobalAiAssistantOverlay> {
  final ScreenContextController _ctx = ScreenContextController();
  final AiGuidanceService _guide = AiGuidanceService();
  bool _dialogOpen = false;
  Offset? _buttonPos;

  @override
  void initState() {
    super.initState();
    _ctx.addListener(_onChanged);
    _guide.addListener(_onChanged);
  }

  @override
  void dispose() {
    _ctx.removeListener(_onChanged);
    _guide.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  void _openAssistantDialog() {
    if (_dialogOpen) return;
    final navContext = _ctx.navigatorKey.currentContext;
    if (navContext == null) return;
    _dialogOpen = true;
    showGeneralDialog<void>(
      context: navContext,
      barrierDismissible: true,
      barrierLabel: 'Voice Guide',
      barrierColor: Colors.black.withValues(alpha: 0.55),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, _, _) => const Center(child: _VoiceGuideDialog()),
      transitionBuilder: (_, anim, _, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
        final sigma = 6.0 * anim.value;
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          child: FadeTransition(
            opacity: anim,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
              child: child,
            ),
          ),
        );
      },
    ).whenComplete(() {
      _dialogOpen = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final screen = _ctx.currentContext;
    final showButton = screen != null && screen.screenId != 'splash';
    final media = MediaQuery.of(context);
    final size = media.size;
    const btnSize = 60.0;
    final defaultPos = Offset(
      (size.width - btnSize - 16).clamp(8.0, size.width - btnSize - 8),
      (size.height - btnSize - 93).clamp(
        media.padding.top + 8,
        size.height - btnSize - 8,
      ),
    );
    final pos = _buttonPos ?? defaultPos;

    return Stack(
      children: [
        widget.child,
        if (showButton)
          Positioned(
            left: pos.dx.clamp(8.0, size.width - btnSize - 8),
            top: pos.dy.clamp(
              media.padding.top + 8,
              size.height - btnSize - 8,
            ),
            child: ValueListenableBuilder<bool>(
              valueListenable: TtsService.isMutedNotifier,
              builder: (context, isMuted, _) {
                return Material(
                  color: Colors.transparent,
                  child: GestureDetector(
                    onPanUpdate: (details) {
                      final current = _buttonPos ?? defaultPos;
                      setState(() {
                        _buttonPos = Offset(
                          (current.dx + details.delta.dx)
                              .clamp(8.0, size.width - btnSize - 8),
                          (current.dy + details.delta.dy).clamp(
                            media.padding.top + 8,
                            size.height - btnSize - 8,
                          ),
                        );
                      });
                    },
                    child: InkWell(
                      onTap: _openAssistantDialog,
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: btnSize,
                        height: btnSize,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: _guide.isListening
                                ? const [
                                    AppColors.oliveGreen,
                                    Color(0xFF3E5221),
                                  ]
                                : const [
                                    AppColors.terracotta,
                                    AppColors.terracottaDark,
                                  ],
                          ),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.9),
                            width: 2.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.terracotta.withValues(alpha: 0.36),
                              blurRadius: 16,
                              spreadRadius: 1,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: Center(
                          child: AudioLinesIcon(
                            size: 29,
                            color: isMuted
                                ? Colors.white.withValues(alpha: 0.55)
                                : Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

/// Clean HastKala cream & terracotta centered Voice Guide dialog.
class _VoiceGuideDialog extends StatefulWidget {
  const _VoiceGuideDialog();

  @override
  State<_VoiceGuideDialog> createState() => _VoiceGuideDialogState();
}

class _VoiceGuideDialogState extends State<_VoiceGuideDialog> {
  final ScreenContextController _ctx = ScreenContextController();
  final AiGuidanceService _guide = AiGuidanceService();
  bool _showDevPanel = false;

  @override
  void initState() {
    super.initState();
    _guide.addListener(_refresh);
  }

  @override
  void dispose() {
    _guide.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _toggleMic(String displayLang, String voiceLang) async {
    if (_guide.isListening) {
      final result = await _guide.stopAndProcessVoiceQuestion(
        displayLangCode: displayLang,
        voiceLangCode: voiceLang,
      );
      if (!mounted) return;
      if (result.type == GuidanceIntentType.goBack) {
        Navigator.pop(context);
        final nav = _ctx.navigatorKey.currentState;
        if (nav != null && nav.canPop()) nav.pop();
      } else if ((result.type == GuidanceIntentType.navigate ||
              result.type == GuidanceIntentType.faqMatch) &&
          result.targetRoute != null) {
        Navigator.pop(context);
        _ctx.navigatorKey.currentState?.pushNamed(result.targetRoute!);
      }
    } else {
      await _guide.startVoiceQuestion(
        langCode: voiceLang,
        onPartialTranscript: (_) {},
      );
    }
  }

  List<_GuideNavButton> _buttonsForScreen(
    ScreenContextData? screen,
    LanguageProvider lang,
  ) {
    final buttons = <_GuideNavButton>[];
    if (screen != null && screen.availableActions.isNotEmpty) {
      for (final action in screen.availableActions) {
        buttons.add(
          _GuideNavButton(
            label: action.label,
            icon: Icons.touch_app_rounded,
            onTap: () {
              Navigator.pop(context);
              if (action.onTrigger != null) {
                action.onTrigger!();
              } else if (action.route != null) {
                _ctx.navigatorKey.currentState?.pushNamed(action.route!);
              } else if (action.targetKey != null) {
                _ctx.highlightAction(action.id);
              }
            },
          ),
        );
      }
      return buttons;
    }

    final isSeller = AuthService().userRole == UserRole.seller;
    if (isSeller) {
      return [
        _GuideNavButton(
          label: lang.t('addProduct'),
          icon: Icons.add_circle_outline_rounded,
          onTap: () {
            Navigator.pop(context);
            _ctx.navigatorKey.currentState
                ?.pushNamed(AppRoutes.artisanAddProduct);
          },
        ),
        _GuideNavButton(
          label: lang.t('myProducts'),
          icon: Icons.inventory_2_outlined,
          onTap: () {
            Navigator.pop(context);
            _ctx.navigatorKey.currentState?.pushNamed(AppRoutes.myProducts);
          },
        ),
        _GuideNavButton(
          label: lang.t('marketplaceHub'),
          icon: Icons.storefront_rounded,
          onTap: () {
            Navigator.pop(context);
            _ctx.navigatorKey.currentState?.pushNamed(AppRoutes.marketplaceHub);
          },
        ),
        _GuideNavButton(
          label: lang.t('schemesEvents'),
          icon: Icons.account_balance_outlined,
          onTap: () {
            Navigator.pop(context);
            _ctx.navigatorKey.currentState?.pushNamed(AppRoutes.schemesEvents);
          },
        ),
      ];
    }

    return [
      _GuideNavButton(
        label: lang.t('navExplore'),
        icon: Icons.explore_outlined,
        onTap: () {
          Navigator.pop(context);
          _ctx.navigatorKey.currentState?.pushNamed(AppRoutes.productListing);
        },
      ),
      _GuideNavButton(
        label: lang.t('myCart'),
        icon: Icons.shopping_cart_outlined,
        onTap: () {
          Navigator.pop(context);
          _ctx.navigatorKey.currentState?.pushNamed(AppRoutes.cart);
        },
      ),
      _GuideNavButton(
        label: lang.t('myOrders'),
        icon: Icons.receipt_long_outlined,
        onTap: () {
          Navigator.pop(context);
          _ctx.navigatorKey.currentState?.pushNamed(AppRoutes.orderTracking);
        },
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);
    final displayLang = lang.langCode;
    final voiceLang = lang.aiVoiceLangCode;
    final screen = _ctx.currentContext;
    final buttons = _buttonsForScreen(screen, lang);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 360,
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: AppColors.borderLight, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ValueListenableBuilder<bool>(
                    valueListenable: TtsService.isMutedNotifier,
                    builder: (_, isMuted, _) => IconButton(
                      tooltip: isMuted ? 'Unmute' : 'Mute',
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.cream,
                      ),
                      icon: Icon(
                        isMuted
                            ? Icons.volume_off_rounded
                            : Icons.volume_up_rounded,
                        color: AppColors.brown,
                        size: 20,
                      ),
                      onPressed: () => TtsService().toggleMute(),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_enableDevControls)
                        IconButton(
                          tooltip: 'Dev',
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.cream,
                          ),
                          icon: Icon(
                            Icons.developer_mode_rounded,
                            color: _showDevPanel
                                ? AppColors.terracotta
                                : AppColors.brown.withValues(alpha: 0.7),
                            size: 18,
                          ),
                          onPressed: () =>
                              setState(() => _showDevPanel = !_showDevPanel),
                        ),
                      const SizedBox(width: 6),
                      IconButton(
                        tooltip: 'Close',
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.cream,
                        ),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AppColors.brown,
                          size: 20,
                        ),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ],
              ),
              if (_enableDevControls && _showDevPanel)
                _buildDevPanel(screen, voiceLang),
              const SizedBox(height: 10),
              GestureDetector(
                onTap: () => _toggleMic(displayLang, voiceLang),
                child: Container(
                  width: 82,
                  height: 82,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: _guide.isListening
                          ? const [
                              AppColors.oliveGreen,
                              Color(0xFF3E5221),
                            ]
                          : const [
                              AppColors.terracotta,
                              AppColors.terracottaDark,
                            ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: (_guide.isListening
                                ? AppColors.oliveGreen
                                : AppColors.terracotta)
                            .withValues(alpha: 0.32),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Center(
                    child: _guide.isThinking
                        ? const SizedBox(
                            width: 28,
                            height: 28,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : const AudioLinesIcon(
                            size: 38,
                            color: Colors.white,
                          ),
                  ),
                ),
              ),
              if (buttons.isNotEmpty) ...[
                const SizedBox(height: 18),
                GuidanceButtonGrid(
                  items: buttons
                      .map(
                        (btn) => GuideGridItem(
                          label: btn.label,
                          icon: btn.icon,
                          onTap: btn.onTap,
                        ),
                      )
                      .toList(),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.brown,
                        backgroundColor: AppColors.cream,
                        side: const BorderSide(color: AppColors.border),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () => _guide.replayCurrent(langCode: voiceLang),
                      icon: const Icon(Icons.replay_rounded, size: 18),
                      label: Text(
                        GuidanceScripts.uiText('replay', displayLang),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _guide.isListening
                            ? AppColors.oliveGreen
                            : AppColors.terracotta,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () => _toggleMic(displayLang, voiceLang),
                      icon: Icon(
                        _guide.isListening
                            ? Icons.stop_rounded
                            : Icons.mic_rounded,
                        size: 18,
                      ),
                      label: Text(
                        _guide.isListening
                            ? GuidanceScripts.uiText('listening', displayLang)
                            : GuidanceScripts.uiText('askByVoice', displayLang),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          ),
        ),
      ),
    );
  }

  Widget _buildDevPanel(ScreenContextData? screen, String voiceLang) {
    const langs = ['en', 'hi', 'mr', 'gu', 'te', 'ta', 'pa'];
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Text(
            '${screen?.screenId ?? "none"} • ${_guide.currentVoiceLocale}',
            style: const TextStyle(fontSize: 11, color: AppColors.brown),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: langs
                .map(
                  (c) => ActionChip(
                    label: Text(
                      c.toUpperCase(),
                      style: const TextStyle(fontSize: 10),
                    ),
                    onPressed: () => _guide.developerPlayLanguageSample(c),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }
}

class _GuideNavButton {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _GuideNavButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });
}
