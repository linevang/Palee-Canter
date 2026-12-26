import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

enum AppLanguage {
  english,
  lao;

  String get code => this == AppLanguage.lao ? 'lo' : 'en';
  String get shortLabel => this == AppLanguage.lao ? 'ລາວ' : 'EN';
}

final languageProvider = StateProvider<AppLanguage>((ref) => AppLanguage.english);

class AppStrings {
  const AppStrings(this.lang);
  final AppLanguage lang;

  bool get isLao => lang == AppLanguage.lao;

  String get welcomeBack => isLao ? 'ຍິນດີຕ້ອນຮັບກັບຄືນ' : 'Welcome back';
  String get loginSubtitle => isLao
      ? 'ເຂົ້າສູ່ລະບົບດ້ວຍເບີໂທ ແລະ ລະຫັດຜ່ານ ເພື່ອເບິ່ງຕາຕະລາງຮຽນ, ຂ່າວສານ ແລະ ກຸ່ມແຊັດ.'
      : 'Sign in with your phone number and password to view schedules, news, and class chats.';
  String get phoneNumber => isLao ? 'ເບີໂທລະສັບ' : 'Phone number';
  String get password => isLao ? 'ລະຫັດຜ່ານ' : 'Password';
  String get forgotPassword => isLao ? 'ລືມລະຫັດຜ່ານ?' : 'Forgot password?';
  String get signIn => isLao ? 'ເຂົ້າສູ່ລະບົບ' : 'Sign in';
  String get newStudent => isLao ? 'ນັກຮຽນໃໝ່? ' : 'New student? ';
  String get createAccount => isLao ? 'ສ້າງບັນຊີ' : 'Create account';

  String get registerTitle => isLao ? 'ສ້າງບັນຊີ' : 'Create account';
  String get verifyPhoneTitle => isLao ? 'ຢືນຢັນເບີໂທ' : 'Verify phone';
  String get accountInfo => isLao ? 'ຂໍ້ມູນບັນຊີ' : 'Account information';
  String get accountInfoSub => isLao
      ? 'ປ້ອນຊື່ ແລະ ລະຫັດຜ່ານຂອງທ່ານ. ລະຫັດນັກຮຽນຈະຖືກສ້າງອັດຕະໂນມັດ.'
      : 'Enter your name and password. Your student ID is generated automatically.';
  String get yourPublicId => isLao ? 'ລະຫັດປະຈຳຕົວຂອງທ່ານ' : 'Your Public ID';
  String get publicIdSub => isLao
      ? 'ໃຊ້ສຳລັບບັນທຶກຂອງໂຮງຮຽນ ແລະ ການເຊັກຊື່'
      : 'Used for school records and attendance';
  String get firstName => isLao ? 'ຊື່' : 'First name';
  String get lastName => isLao ? 'ນາມສະກຸນ' : 'Last name';
  String get continueLabel => isLao ? 'ສືບຕໍ່' : 'Continue';
  String get phoneVerification => isLao ? 'ຢືນຢັນເບີໂທລະສັບ' : 'Phone verification';
  String get phoneVerificationSub => isLao
      ? 'ພວກເຮົາຈະສົ່ງລະຫັດ SMS 6 ຕົວເລກ ເພື່ອຢືນຢັນເບີໂທ ແລະ ເປີດໃຊ້ບັນຊີນັກຮຽນ.'
      : 'We will send a 6-digit SMS code to verify your number and activate your student profile.';
  String get sendOtp => isLao ? 'ສົ່ງລະຫັດ OTP' : 'Send OTP';
  String get resendOtp => isLao ? 'ສົ່ງ OTP ອີກຄັ້ງ' : 'Resend OTP';
  String get otpLabel => isLao ? 'ລະຫັດຢືນຢັນ 6 ຕົວເລກ' : '6-digit verification code';
  String get back => isLao ? 'ກັບຄືນ' : 'Back';
  String get completeRegistration => isLao ? 'ສຳເລັດການລົງທະບຽນ' : 'Complete registration';
}

class LanguageTogglePill extends ConsumerWidget {
  const LanguageTogglePill({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(languageProvider);

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: AppLanguage.values.map((lang) {
          final selected = lang == current;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => ref.read(languageProvider.notifier).state = lang,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: selected ? AppColors.greenTint : Colors.transparent,
                borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
              ),
              child: Text(
                lang.shortLabel,
                style: AppTypography.caption.copyWith(
                  color: selected ? AppColors.greenLight : AppColors.textSecondary,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
