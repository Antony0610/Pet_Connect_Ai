import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petconnect_ai/core/theme/tokens/app_radius.dart';
import 'package:petconnect_ai/core/theme/tokens/app_spacing.dart';
import 'package:petconnect_ai/core/theme/tokens/app_typography.dart';
import 'package:petconnect_ai/core/utils/extensions/context_extensions.dart';
import 'package:petconnect_ai/features/auth/domain/usecases/verify_recovery_otp.dart';
import 'package:petconnect_ai/features/auth/presentation/providers/auth_providers.dart';
import 'package:petconnect_ai/features/auth/presentation/providers/session_service.dart';
import 'package:petconnect_ai/router/route_paths.dart';
import 'package:petconnect_ai/shared/widgets/buttons/app_button.dart';
import 'package:petconnect_ai/shared/widgets/cards/app_card.dart';
import 'package:petconnect_ai/shared/widgets/inputs/app_text_field.dart';

enum _RecoveryStep { requestEmail, verifyCode, newPassword }

/// Self-contained 3-step password recovery flow:
/// 1. Request a 6-digit recovery code (and prefetch-safe web link) by email.
/// 2. Verify the 6-digit recovery OTP in-app (zero cross-device PKCE failure).
/// 3. Set a strong new password and return cleanly to Sign In.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({this.startAtNewPassword = false, super.key});

  /// Set true when arriving directly from a `passwordRecovery` session link.
  final bool startAtNewPassword;

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  static const int _codeLength = 6;
  static const int _resendDelaySeconds = 30;
  static final RegExp _emailRe = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  late final List<TextEditingController> _otpControllers;
  late final List<FocusNode> _otpFocusNodes;

  Timer? _resendTimer;
  int _secondsRemaining = 0;
  late _RecoveryStep _step;
  bool _isLoading = false;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  String? _inlineError;

  @override
  void initState() {
    super.initState();
    _step = widget.startAtNewPassword
        ? _RecoveryStep.newPassword
        : _RecoveryStep.requestEmail;
    _otpControllers = List.generate(
      _codeLength,
      (_) => TextEditingController(),
    );
    _otpFocusNodes = List.generate(_codeLength, (_) => FocusNode());
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _emailController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    for (final c in _otpControllers) {
      c.dispose();
    }
    for (final n in _otpFocusNodes) {
      n.dispose();
    }
    super.dispose();
  }

  String get _otpCode => _otpControllers.map((c) => c.text).join();

  void _goBackToLogin() {
    if (_step == _RecoveryStep.newPassword) {
      ref.read(authRecoveryActiveProvider.notifier).state = false;
    }
    if (context.canPop()) {
      GoRouter.of(context).pop();
    } else {
      context.go(RoutePaths.login);
    }
  }

  void _startResendCountdown() {
    _resendTimer?.cancel();
    setState(() => _secondsRemaining = _resendDelaySeconds);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_secondsRemaining <= 1) {
        timer.cancel();
        setState(() => _secondsRemaining = 0);
      } else {
        setState(() => _secondsRemaining--);
      }
    });
  }

  String _friendlyError(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('rate limit') || lower.contains('too many')) {
      return 'Too many requests right now. Please wait a minute before trying again.';
    }
    if (lower.contains('expired') || lower.contains('invalid')) {
      return 'That code is invalid or expired. Request a fresh 6-digit code and try again.';
    }
    return raw;
  }

  Future<void> _handleSendCode({bool isResend = false}) async {
    final email = _emailController.text.trim();
    if (!_emailRe.hasMatch(email)) {
      setState(() => _inlineError = 'Please enter a valid email address.');
      return;
    }

    setState(() {
      _isLoading = true;
      _inlineError = null;
    });

    final result = await ref.read(resetPasswordForEmailProvider)(email);
    if (!mounted) return;

    setState(() => _isLoading = false);

    result.fold(
      (failure) =>
          setState(() => _inlineError = _friendlyError(failure.message)),
      (_) {
        _startResendCountdown();
        setState(() {
          _step = _RecoveryStep.verifyCode;
          _inlineError = null;
        });
        if (isResend) {
          context.showSnackbar('A new 6-digit reset code has been sent.');
        }
      },
    );
  }

  void _handleOtpChanged(int index, String value) {
    if (value.length > 1) {
      _distributeOtp(value, from: index);
      return;
    }
    if (value.isNotEmpty && index < _codeLength - 1) {
      _otpFocusNodes[index + 1].requestFocus();
    } else if (_otpControllers.every((c) => c.text.isNotEmpty)) {
      _otpFocusNodes[index].unfocus();
    }
    if (_inlineError != null) {
      setState(() => _inlineError = null);
    } else {
      setState(() {});
    }
  }

  void _distributeOtp(String value, {required int from}) {
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      _otpControllers[from].clear();
      setState(() {});
      return;
    }
    var lastFilled = from;
    for (var i = 0; from + i < _codeLength && i < digits.length; i++) {
      final target = from + i;
      _otpControllers[target].value = TextEditingValue(
        text: digits[i],
        selection: const TextSelection.collapsed(offset: 1),
      );
      lastFilled = target;
    }
    if (lastFilled >= _codeLength - 1) {
      _otpFocusNodes[lastFilled].unfocus();
    } else {
      _otpFocusNodes[lastFilled + 1].requestFocus();
    }
    setState(() => _inlineError = null);
  }

  KeyEventResult _handleOtpKey(int index, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.backspace &&
        _otpControllers[index].text.isEmpty &&
        index > 0) {
      _otpFocusNodes[index - 1].requestFocus();
      _otpControllers[index - 1].clear();
      setState(() {});
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _handleVerifyCode() async {
    final email = _emailController.text.trim();
    final token = _otpCode.trim();
    if (!_emailRe.hasMatch(email)) {
      setState(() {
        _step = _RecoveryStep.requestEmail;
        _inlineError = 'Please enter your account email address first.';
      });
      return;
    }
    if (token.length != _codeLength) {
      setState(() => _inlineError = 'Enter all 6 digits from your email.');
      return;
    }

    // Hold RouteGuard on this screen when Supabase emits signedIn for the
    // temporary recovery session returned by verifyOTP(type: recovery).
    ref.read(authRecoveryActiveProvider.notifier).state = true;
    setState(() {
      _isLoading = true;
      _inlineError = null;
    });

    final result = await ref.read(verifyRecoveryOtpProvider)(
      VerifyRecoveryOtpParams(email: email, token: token),
    );
    if (!mounted) return;

    setState(() => _isLoading = false);

    result.fold(
      (failure) {
        ref.read(authRecoveryActiveProvider.notifier).state = false;
        setState(() => _inlineError = _friendlyError(failure.message));
      },
      (_) {
        _resendTimer?.cancel();
        setState(() {
          _step = _RecoveryStep.newPassword;
          _inlineError = null;
        });
      },
    );
  }

  int _passwordStrengthScore(String password) {
    if (password.isEmpty) return 0;
    var score = 0;
    if (password.length >= 8) score++;
    if (password.length >= 12) score++;
    if (RegExp(r'[A-Z]').hasMatch(password)) score++;
    if (RegExp(r'[0-9]').hasMatch(password)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(password)) score++;
    return score;
  }

  Future<void> _handleUpdatePassword() async {
    final newPassword = _newPasswordController.text;
    final confirmPassword = _confirmPasswordController.text;

    if (newPassword.length < 8) {
      setState(() => _inlineError = 'Password must be at least 8 characters.');
      return;
    }
    if (newPassword != confirmPassword) {
      setState(() => _inlineError = 'Passwords do not match.');
      return;
    }

    setState(() {
      _isLoading = true;
      _inlineError = null;
    });

    final result = await ref.read(updatePasswordProvider)(newPassword);
    if (!mounted) return;

    await result.fold(
      (failure) async {
        setState(() {
          _isLoading = false;
          _inlineError = _friendlyError(failure.message);
        });
      },
      (_) async {
        ref.read(authRecoveryActiveProvider.notifier).state = false;
        try {
          await ref.read(sessionServiceProvider).signOutAndReset();
        } catch (_) {
          // Ensure user can still return cleanly to Sign In even if sign-out fails offline.
        }
        if (!mounted) return;
        setState(() => _isLoading = false);
        context.showSnackbar(
          'Password updated! Sign in with your new password.',
        );
        context.go(RoutePaths.login);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final title = switch (_step) {
      _RecoveryStep.requestEmail => 'Password Recovery',
      _RecoveryStep.verifyCode => 'Verify Reset Code',
      _RecoveryStep.newPassword => 'Set New Password',
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back to Sign In',
          onPressed: _goBackToLogin,
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildStepIndicator(scheme),
                  AppSpacing.vGapLg,
                  if (_inlineError != null) ...[
                    _buildErrorBanner(theme, scheme, _inlineError!),
                    AppSpacing.vGapMd,
                  ],
                  switch (_step) {
                    _RecoveryStep.requestEmail => _buildEmailStep(
                      theme,
                      scheme,
                    ),
                    _RecoveryStep.verifyCode => _buildCodeStep(theme, scheme),
                    _RecoveryStep.newPassword => _buildPasswordStep(
                      theme,
                      scheme,
                    ),
                  },
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepIndicator(ColorScheme scheme) {
    final activeIdx = _step.index;
    return Row(
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) AppSpacing.hGapXs,
          Expanded(
            child: Container(
              height: 4,
              decoration: BoxDecoration(
                color: i <= activeIdx
                    ? scheme.primary
                    : scheme.outlineVariant.withValues(alpha: 0.45),
                borderRadius: AppRadius.brPill,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildErrorBanner(
    ThemeData theme,
    ColorScheme scheme,
    String message,
  ) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: AppRadius.brCard,
        border: Border.all(color: scheme.error.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.error_outline_rounded,
            color: scheme.onErrorContainer,
            size: 20,
          ),
          AppSpacing.hGapSm,
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onErrorContainer,
                fontWeight: AppTypography.semiBold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmailStep(ThemeData theme, ColorScheme scheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        AppSpacing.vGapSm,
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.lock_reset_rounded,
            color: scheme.onPrimaryContainer,
            size: 40,
          ),
        ),
        AppSpacing.vGapLg,
        Text(
          'Reset your password',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: AppTypography.bold,
          ),
          textAlign: TextAlign.center,
        ),
        AppSpacing.vGapSm,
        Text(
          'Enter your email address and we will send a 6-digit recovery code along with a secure reset link.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
        AppSpacing.vGapXl,
        AppTextField(
          controller: _emailController,
          labelText: 'Email Address',
          hintText: 'you@example.com',
          prefixIcon: const Icon(Icons.email_outlined),
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _isLoading ? null : _handleSendCode(),
        ),
        AppSpacing.vGapLg,
        AppButton(
          text: _isLoading ? 'Sending Code...' : 'Send 6-Digit Reset Code',
          icon: Icons.send_outlined,
          isFullWidth: true,
          onPressed: _isLoading ? null : _handleSendCode,
          backgroundColor: scheme.primary,
          textColor: scheme.onPrimary,
          height: 48,
        ),
        AppSpacing.vGapSm,
        TextButton(
          onPressed: () {
            final email = _emailController.text.trim();
            if (!_emailRe.hasMatch(email)) {
              setState(
                () => _inlineError = 'Enter your email first, then tap here.',
              );
              return;
            }
            setState(() {
              _inlineError = null;
              _step = _RecoveryStep.verifyCode;
            });
          },
          child: const Text('Already have a 6-digit code?'),
        ),
        AppSpacing.vGapXs,
        TextButton.icon(
          icon: const Icon(Icons.arrow_back, size: 16),
          label: const Text('Back to Sign In'),
          onPressed: _goBackToLogin,
        ),
      ],
    );
  }

  Widget _buildCodeStep(ThemeData theme, ColorScheme scheme) {
    final canVerify = _otpCode.length == _codeLength && !_isLoading;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        AppSpacing.vGapSm,
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.mark_email_read_outlined,
            color: scheme.onPrimaryContainer,
            size: 40,
          ),
        ),
        AppSpacing.vGapLg,
        Text(
          'Enter the 6-digit code',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: AppTypography.bold,
          ),
          textAlign: TextAlign.center,
        ),
        AppSpacing.vGapSm,
        Text(
          'If an account exists for ${_emailController.text.trim()}, we sent a recovery code to your inbox.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
        AppSpacing.vGapXl,
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < _codeLength; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 48),
                  child: Focus(
                    onKeyEvent: (_, event) => _handleOtpKey(i, event),
                    child: TextField(
                      controller: _otpControllers[i],
                      focusNode: _otpFocusNodes[i],
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      maxLength: _codeLength,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: AppTypography.bold,
                      ),
                      decoration: const InputDecoration(
                        counterText: '',
                        contentPadding: EdgeInsets.symmetric(
                          vertical: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: AppRadius.brCard,
                        ),
                      ),
                      onChanged: (value) => _handleOtpChanged(i, value),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        AppSpacing.vGapLg,
        AppButton(
          text: _isLoading ? 'Verifying...' : 'Verify Code',
          icon: Icons.verified_outlined,
          isFullWidth: true,
          onPressed: canVerify ? _handleVerifyCode : null,
          backgroundColor: scheme.primary,
          textColor: scheme.onPrimary,
          height: 48,
        ),
        AppSpacing.vGapMd,
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Icon(Icons.info_outline, color: scheme.primary, size: 20),
              AppSpacing.hGapSm,
              Expanded(
                child: Text(
                  'Check your spam folder too. You can also tap the button in the email to reset in your browser.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
        AppSpacing.vGapMd,
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton(
              onPressed: () => setState(() {
                _inlineError = null;
                _step = _RecoveryStep.requestEmail;
              }),
              child: const Text('Change email'),
            ),
            const Text('·'),
            TextButton(
              onPressed: (_secondsRemaining == 0 && !_isLoading)
                  ? () => _handleSendCode(isResend: true)
                  : null,
              child: Text(
                _secondsRemaining > 0
                    ? 'Resend in ${_secondsRemaining}s'
                    : 'Resend code',
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPasswordStep(ThemeData theme, ColorScheme scheme) {
    final newPass = _newPasswordController.text;
    final confirmPass = _confirmPasswordController.text;
    final score = _passwordStrengthScore(newPass);
    final mismatch = confirmPass.isNotEmpty && newPass != confirmPass;

    final strengthLabel = score <= 2
        ? 'Weak'
        : score <= 4
        ? 'Moderate'
        : 'Strong';
    final strengthColor = score <= 2
        ? scheme.error
        : score <= 4
        ? scheme.tertiary
        : scheme.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSpacing.vGapSm,
        Center(
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.password_rounded,
              color: scheme.onPrimaryContainer,
              size: 40,
            ),
          ),
        ),
        AppSpacing.vGapLg,
        Text(
          'Create a new password',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: AppTypography.bold,
          ),
          textAlign: TextAlign.center,
        ),
        AppSpacing.vGapSm,
        Text(
          'Use at least 8 characters combining uppercase letters, numbers, and symbols.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
        AppSpacing.vGapXl,
        AppTextField(
          controller: _newPasswordController,
          labelText: 'New Password',
          hintText: 'At least 8 characters',
          prefixIcon: const Icon(Icons.lock_outline),
          suffixIcon: _obscureNew
              ? Icons.visibility_off_outlined
              : Icons.visibility_outlined,
          onSuffixIconTap: () => setState(() => _obscureNew = !_obscureNew),
          obscureText: _obscureNew,
          onChanged: (_) => setState(() => _inlineError = null),
        ),
        if (newPass.isNotEmpty) ...[
          AppSpacing.vGapXs,
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Strength',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              Text(
                strengthLabel,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: strengthColor,
                  fontWeight: AppTypography.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: AppRadius.brPill,
            child: LinearProgressIndicator(
              value: (score / 5).clamp(0.0, 1.0),
              minHeight: 5,
              backgroundColor: scheme.surfaceContainerHighest,
              valueColor: AlwaysStoppedAnimation<Color>(strengthColor),
            ),
          ),
        ],
        AppSpacing.vGapMd,
        AppTextField(
          controller: _confirmPasswordController,
          labelText: 'Confirm New Password',
          hintText: 'Re-enter your new password',
          prefixIcon: const Icon(Icons.lock_outline),
          suffixIcon: _obscureConfirm
              ? Icons.visibility_off_outlined
              : Icons.visibility_outlined,
          onSuffixIconTap: () =>
              setState(() => _obscureConfirm = !_obscureConfirm),
          obscureText: _obscureConfirm,
          errorText: mismatch ? 'Passwords do not match.' : null,
          textInputAction: TextInputAction.done,
          onChanged: (_) => setState(() => _inlineError = null),
          onSubmitted: (_) =>
              (_isLoading || mismatch) ? null : _handleUpdatePassword(),
        ),
        AppSpacing.vGapLg,
        AppButton(
          text: _isLoading ? 'Updating Password...' : 'Save New Password',
          icon: Icons.check_circle_outline,
          isFullWidth: true,
          onPressed: (_isLoading || mismatch) ? null : _handleUpdatePassword,
          backgroundColor: scheme.primary,
          textColor: scheme.onPrimary,
          height: 48,
        ),
        AppSpacing.vGapSm,
        Center(
          child: TextButton(
            onPressed: _goBackToLogin,
            child: const Text('Cancel and return to Sign In'),
          ),
        ),
      ],
    );
  }
}
