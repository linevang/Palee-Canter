import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_names.dart';
import '../../../../core/services/error_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/skeleton.dart';
import '../providers/messages_provider.dart';

class MessagesListPage extends ConsumerWidget {
  const MessagesListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groupsAsync = ref.watch(myChatGroupsProvider);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.green,
          backgroundColor: AppColors.surface,
          onRefresh: () => ref.refresh(myChatGroupsProvider.future),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              const SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.screenHorizontal,
                  16,
                  AppSpacing.screenHorizontal,
                  12,
                ),
                sliver: SliverToBoxAdapter(
                  child: Text('Messages', style: AppTypography.screenTitle),
                ),
              ),
              groupsAsync.when(
                loading: () => const SliverFillRemaining(
                  child: ChatListSkeleton(),
                ),
                error: (err, _) => SliverFillRemaining(
                  child: EmptyState(
                    icon: Icons.wifi_off_rounded,
                    title: 'Could not load chats',
                    subtitle: ErrorService.message(err),
                    actionLabel: 'Retry',
                    onAction: () => ref.invalidate(myChatGroupsProvider),
                  ),
                ),
                data: (groups) {
                  if (groups.isEmpty) {
                    return const SliverFillRemaining(
                      child: EmptyState(
                        icon: Icons.forum_outlined,
                        title: 'No group chats yet',
                        subtitle:
                            'When you are enrolled or assigned to a class, its group chat appears here automatically.',
                      ),
                    );
                  }

                  return SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.screenHorizontal,
                      vertical: 4,
                    ),
                    sliver: SliverList.separated(
                      itemCount: groups.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: AppSpacing.itemGap),
                      itemBuilder: (context, index) {
                        final g = groups[index];
                        return GestureDetector(
                          onTap: () async {
                            await context.push('${RouteNames.chatDetail}/${g.id}');
                            ref.invalidate(myChatGroupsProvider);
                          },
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius:
                                  BorderRadius.circular(AppSpacing.cardRadius),
                            ),
                            child: Row(
                              children: [
                                g.isStaff
                                    ? Container(
                                        width: 48,
                                        height: 48,
                                        decoration: const BoxDecoration(
                                          color: AppColors.greenTint,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.admin_panel_settings_rounded,
                                          color: AppColors.greenLight,
                                        ),
                                      )
                                    : AppAvatar(
                                        name: g.name,
                                        imageUrl: g.avatarUrl,
                                        radius: 24,
                                        backgroundColor: AppColors.surfaceElevated,
                                      ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              g.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTypography.sectionTitle,
                                            ),
                                          ),
                                          if (g.lastMessageAt != null)
                                            Text(
                                              DateFormatter.formatChatTimestamp(
                                                g.lastMessageAt!,
                                              ),
                                              style: AppTypography.caption,
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              g.lastMessagePreview ??
                                                  'No messages yet',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTypography.caption,
                                            ),
                                          ),
                                          if (g.unreadCount > 0) ...[
                                            const SizedBox(width: 8),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: AppColors.green,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                '${g.unreadCount}',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.textPrimary,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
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
      ),
    );
  }
}
