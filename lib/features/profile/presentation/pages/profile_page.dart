import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../../../core/services/error_service.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_input.dart';
import '../../../../core/widgets/confirmation_dialog.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../shared/models/user_role.dart';
import '../../../auth/data/repositories/auth_repository.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/repositories/profile_repository.dart';

final mySubjectsSummaryProvider =
    FutureProvider.autoDispose<List<String>>((ref) async {
  final profile = ref.watch(authSessionProvider).profile;
  if (profile == null || !SupabaseService.isInitialized) return [];
  return ref.read(profileRepositoryProvider).fetchUserSubjectSummaries(
        userId: profile.id,
        role: profile.role,
      );
});

class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authSessionProvider);
    final profile = session.profile;

    if (session.isLoading) {
      return const Scaffold(body: SafeArea(child: ProfileSkeleton()));
    }
    if (profile == null) {
      return const Scaffold(body: SizedBox.shrink());
    }

    final subjectsAsync = ref.watch(mySubjectsSummaryProvider);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screenHorizontal,
            vertical: 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Profile', style: AppTypography.screenTitle),
              const SizedBox(height: 20),
              Center(
                child: Column(
                  children: [
                    AppAvatar(
                      name: profile.fullName,
                      imageUrl: profile.avatarUrl,
                      radius: 44,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      profile.fullName,
                      style: AppTypography.screenTitle.copyWith(fontSize: 22),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.greenTint,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            profile.role.label,
                            style: AppTypography.caption.copyWith(
                              color: AppColors.greenLight,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'ID: ${profile.publicId}',
                            style: AppTypography.tabular.copyWith(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(AppSpacing.cardPadding),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Personal information', style: AppTypography.sectionTitle),
                    const SizedBox(height: 12),
                    _InfoRow(
                      label: 'Phone',
                      value: profile.phoneE164 ?? 'Not set',
                    ),
                    const SizedBox(height: 10),
                    _InfoRow(
                      label: 'Date of birth',
                      value: profile.dateOfBirth != null
                          ? DateFormat('d MMM yyyy').format(profile.dateOfBirth!)
                          : 'Not set',
                    ),
                  ],
                ),
              ),
              if (profile.role != UserRole.admin) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.cardPadding),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile.role == UserRole.teacher
                            ? 'Assigned classes'
                            : 'Enrolled subjects',
                        style: AppTypography.sectionTitle,
                      ),
                      const SizedBox(height: 10),
                      subjectsAsync.when(
                        loading: () => const SkeletonBox(height: 20, width: 160),
                        error: (_, __) => const Text(
                          'Unable to load subjects',
                          style: AppTypography.caption,
                        ),
                        data: (items) {
                          if (items.isEmpty) {
                            return const Text(
                              'No classes assigned yet.',
                              style: AppTypography.caption,
                            );
                          }
                          return Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: items
                                .map(
                                  (e) => Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.surfaceElevated,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(e, style: AppTypography.caption),
                                  ),
                                )
                                .toList(),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 22),
              AppButton(
                label: 'Edit profile',
                icon: Icons.edit_outlined,
                variant: AppButtonVariant.neutral,
                onPressed: () async {
                  await showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: AppColors.surface,
                    builder: (_) => const _EditProfileSheet(),
                  );
                },
              ),
              const SizedBox(height: 10),
              AppButton(
                label: 'Change password',
                icon: Icons.lock_outline_rounded,
                variant: AppButtonVariant.neutral,
                onPressed: () async {
                  await showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: AppColors.surface,
                    builder: (_) => const _ChangePasswordSheet(),
                  );
                },
              ),
              const SizedBox(height: 10),
              AppButton(
                label: 'Log out',
                icon: Icons.logout_rounded,
                variant: AppButtonVariant.secondaryRed,
                onPressed: () async {
                  final ok = await showConfirmationDialog(
                    context,
                    title: 'Log out',
                    message: 'Are you sure you want to log out?',
                    confirmLabel: 'Log out',
                    destructive: true,
                  );
                  if (ok) {
                    await ref.read(authSessionProvider.notifier).signOut();
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label, style: AppTypography.caption)),
        Text(value, style: AppTypography.tabular.copyWith(fontSize: 14)),
      ],
    );
  }
}

