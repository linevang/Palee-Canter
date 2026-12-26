import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/services/error_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/confirmation_dialog.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../subjects/data/models/subject_models.dart';
import '../../../subjects/data/repositories/subjects_repository.dart';

class AdminSchedulesPage extends ConsumerStatefulWidget {
  const AdminSchedulesPage({super.key});

  @override
  ConsumerState<AdminSchedulesPage> createState() => _AdminSchedulesPageState();
}

class _AdminSchedulesPageState extends ConsumerState<AdminSchedulesPage> {
  List<ClassModel> _classes = [];
  ClassModel? _selectedClass;
  List<ScheduleModel> _schedules = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadClasses();
  }

  Future<void> _loadClasses() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final classes = await ref.read(subjectsRepositoryProvider).fetchClasses();
      ClassModel? selected = _selectedClass;
      if (classes.isNotEmpty) {
        selected = classes.firstWhere(
          (c) => c.id == selected?.id,
          orElse: () => classes.first,
        );
      }
      List<ScheduleModel> schedules = [];
      if (selected != null) {
        schedules = await ref
            .read(subjectsRepositoryProvider)
            .fetchSchedulesForClass(selected.id);
      }
      if (mounted) {
        setState(() {
          _classes = classes;
          _selectedClass = selected;
          _schedules = schedules;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = ErrorService.message(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadSchedulesFor(ClassModel cls) async {
    setState(() {
      _selectedClass = cls;
      _loading = true;
    });
    try {
      final list =
          await ref.read(subjectsRepositoryProvider).fetchSchedulesForClass(cls.id);
      if (mounted) setState(() => _schedules = list);
    } catch (e) {
      if (mounted) setState(() => _error = ErrorService.message(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openScheduleEditor([ScheduleModel? existing]) async {
    if (_selectedClass == null) return;
    int? dayOfWeek = existing?.dayOfWeek ?? 1;
    DateTime? specificDate = existing?.specificDate;
    bool isRecurring = existing?.specificDate == null;
    TimeOfDay start = _parseTime(existing?.startTime ?? '08:30:00');
    TimeOfDay end = _parseTime(existing?.endTime ?? '10:00:00');
    List<String> warnings = [];

    String fmt(TimeOfDay t) =>
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:00';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.screenHorizontal,
            16,
            AppSpacing.screenHorizontal,
            MediaQuery.viewInsetsOf(ctx).bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  existing == null ? 'Add schedule' : 'Edit schedule',
                  style: AppTypography.sectionTitle,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: 'Weekly',
                        variant: isRecurring
                            ? AppButtonVariant.primary
                            : AppButtonVariant.neutral,
                        height: 40,
                        onPressed: () => setModalState(() {
                          isRecurring = true;
                          specificDate = null;
                          dayOfWeek ??= 1;
                        }),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AppButton(
                        label: 'Specific date',
                        variant: !isRecurring
                            ? AppButtonVariant.primary
                            : AppButtonVariant.neutral,
                        height: 40,
                        onPressed: () => setModalState(() {
                          isRecurring = false;
                          dayOfWeek = null;
                          specificDate ??= DateTime.now();
                        }),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (isRecurring)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: List.generate(7, (i) {
                      final d = i + 1;
                      final selected = dayOfWeek == d;
                      return ChoiceChip(
                        label: Text(DateFormatter.weekdayName(d)),
                        selected: selected,
                        selectedColor: AppColors.green,
                        backgroundColor: AppColors.surfaceElevated,
                        onSelected: (_) => setModalState(() => dayOfWeek = d),
                      );
                    }),
                  )
                else
                  AppButton(
                    label: specificDate != null
                        ? DateFormat('EEE, d MMM yyyy').format(specificDate!)
                        : 'Pick date',
                    variant: AppButtonVariant.neutral,
                    height: 44,
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: specificDate ?? DateTime.now(),
                        firstDate: DateTime.now().subtract(const Duration(days: 1)),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) {
                        setModalState(() => specificDate = picked);
                      }
                    },
                  ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: 'Start: ${start.format(ctx)}',
                        variant: AppButtonVariant.neutral,
                        height: 44,
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: ctx,
                            initialTime: start,
                          );
                          if (picked != null) setModalState(() => start = picked);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AppButton(
                        label: 'End: ${end.format(ctx)}',
                        variant: AppButtonVariant.neutral,
                        height: 44,
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: ctx,
                            initialTime: end,
                          );
                          if (picked != null) setModalState(() => end = picked);
                        },
                      ),
                    ),
                  ],
                ),
                if (warnings.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.amberTint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      warnings.join('\n'),
                      style: AppTypography.caption.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                AppButton(
                  label: 'Save schedule',
                  onPressed: () async {
                    final startMins = start.hour * 60 + start.minute;
                    final endMins = end.hour * 60 + end.minute;
                    if (endMins <= startMins) {
                      setModalState(() {
                        warnings = ['End time must be after start time.'];
                      });
                      return;
                    }

                    final repo = ref.read(subjectsRepositoryProvider);
                    final conflicts = await repo.checkScheduleConflicts(
                      classId: _selectedClass!.id,
                      dayOfWeek: isRecurring ? dayOfWeek : null,
                      specificDate: isRecurring ? null : specificDate,
                      startTime: fmt(start),
                      endTime: fmt(end),
                      excludeScheduleId: existing?.id,
                    );

                    if (conflicts.isNotEmpty && warnings.isEmpty) {
                      setModalState(() {
                        warnings = [
                          ...conflicts,
                          'Tap Save schedule again to proceed anyway.',
                        ];
                      });
                      return;
                    }

                    await repo.upsertSchedule(
                      id: existing?.id,
                      classId: _selectedClass!.id,
                      dayOfWeek: isRecurring ? dayOfWeek : null,
                      specificDate: isRecurring ? null : specificDate,
                      startTime: fmt(start),
                      endTime: fmt(end),
                    );
                    if (ctx.mounted) Navigator.of(ctx).pop();
                    _loadSchedulesFor(_selectedClass!);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  TimeOfDay _parseTime(String dbTime) {
    final parts = dbTime.split(':');
    return TimeOfDay(
      hour: int.tryParse(parts[0]) ?? 8,
      minute: int.tryParse(parts[1]) ?? 30,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Class Schedules',
          style: AppTypography.sectionTitle.copyWith(fontSize: 18),
        ),
        actions: [
          if (_selectedClass != null)
            IconButton(
              icon: const Icon(Icons.add_rounded),
              onPressed: () => _openScheduleEditor(),
            ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.green),
            )
          : _error != null
              ? EmptyState(
                  icon: Icons.wifi_off_rounded,
                  title: 'Could not load schedules',
                  subtitle: _error,
                  actionLabel: 'Retry',
                  onAction: _loadClasses,
                )
              : _classes.isEmpty
                  ? const EmptyState(
                      icon: Icons.class_outlined,
                      title: 'No classes yet',
                      subtitle: 'Create a class in Subjects & Prices first.',
                    )
                  : Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(
                            AppSpacing.screenHorizontal,
                          ),
                          child: DropdownButtonFormField<ClassModel>(
                            value: _selectedClass,
                            dropdownColor: AppColors.surfaceElevated,
                            items: _classes
                                .map(
                                  (c) => DropdownMenuItem(
                                    value: c,
                                    child: Text('${c.subjectName} – ${c.name}'),
                                  ),
                                )
                                .toList(),
                            onChanged: (c) {
                              if (c != null) _loadSchedulesFor(c);
                            },
                          ),
                        ),
                        Expanded(
                          child: _schedules.isEmpty
                              ? const EmptyState(
                                  icon: Icons.schedule_rounded,
                                  title: 'No schedules yet',
                                  subtitle: 'Tap + to add a class time.',
                                )
                              : ListView.separated(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.screenHorizontal,
                                  ),
                                  itemCount: _schedules.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(height: 10),
                                  itemBuilder: (_, i) {
                                    final s = _schedules[i];
                                    final when = s.dayOfWeek != null
                                        ? 'Every ${DateFormatter.weekdayName(s.dayOfWeek!)}'
                                        : DateFormat('d MMM yyyy')
                                            .format(s.specificDate!);
                                    return Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: AppColors.surface,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  when,
                                                  style: AppTypography
                                                      .sectionTitle,
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  '${DateFormatter.formatTimeRange(s.startTime, s.endTime)} · ${s.period}',
                                                  style: AppTypography.tabular
                                                      .copyWith(
                                                    color: AppColors.greenLight,
                                                    fontSize: 13.5,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          IconButton(
                                            icon: const Icon(
                                              Icons.edit_outlined,
                                              size: 20,
                                            ),
                                            onPressed: () =>
                                                _openScheduleEditor(s),
                                          ),
                                          IconButton(
                                            icon: const Icon(
                                              Icons.delete_outline_rounded,
                                              size: 20,
                                              color: AppColors.redLight,
                                            ),
                                            onPressed: () async {
                                              final ok =
                                                  await showConfirmationDialog(
                                                context,
                                                title: 'Remove schedule',
                                                message:
                                                    'Delete this scheduled time?',
                                                confirmLabel: 'Delete',
                                                destructive: true,
                                              );
                                              if (ok) {
                                                await ref
                                                    .read(
                                                        subjectsRepositoryProvider)
                                                    .deleteSchedule(s.id);
                                                _loadSchedulesFor(
                                                    _selectedClass!);
                                              }
                                            },
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
    );
  }
}
