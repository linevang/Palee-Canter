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
import '../../data/repositories/auth_repository.dart';

class ForgotPasswordPage extends ConsumerStatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  ConsumerState<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends ConsumerState<ForgotPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _newPasswordCtrl = TextEditingController();
  String _countryCode = '+856';
  bool _otpSent = false;
  bool _loading = false;
  bool _obscure = true;
  String? _errorText;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    _newPasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    setState(() => _errorText = null);
    if (Validators.phoneLocal(_phoneCtrl.text) != null) {
      _formKey.currentState?.validate();
      return;
    }
    setState(() => _loading = true);
    try {
      final phoneE164 = Validators.toE164(_countryCode, _phoneCtrl.text);
      await ref.read(authRepositoryProvider).sendPasswordResetOtp(phoneE164);
      if (!mounted) return;
      setState(() => _otpSent = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Reset OTP sent to $phoneE164')),
      );
    } catch (e) {
      if (mounted) setState(() => _errorText = ErrorService.message(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resetPassword() async {
    setState(() => _errorText = null);
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final phoneE164 = Validators.toE164(_countryCode, _phoneCtrl.text);
      await ref.read(authRepositoryProvider).verifyPasswordResetOtpAndUpdate(
            phoneE164: phoneE164,
            otpCode: _otpCtrl.text.trim(),
            newPassword: _newPasswordCtrl.text,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password updated. You can now sign in.')),
      );
      context.pop();
    } catch (e) {
      if (mounted) setState(() => _errorText = ErrorService.message(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Recover password',
          style: AppTypography.sectionTitle.copyWith(fontSize: 18),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Verify your phone number with an SMS code to set a new password.',
                  style: AppTypography.body.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 20),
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
                  const SizedBox(height: 14),
                ],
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
                          items: const ['+856', '+66', '+84', '+86', '+1']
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
                        decoration: const InputDecoration(hintText: '20 5555 1234'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (!_otpSent)
                  AppButton(
                    label: 'Send recovery OTP',
                    isLoading: _loading,
                    onPressed: _sendOtp,
                  ),
                if (_otpSent) ...[
                  Text(
                    '6-digit code',
                    style: AppTypography.caption.copyWith(fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 10),
                  AppOtpInput(
                    controller: _otpCtrl,
                    autofocus: true,
                    enabled: !_loading,
                  ),
                  const SizedBox(height: 14),
                  AppInput(
                    label: 'New password',
                    controller: _newPasswordCtrl,
                    obscureText: _obscure,
                    validator: (v) => Validators.password(v, config.passwordPolicy),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscure ? Icons.visibility_off : Icons.visibility,
                        color: AppColors.textSecondary,
                      ),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  const SizedBox(height: 22),
                  AppButton(
                    label: 'Update password',
                    isLoading: _loading,
                    onPressed: _resetPassword,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