class _EditProfileSheet extends ConsumerStatefulWidget {
  const _EditProfileSheet();

  @override
  ConsumerState<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends ConsumerState<_EditProfileSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _firstCtrl;
  late final TextEditingController _lastCtrl;
  DateTime? _dob;
  Uint8List? _avatarBytes;
  String _avatarExt = 'jpg';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final p = ref.read(authSessionProvider).profile!;
    _firstCtrl = TextEditingController(text: p.firstName);
    _lastCtrl = TextEditingController(text: p.lastName);
    _dob = p.dateOfBirth;
  }

  @override
  void dispose() {
    _firstCtrl.dispose();
    _lastCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      imageQuality: 85,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    final ext = picked.name.split('.').last.toLowerCase();
    if (mounted) {
      setState(() {
        _avatarBytes = bytes;
        _avatarExt = ['png', 'webp', 'jpg', 'jpeg'].contains(ext) ? ext : 'jpg';
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    final profile = ref.read(authSessionProvider).profile;
    if (profile == null) return;

    setState(() => _saving = true);
    try {
      await ref.read(profileRepositoryProvider).updatePersonalInfo(
            userId: profile.id,
            firstName: _firstCtrl.text,
            lastName: _lastCtrl.text,
            dateOfBirth: _dob,
            newAvatarBytes: _avatarBytes,
            avatarExt: _avatarExt,
          );
      await ref.read(authSessionProvider.notifier).refreshProfile();
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ErrorService.message(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenHorizontal,
        16,
        AppSpacing.screenHorizontal,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Edit profile', style: AppTypography.sectionTitle),
              const SizedBox(height: 14),
              AppButton(
                label: _avatarBytes == null ? 'Change profile photo' : 'Photo selected',
                icon: Icons.photo_camera_outlined,
                variant: AppButtonVariant.neutral,
                height: 44,
                onPressed: _pickAvatar,
              ),
              const SizedBox(height: 14),
              AppInput(
                label: 'First name',
                controller: _firstCtrl,
                maxLength: 50,
                validator: (v) => Validators.requiredName(v, fieldName: 'First name'),
              ),
              const SizedBox(height: 12),
              AppInput(
                label: 'Last name',
                controller: _lastCtrl,
                maxLength: 50,
                validator: (v) => Validators.requiredName(v, fieldName: 'Last name'),
              ),
              const SizedBox(height: 12),
              AppInput(
                label: 'Date of birth',
                readOnly: true,
                hintText: _dob != null
                    ? DateFormat('d MMM yyyy').format(_dob!)
                    : 'Select date of birth',
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _dob ?? DateTime(2005, 1, 1),
                    firstDate: DateTime(1940),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null && mounted) setState(() => _dob = picked);
                },
              ),
              const SizedBox(height: 20),
              AppButton(
                label: 'Save changes',
                isLoading: _saving,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChangePasswordSheet extends ConsumerStatefulWidget {
  const _ChangePasswordSheet();

  @override
  ConsumerState<_ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends ConsumerState<_ChangePasswordSheet> {
  final _formKey = GlobalKey<FormState>();
  final _passCtrl = TextEditingController();
  bool _obscure = true;
  bool _saving = false;

  @override
  void dispose() {
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() => _saving = true);
    try {
      await ref.read(authRepositoryProvider).changePassword(_passCtrl.text);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password changed successfully.')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ErrorService.message(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final policy = ref.watch(appConfigProvider).passwordPolicy;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenHorizontal,
        16,
        AppSpacing.screenHorizontal,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Change password', style: AppTypography.sectionTitle),
            const SizedBox(height: 14),
            AppInput(
              label: 'New password (${policy.minLength}–${policy.maxLength} letters & numbers)',
              controller: _passCtrl,
              obscureText: _obscure,
              validator: (v) => Validators.password(v, policy),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscure ? Icons.visibility_off : Icons.visibility,
                  color: AppColors.textSecondary,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            const SizedBox(height: 18),
            AppButton(
              label: 'Update password',
              isLoading: _saving,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
