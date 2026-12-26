import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_names.dart';
import '../../../../core/services/error_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../shared/models/user_role.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/models/subject_models.dart';
import '../providers/subjects_provider.dart';
import '../widgets/schedule_card.dart';

class SubjectsPage extends ConsumerWidget {
  const SubjectsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(authSessionProvider).profile;
    final isTeacher = profile?.role == UserRole.teacher;
    final schedulesAsync = ref.watch(todaySchedulesProvider);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.green,
          backgroundColor: AppColors.surface,
          onRefresh: () => ref.refresh(todaySchedulesProvider.future),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenHorizontal,
                  16,
                  AppSpacing.screenHorizontal,
                  12,
                ),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isTeacher ? 'Teaching Today' : 'My Subjects Today',
                        style: AppTypography.screenTitle,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${DateFormatter.formatTodayHeader()} · Asia/Vientiane',
                        style: AppTypography.caption,
                      ),
                    ],
                  ),
                ),
              ),
              schedulesAsync.when(
                loading: () => const SliverFillRemaining(
                  child: ScheduleSkeleton(),
                ),
                error: (err, _) => SliverFillRemaining(
                  child: EmptyState(
                    icon: Icons.wifi_off_rounded,
                    title: 'Could not load schedules',
                    subtitle: ErrorService.message(err),
                    actionLabel: 'Retry',
                    onAction: () => ref.invalidate(todaySchedulesProvider),
                  ),
                ),
                data: (items) {
                  if (items.isEmpty) {
                    return SliverFillRemaining(
                      child: EmptyState(
                        icon: Icons.event_available_rounded,
                        title: 'No classes scheduled today',
                        subtitle: isTeacher
                            ? 'You have no assigned classes for today.'
                            : 'Enjoy your day! Your enrolled classes for today will appear here.',
                      ),
                    );
                  }

                  final morning =
                      items.where((e) => e.period == 'morning').toList();
                  final evening =
                      items.where((e) => e.period != 'morning').toList();

                  return SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenHorizontal,
                      8,
                      AppSpacing.screenHorizontal,
                      24,
                    ),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        if (morning.isNotEmpty) ...[
                          _PeriodSection(
                            title: 'Morning',
                            items: morning,
                            isTeacher: isTeacher,
                          ),
                          const SizedBox(height: AppSpacing.sectionGap),
                        ],
                        if (evening.isNotEmpty)
                          _PeriodSection(
                            title: 'Evening',
                            items: evening,
                            isTeacher: isTeacher,
                          ),
                      ]),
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

class _PeriodSection extends StatelessWidget {
  const _PeriodSection({
    required this.title,
    required this.items,
    required this.isTeacher,
  });

  final String title;
  final List<TodayScheduleItem> items;
  final bool isTeacher;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppTypography.sectionTitle.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 10),
        ...items.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.itemGap),
            child: ScheduleCard(
              item: item,
              isTeacherView: isTeacher,
              onOpenChat: item.chatGroupId != null
                  ? () => context.push(
                        '${RouteNames.chatDetail}/${item.chatGroupId}',
                      )
                  : null,
            ),
          ),
        ),
      ],
    );
  }
}
