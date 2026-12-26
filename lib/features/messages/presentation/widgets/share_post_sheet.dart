import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../core/services/error_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../posts/data/models/post_model.dart';
import '../../data/repositories/messages_repository.dart';
import '../providers/messages_provider.dart';

class SharePostSheet extends ConsumerStatefulWidget {
  const SharePostSheet({super.key, required this.post});
  final PostModel post;

  @override
  ConsumerState<SharePostSheet> createState() => _SharePostSheetState();
}

class _SharePostSheetState extends ConsumerState<SharePostSheet> {
  String? _sharingGroupId;

  Future<void> _shareToGroup(String groupId, String groupName) async {
    final userId = ref.read(authSessionProvider).profile?.id;
    if (userId == null) return;
    setState(() => _sharingGroupId = groupId);
    try {
      await ref.read(messagesRepositoryProvider).sharePostToGroup(
            groupId: groupId,
            senderId: userId,
            postId: widget.post.id,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Shared to $groupName')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ErrorService.message(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _sharingGroupId = null);
    }
  }

  Future<void> _shareExternal() async {
    final text = [
      if (widget.post.content != null && widget.post.content!.isNotEmpty)
        widget.post.content!,
      if (widget.post.imageUrl != null) widget.post.imageUrl!,
    ].join('\n\n');
    await Share.share(text.isEmpty ? 'News from Palee Cantre' : text);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final groupsAsync = ref.watch(myChatGroupsProvider);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenHorizontal,
          16,
          AppSpacing.screenHorizontal,
          20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Share post', style: AppTypography.sectionTitle),
            const SizedBox(height: 12),
            AppButton(
              label: 'Share via device apps',
              icon: Icons.ios_share_rounded,
              variant: AppButtonVariant.neutral,
              onPressed: _shareExternal,
            ),
            const SizedBox(height: 18),
            Text(
              'Or send to an authorized chat group',
              style: AppTypography.caption,
            ),
            const SizedBox(height: 10),
            groupsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(16),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.green),
                ),
              ),
              error: (_, __) => const Text(
                'Could not load your chat groups.',
                style: AppTypography.caption,
              ),
              data: (groups) {
                if (groups.isEmpty) {
                  return const Text(
                    'No authorized chat groups available.',
                    style: AppTypography.caption,
                  );
                }
                return ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 240),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: groups.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final g = groups[i];
                      final busy = _sharingGroupId == g.id;
                      return GestureDetector(
                        onTap: busy ? null : () => _shareToGroup(g.id, g.name),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.group_rounded,
                                size: 20,
                                color: AppColors.greenLight,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(g.name, style: AppTypography.bodyMedium),
                              ),
                              if (busy)
                                const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.green,
                                  ),
                                )
                              else
                                const Icon(
                                  Icons.send_rounded,
                                  size: 18,
                                  color: AppColors.textSecondary,
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
