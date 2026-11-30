import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/models/user_role.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/widgets/rack_ai_background.dart';

enum OtpFlow { emailVerification, passwordReset }

class OtpVerificationScreen extends StatefulWidget {
  final String email;
  final OtpFlow flow;
  final UserRole? role;
  final String? password;

  const OtpVerificationScreen({
    super.key,
    required this.email,
    required this.flow,
    this.role,
    this.password,
  });

  @override
  State<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends State<OtpVerificationScreen> {
  final _otpController = TextEditingController();
  final _focusNode = FocusNode();

  bool _isSubmitting = false;
  bool _isResending = false;
  String? _errorMessage;
  String? _successMessage;
  int _cooldown = 60;
  Timer? _timer;

  bool get _isVerifyFlow => widget.flow == OtpFlow.emailVerification;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_cooldown <= 1) {
        t.cancel();
        setState(() => _cooldown = 0);
      } else {
        setState(() => _cooldown--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _otpController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _handleVerify() async {
    final otp = _otpController.text.trim();
    if (otp.length < 4) {
      setState(() => _errorMessage = 'Please enter the code from your email.');
      return;
    }
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _successMessage = null;
    });

    if (!_isVerifyFlow) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      Navigator.pushNamed(
        context,
        AppRoutes.resetPassword,
        arguments: {'email': widget.email, 'otp': otp},
      );
      return;
    }

    final result = await AuthService().verifyEmail(
      email: widget.email,
      otp: otp,
      password: widget.password,
      role: widget.role,
    );

    if (!mounted) return;

    if (result.isSuccess) {
      final role = result.role ?? widget.role;
      final targetRoute = AuthService().getHomeRouteForRole(role);
      Navigator.pushNamedAndRemoveUntil(context, targetRoute, (route) => false);
    } else {
      setState(() {
        _isSubmitting = false;
        _errorMessage = result.errorMessage ?? 'Verification failed.';
      });
    }
  }

  Future<void> _handleResend() async {
    if (_cooldown > 0 || _isResending) return;
    setState(() {
      _isResending = true;
      _errorMessage = null;
      _successMessage = null;
    });

    final result = await AuthService().requestOtp(
      email: widget.email,
      purpose: _isVerifyFlow ? 'email_verification' : 'password_reset',
    );

    if (!mounted) return;
    setState(() {
      _isResending = false;
      if (result.isSuccess) {
        _successMessage = result.message ?? 'A new code was sent.';
        _startCooldown();
      } else {
        _errorMessage = result.errorMessage;
        if (result.errorMessage != null &&
            result.errorMessage!.toLowerCase().contains('wait')) {
          _startCooldown();
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final title = _isVerifyFlow ? 'Verify your email' : 'Reset password';
    final subtitle = _isVerifyFlow
        ? 'Enter the code we sent to\n${widget.email}'
        : 'Enter the reset code we sent to\n${widget.email}';

    return Scaffold(
      body: RackAIBackground(
        child: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          behavior: HitTestBehavior.translucent,
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppDimensions.xxl,
                AppDimensions.xl,
                AppDimensions.xxl,
                AppDimensions.xxl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: AppDimensions.xl),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(AppDimensions.lg),
                      decoration: BoxDecoration(
                        color: AppColors.terracotta.withAlpha(14),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.mark_email_read_outlined,
                        size: 40,
                        color: AppColors.terracotta,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppDimensions.xxl),
                  Text(
                    title,
                    style: AppTextStyles.headlineLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppDimensions.sm),
                  Text(
                    subtitle,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                      height: 1.5,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppDimensions.xxl),
                  Container(
                    padding: const EdgeInsets.all(AppDimensions.xxl),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius:
                          BorderRadius.circular(AppDimensions.radiusLG),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.charcoal.withAlpha(12),
                          blurRadius: 20,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        if (_errorMessage != null) ...[
                          _Banner(message: _errorMessage!, isError: true),
                          const SizedBox(height: AppDimensions.lg),
                        ],
                        if (_successMessage != null) ...[
                          _Banner(message: _successMessage!, isError: false),
                          const SizedBox(height: AppDimensions.lg),
                        ],
                        TextField(
                          controller: _otpController,
                          focusNode: _focusNode,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          maxLength: 8,
                          style: AppTextStyles.headlineMedium.copyWith(
                            letterSpacing: 8,
                            color: AppColors.charcoal,
                          ),
                          decoration: InputDecoration(
                            counterText: '',
                            hintText: '000000',
                            hintStyle: AppTextStyles.headlineMedium.copyWith(
                              letterSpacing: 8,
                              color: AppColors.textSecondary.withAlpha(80),
                            ),
                            filled: true,
                            fillColor: AppColors.cream.withAlpha(80),
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: AppDimensions.lg,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(
                                  AppDimensions.radiusMD),
                              borderSide:
                                  BorderSide(color: AppColors.border.withAlpha(120)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(
                                  AppDimensions.radiusMD),
                              borderSide:
                                  BorderSide(color: AppColors.border.withAlpha(120)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(
                                  AppDimensions.radiusMD),
                              borderSide: const BorderSide(
                                  color: AppColors.terracotta, width: 1.5),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppDimensions.xl),
                        SizedBox(
                          height: 52,
                          child: ElevatedButton(
                            onPressed: _isSubmitting ? null : _handleVerify,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.terracotta,
                              foregroundColor: AppColors.textOnPrimary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                    AppDimensions.radiusMD),
                              ),
                              elevation: 3,
                            ),
                            child: _isSubmitting
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: AppColors.textOnPrimary,
                                    ),
                                  )
                                : Text(
                                    _isVerifyFlow
                                        ? 'Verify & Continue'
                                        : 'Continue',
                                    style: AppTextStyles.buttonLarge.copyWith(
                                      color: AppColors.textOnPrimary,
                                      fontSize: 16,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: AppDimensions.lg),
                        TextButton(
                          onPressed:
                              (_cooldown > 0 || _isResending) ? null : _handleResend,
                          child: Text(
                            _isResending
                                ? 'Sending...'
                                : _cooldown > 0
                                    ? 'Resend code in ${_cooldown}s'
                                    : 'Resend code',
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: _cooldown > 0
                                  ? AppColors.textSecondary
                                  : AppColors.terracotta,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppDimensions.xxl),
                  TextButton(
                    onPressed: () => Navigator.pushNamedAndRemoveUntil(
                      context,
                      _isVerifyFlow ? AppRoutes.login : AppRoutes.login,
                      (route) => false,
                    ),
                    child: Text(
                      _isVerifyFlow ? 'Back to login' : 'Cancel',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  final String message;
  final bool isError;
  const _Banner({required this.message, required this.isError});

  @override
  Widget build(BuildContext context) {
    final color = isError ? AppColors.error : AppColors.success;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimensions.md,
        vertical: AppDimensions.md,
      ),
      decoration: BoxDecoration(
        color: color.withAlpha(12),
        borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
        border: Border.all(color: color.withAlpha(40)),
      ),
      child: Row(
        children: [
          Icon(
            isError ? Icons.error_outline_rounded : Icons.check_circle_outline,
            color: color,
            size: 18,
          ),
          const SizedBox(width: AppDimensions.sm),
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.bodySmall.copyWith(color: color, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
