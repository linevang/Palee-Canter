import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/services/error_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/repositories/posts_repository.dart';
import '../providers/posts_provider.dart';

class CreatePostSheet extends ConsumerStatefulWidget {
  const CreatePostSheet({super.key});

  @override
  ConsumerState<CreatePostSheet> createState() => _CreatePostSheetState();
}

class _CreatePostSheetState extends ConsumerState<CreatePostSheet> {
  final _contentCtrl = TextEditingController();
  final _picker = ImagePicker();
  Uint8List? _imageBytes;
  String _imageExt = 'jpg';
  bool _publishing = false;
  String? _error;

  @override
  void dispose() {
    _contentCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 84,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final ext = picked.name.split('.').last.toLowerCase();
      if (mounted) {
        setState(() {
          _imageBytes = bytes;
          _imageExt = ['png', 'webp', 'jpg', 'jpeg'].contains(ext) ? ext : 'jpg';
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = ErrorService.message(e));
    }
  }

  Future<void> _publish() async {
    if (_publishing) return;
    final text = _contentCtrl.text.trim();
    if (text.isEmpty && _imageBytes == null) {
      setState(() => _error = 'Add text or select an image before publishing.');
      return;
    }

    final userId = ref.read(authSessionProvider).profile?.id;
    if (userId == null) return;

    setState(() {
      _publishing = true;
      _error = null;
    });

    try {
      await ref.read(postsRepositoryProvider).createPost(
            authorId: userId,
            content: text,
            imageBytes: _imageBytes,
            imageExtension: _imageExt,
          );
      await ref.read(postsFeedProvider.notifier).loadInitial(keepExisting: true);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = ErrorService.message(e));
    } finally {
      if (mounted) setState(() => _publishing = false);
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
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('New news post', style: AppTypography.sectionTitle),
                ),
                TextButton(
                  onPressed: _publishing ? null : () => Navigator.of(context).pop(),
                  child: Text(
                    'Cancel',
                    style: AppTypography.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_error != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.redTint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _error!,
                  style: AppTypography.caption.copyWith(color: AppColors.redLight),
                ),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _contentCtrl,
              maxLines: 5,
              minLines: 3,
              style: AppTypography.body,
              decoration: const InputDecoration(
                hintText: 'Share an announcement, schedule update, or news...',
              ),
            ),
            const SizedBox(height: 12),
            if (_imageBytes != null) ...[
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      _imageBytes!,
                      width: double.infinity,
                      height: 180,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: GestureDetector(
                      onTap: _publishing
                          ? null
                          : () => setState(() => _imageBytes = null),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: const BoxDecoration(
                          color: Colors.black87,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                AppButton(
                  label: _imageBytes == null ? 'Add image' : 'Change image',
                  icon: Icons.image_outlined,
                  variant: AppButtonVariant.neutral,
                  expand: false,
                  height: 44,
                  onPressed: _publishing ? null : _pickImage,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppButton(
                    label: _publishing ? 'Publishing...' : 'Publish',
                    isLoading: _publishing,
                    height: 44,
                    onPressed: _publish,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
