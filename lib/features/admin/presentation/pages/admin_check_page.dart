import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_names.dart';
import '../../../../core/services/error_service.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../data/repositories/admin_repository.dart';

final adminCheckDataProvider = FutureProvider.autoDispose<
    ({AdminDashboardCounts counts, List<SubjectOverviewItem> subjects})>(
  (ref) async {
    if (!SupabaseService.isInitialized) {
      return (
        counts: const AdminDashboardCounts(
          students: 0,
          teachers: 0,
          activeSubjects: 0,
          activeClasses: 0,
          todayScheduledClasses: 0,
        ),
        subjects: <SubjectOverviewItem>[],
      );
    }
    final repo = ref.read(adminRepositoryProvider);
    final counts = await repo.fetchDashboardCounts();
    final subjects = await repo.fetchSubjectOverviews();
    return (counts: counts, subjects: subjects);
  },
);

class AdminCheckPage extends ConsumerWidget {
  const AdminCheckPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncData = ref.watch(adminCheckDataProvider);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.green,
          backgroundColor: AppColors.surface,
          onRefresh: () => ref.refresh(adminCheckDataProvider.future),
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
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text('Check Dashboard', style: AppTypography.screenTitle),
                      ),
                      IconButton(
                        icon: const Icon(Icons.search_rounded),
                        tooltip: 'Search users',
                        onPressed: () => context.push(RouteNames.adminUsers),
                      ),
                    ],
                  ),
                ),
              ),
              asyncData.when(
                loading: () => const SliverFillRemaining(
                  child: DashboardSkeleton(),
                ),
                error: (err, _) => SliverFillRemaining(
                  child: EmptyState(
                    icon: Icons.wifi_off_rounded,
                    title: 'Could not load dashboard',
                    subtitle: ErrorService.message(err),
                    actionLabel: 'Retry',
                    onAction: () => ref.invalidate(adminCheckDataProvider),
                  ),
                ),
                data: (data) {
                  final c = data.counts;
                  return SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenHorizontal,
                      4,
                      AppSpacing.screenHorizontal,
                      24,
                    ),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        Row(
                          children: [
                            Expanded(
                              child: _MetricTile(
                                label: 'Students',
                                value: '${c.students}',
                                onTap: () => context
                                    .push('${RouteNames.adminUsers}?role=student'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _MetricTile(
                                label: 'Teachers',
                                value: '${c.teachers}',
                                onTap: () => context
                                    .push('${RouteNames.adminUsers}?role=teacher'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _MetricTile(
                                label: 'Active Subjects',
                                value: '${c.activeSubjects}',
                                onTap: () =>
                                    context.push(RouteNames.adminSubjects),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _MetricTile(
                                label: 'Active Classes',
                                value: '${c.activeClasses}',
                                onTap: () =>
                                    context.push(RouteNames.adminEnrollment),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _MetricTile(
                          label: "Today's Scheduled Classes (Asia/Vientiane)",
                          value: '${c.todayScheduledClasses}',
                          accentGreen: true,
                          onTap: () => context.push(RouteNames.adminSchedules),
                        ),
                        const SizedBox(height: AppSpacing.sectionGap),
                        const Text(
                          'Subject overview',
                          style: AppTypography.sectionTitle,
                        ),
                        const SizedBox(height: 10),
                        if (data.subjects.isEmpty)
                          const EmptyState(
                            icon: Icons.menu_book_outlined,
                            title: 'No subjects yet',
                            subtitle: 'Create subjects from Subjects & Prices.',
                          )
                        else
                          ...data.subjects.map(
                            (s) => Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: GestureDetector(
                                onTap: () =>
                                    context.push(RouteNames.adminSubjects),
                                child: Container(
                                  padding: const EdgeInsets.all(
                                      AppSpacing.cardPadding),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(
                                        AppSpacing.cardRadius),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              s.subjectName,
                                              style: AppTypography.sectionTitle
                                                  .copyWith(fontSize: 17),
                                            ),
                                          ),
                                          Text(
                                            CurrencyFormatter.formatLak(
                                                s.priceLak),
                                            style: AppTypography.tabular
                                                .copyWith(
                                              color: AppColors.greenLight,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          _StatChip(
                                              '${s.enrolledStudentsCount} students'),
                                          _StatChip(
                                              '${s.teachersCount} teachers'),
                                          _StatChip(
                                              '${s.classesCount} classes'),
                                          _StatChip(
                                              'Morning: ${s.morningSchedulesCount}'),
                                          _StatChip(
                                              'Evening: ${s.eveningSchedulesCount}'),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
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

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    this.accentGreen = false,
    this.onTap,
  });

  final String label;
  final String value;
  final bool accentGreen;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: accentGreen ? AppColors.greenTint : AppColors.surface,
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: AppTypography.screenTitle.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
                color: accentGreen ? AppColors.greenLight : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(label, style: AppTypography.caption),
          ],
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: AppTypography.caption.copyWith(
          color: AppColors.textPrimary,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
