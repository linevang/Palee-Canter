import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/confirmation_dialog.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../shared/models/user_role.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../messages/presentation/widgets/share_post_sheet.dart';
import '../../../posts/data/models/post_model.dart';
import '../../../posts/presentation/pages/create_post_sheet.dart';
import '../../../posts/presentation/pages/post_comments_sheet.dart';
import '../../../posts/presentation/providers/posts_provider.dart';
import '../../../posts/presentation/widgets/post_card.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key, this.onSwitchTab});

  final ValueChanged<int>? onSwitchTab;

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollCtrl.position.pixels >=
        _scrollCtrl.position.maxScrollExtent - 250) {
      ref.read(postsFeedProvider.notifier).loadMore();
    }
  }

  Future<void> _openCreatePost() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (_) => const CreatePostSheet(),
    );
  }

  Future<void> _handleDeletePost(PostModel post) async {
    final ok = await showConfirmationDialog(
      context,
      title: 'Delete post',
      message: 'Are you sure you want to delete this news post?',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(postsFeedProvider.notifier).deletePost(post.id);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(authSessionProvider).profile;
    final isAdmin = profile?.role == UserRole.admin;
    final feed = ref.watch(postsFeedProvider);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.green,
          backgroundColor: AppColors.surface,
          onRefresh: () =>
              ref.read(postsFeedProvider.notifier).loadInitial(keepExisting: true),
          child: CustomScrollView(
            controller: _scrollCtrl,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenHorizontal,
                  16,
                  AppSpacing.screenHorizontal,
                  10,
                ),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text('School News', style: AppTypography.screenTitle),
                          ),
                          if (isAdmin)
                            GestureDetector(
                              onTap: _openCreatePost,
                              child: Container(
                                height: 40,
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                decoration: BoxDecoration(
                                  color: AppColors.green,
                                  borderRadius:
                                      BorderRadius.circular(AppSpacing.chipRadius),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.add_rounded,
                                      color: AppColors.textPrimary,
                                      size: 20,
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'Post',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (isAdmin) ...[
                        const SizedBox(height: 14),
                        _AdminTopMenu(onSwitchTab: widget.onSwitchTab),
                      ],
                    ],
                  ),
                ),
              ),
              if (feed.isLoading && feed.posts.isEmpty)
                const SliverFillRemaining(child: FeedSkeleton())
              else if (feed.error != null && feed.posts.isEmpty)
                SliverFillRemaining(
                  child: EmptyState(
                    icon: Icons.wifi_off_rounded,
                    title: 'Could not load news feed',
                    subtitle: feed.error,
                    actionLabel: 'Retry',
                    onAction: () =>
                        ref.read(postsFeedProvider.notifier).loadInitial(),
                  ),
                )
              else if (feed.posts.isEmpty)
                SliverFillRemaining(
                  child: EmptyState(
                    icon: Icons.newspaper_rounded,
                    title: 'No news posts yet',
                    subtitle: isAdmin
                        ? 'Tap + Post above to publish the first announcement.'
                        : 'School announcements and updates will appear here.',
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenHorizontal,
                    4,
                    AppSpacing.screenHorizontal,
                    24,
                  ),
                  sliver: SliverList.separated(
                    itemCount: feed.posts.length + (feed.isLoadingMore ? 1 : 0),
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.itemGap),
                    itemBuilder: (context, index) {
                      if (index == feed.posts.length) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.green,
                            ),
                          ),
                        );
                      }
                      final post = feed.posts[index];
                      return PostCard(
                        post: post,
                        canDelete: isAdmin,
                        onDelete: () => _handleDeletePost(post),
                        onLike: () async {
                          final ok = await ref
                              .read(postsFeedProvider.notifier)
                              .toggleLike(post);
                          if (!ok && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Could not update like. Please retry.'),
                              ),
                            );
                          }
                        },
                        onComment: () {
                          showModalBottomSheet<void>(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: AppColors.surface,
                            builder: (_) => PostCommentsSheet(post: post),
                          );
                        },
                        onShare: () {
                          showModalBottomSheet<void>(
                            context: context,
                            backgroundColor: AppColors.surface,
                            builder: (_) => SharePostSheet(post: post),
                          );
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminTopMenu extends StatelessWidget {
  const _AdminTopMenu({this.onSwitchTab});
  final ValueChanged<int>? onSwitchTab;

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        label: 'Subjects & Prices',
        icon: Icons.menu_book_rounded,
        onTap: () => context.push(RouteNames.adminSubjects),
      ),
      (
        label: 'Class Schedules',
        icon: Icons.calendar_month_rounded,
        onTap: () => context.push(RouteNames.adminSchedules),
      ),
      (
        label: 'Students',
        icon: Icons.school_rounded,
        onTap: () => context.push('${RouteNames.adminUsers}?role=student'),
      ),
      (
        label: 'Teachers',
        icon: Icons.person_outline_rounded,
        onTap: () => context.push('${RouteNames.adminUsers}?role=teacher'),
      ),
      (
        label: 'Enrollment',
        icon: Icons.group_add_rounded,
        onTap: () => context.push(RouteNames.adminEnrollment),
      ),
      (
        label: 'Check Dashboard',
        icon: Icons.analytics_outlined,
        onTap: () => onSwitchTab?.call(1),
      ),
      (
        label: 'Group Chats',
        icon: Icons.forum_outlined,
        onTap: () => onSwitchTab?.call(2),
      ),
    ];

    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final item = items[i];
          return GestureDetector(
            onTap: item.onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(item.icon, size: 16, color: AppColors.greenLight),
                  const SizedBox(width: 6),
                  Text(
                    item.label,
                    style: AppTypography.caption.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
