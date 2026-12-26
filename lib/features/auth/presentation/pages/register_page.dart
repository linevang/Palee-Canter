import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/services/error_service.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_input.dart';
import '../../../../core/widgets/app_otp_input.dart';
import '../../../../shared/providers/locale_provider.dart';
import '../../data/repositories/auth_repository.dart';
import '../providers/auth_provider.dart';

class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  final _page1FormKey = GlobalKey<FormState>();
  final _page2FormKey = GlobalKey<FormState>();

  final _firstNameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();

  int _step = 0; // 0 = Account info, 1 = Phone verification
  String _publicId = '';
  bool _loadingId = true;
  bool _obscurePassword = true;
  String _countryCode = '+856';
  bool _otpSent = false;
  bool _sendingOtp = false;
  bool _verifying = false;
  int _resendSeconds = 0;
  Timer? _timer;
  String? _errorText;
  OtpInputStatus _otpStatus = OtpInputStatus.normal;

  static const _countryCodes = ['+856', '+66', '+84', '+86', '+1'];

  @override
  void initState() {
    super.initState();
    _generatePublicId();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _passwordCtrl.dispose();
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  Future<void> _generatePublicId() async {
    setState(() => _loadingId = true);
    try {
      if (SupabaseService.isInitialized) {
        final id = await ref.read(authRepositoryProvider).generateUniquePublicId();
        if (mounted) setState(() => _publicId = id);
      } else {
        if (mounted) setState(() => _publicId = '27AB');
      }
    } catch (_) {
      if (mounted) setState(() => _publicId = '27AB');
    } finally {
      if (mounted) setState(() => _loadingId = false);
    }
  }

  void _startCountdown() {
    _timer?.cancel();
    setState(() => _resendSeconds = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds--);
      }
    });
  }

  void _continueToStep2() {
    FocusScope.of(context).unfocus();
    setState(() => _errorText = null);
    if (!_page1FormKey.currentState!.validate()) return;
    setState(() => _step = 1);
  }

  Future<void> _sendOtp() async {
    FocusScope.of(context).unfocus();
    setState(() => _errorText = null);
    if (Validators.phoneLocal(_phoneCtrl.text) != null) {
      _page2FormKey.currentState?.validate();
      return;
    }
    if (!SupabaseService.isInitialized) {
      setState(() => _errorText = 'Supabase is not configured.');
      return;
    }

    setState(() => _sendingOtp = true);
    try {
      final phoneE164 = Validators.toE164(_countryCode, _phoneCtrl.text);
      if (_otpSent) {
        await ref.read(authRepositoryProvider).resendRegistrationOtp(phoneE164);
      } else {
        await ref.read(authRepositoryProvider).sendRegistrationOtp(
              phoneE164: phoneE164,
              password: _passwordCtrl.text,
            );
      }
      if (!mounted) return;
      setState(() => _otpSent = true);
      _startCountdown();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Verification code sent to $phoneE164')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorText = ErrorService.message(e));
    } finally {
      if (mounted) setState(() => _sendingOtp = false);
    }
  }

  Future<void> _completeRegistration() async {
    if (_verifying) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _errorText = null;
      _otpStatus = OtpInputStatus.normal;
    });
    if (!_page2FormKey.currentState!.validate()) return;
    final otpErr = Validators.otpCode(_otpCtrl.text);
    if (otpErr != null) {
      setState(() {
        _errorText = otpErr;
        _otpStatus = OtpInputStatus.error;
      });
      return;
    }
    if (!_otpSent) {
      setState(() => _errorText = 'Please request an OTP code first.');
      return;
    }

    setState(() => _verifying = true);
    try {
      final phoneE164 = Validators.toE164(_countryCode, _phoneCtrl.text);
      final profile =
          await ref.read(authRepositoryProvider).verifyOtpAndCompleteRegistration(
                phoneE164: phoneE164,
                otpCode: _otpCtrl.text.trim(),
                firstName: _firstNameCtrl.text,
                lastName: _lastNameCtrl.text,
                publicId: _publicId,
              );
      if (!mounted) return;
      setState(() => _otpStatus = OtpInputStatus.success);
      await Future.delayed(const Duration(milliseconds: 220));
      if (!mounted) return;
      ref.read(authSessionProvider.notifier).setProfile(profile);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorText = ErrorService.message(e);
        _otpStatus = OtpInputStatus.error;
      });
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(ref.watch(languageProvider));
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (_step == 1) {
              setState(() {
                _step = 0;
                _errorText = null;
              });
            } else {
              context.pop();
            }
          },
        ),
        title: Text(
          _step == 0 ? s.registerTitle : s.verifyPhoneTitle,
          style: AppTypography.sectionTitle.copyWith(fontSize: 18),
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 14),
            child: Center(child: LanguageTogglePill()),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screenHorizontal,
            vertical: AppSpacing.itemGap,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ProgressIndicatorBar(step: _step),
                  const SizedBox(height: 24),
                  if (_errorText != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.redTint,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _errorText!,
                        style: AppTypography.caption.copyWith(color: AppColors.redLight),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (_step == 0) _buildPage1() else _buildPage2(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPage1() {
    final config = ref.watch(appConfigProvider);
    final s = AppStrings(ref.watch(languageProvider));
    return Form(
      key: _page1FormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.accountInfo, style: AppTypography.screenTitle),
          const SizedBox(height: 6),
          Text(
            s.accountInfoSub,
            style: AppTypography.body.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.greenTint,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _loadingId ? '----' : _publicId,
                    style: AppTypography.tabular.copyWith(
                      color: AppColors.greenLight,
                      fontSize: 17,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.yourPublicId, style: AppTypography.sectionTitle),
                      const SizedBox(height: 2),
                      Text(
                        s.publicIdSub,
                        style: AppTypography.caption,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _loadingId ? null : _generatePublicId,
                  icon: const Icon(Icons.refresh_rounded, color: AppColors.textSecondary),
                  tooltip: 'Generate another ID',
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          AppInput(
            label: s.firstName,
            controller: _firstNameCtrl,
            maxLength: 50,
            textInputAction: TextInputAction.next,
            validator: (v) => Validators.requiredName(v, fieldName: s.firstName),
          ),
          const SizedBox(height: 14),
          AppInput(
            label: s.lastName,
            controller: _lastNameCtrl,
            maxLength: 50,
            textInputAction: TextInputAction.next,
            validator: (v) => Validators.requiredName(v, fieldName: s.lastName),
          ),
          const SizedBox(height: 14),
          AppInput(
            label:
                '${s.password} (${config.passwordPolicy.minLength}–${config.passwordPolicy.maxLength})',
            controller: _passwordCtrl,
            obscureText: _obscurePassword,
            maxLength: config.passwordPolicy.maxLength,
            textInputAction: TextInputAction.done,
            validator: (v) => Validators.password(v, config.passwordPolicy),
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_off_rounded
                    : Icons.visibility_rounded,
                color: AppColors.textSecondary,
              ),
              onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
            ),
          ),
          const SizedBox(height: 26),
          AppButton(
            label: s.continueLabel,
            onPressed: _continueToStep2,
          ),
        ],
      ),
    );
  }

  Widget _buildPage2() {
    final s = AppStrings(ref.watch(languageProvider));
    return Form(
      key: _page2FormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.phoneVerification, style: AppTypography.screenTitle),
          const SizedBox(height: 6),
          Text(
            s.phoneVerificationSub,
            style: AppTypography.body.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 22),
          Text(
            s.phoneNumber,
            style: AppTypography.caption.copyWith(fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _countryCode,
                    dropdownColor: AppColors.surfaceElevated,
                    style: AppTypography.tabular,
                    items: _countryCodes
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _countryCode = v);
                    },
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  validator: Validators.phoneLocal,
                  style: AppTypography.tabular,
                  cursorColor: AppColors.green,
                  decoration: const InputDecoration(hintText: '20 5555 1234'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          AppButton(
            label: _resendSeconds > 0
                ? '${s.resendOtp} (${_resendSeconds}s)'
                : (_otpSent ? s.resendOtp : s.sendOtp),
            variant: AppButtonVariant.secondaryGreen,
            isLoading: _sendingOtp,
            onPressed: (_resendSeconds > 0 || _sendingOtp) ? null : _sendOtp,
          ),
          const SizedBox(height: 20),
          Text(
            s.otpLabel,
            style: AppTypography.caption.copyWith(fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 10),
          AppOtpInput(
            controller: _otpCtrl,
            status: _otpStatus,
            autofocus: _otpSent,
            enabled: !_verifying,
            onChanged: (_) {
              if (_otpStatus != OtpInputStatus.normal) {
                setState(() => _otpStatus = OtpInputStatus.normal);
              }
            },
            onCompleted: (_) => _completeRegistration(),
          ),
          const SizedBox(height: 26),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: s.back,
                  variant: AppButtonVariant.neutral,
                  onPressed: _verifying
                      ? null
                      : () => setState(() {
                            _step = 0;
                            _errorText = null;
                          }),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: AppButton(
                  label: s.completeRegistration,
                  isLoading: _verifying,
                  onPressed: _completeRegistration,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProgressIndicatorBar extends StatelessWidget {
  const _ProgressIndicatorBar({required this.step});
  final int step;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step ${step + 1} of 2',
          style: AppTypography.caption.copyWith(
            color: AppColors.greenLight,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Container(
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.green,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 4,
                decoration: BoxDecoration(
                  color: step >= 1 ? AppColors.green : AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
