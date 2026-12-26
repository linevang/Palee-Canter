import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/error_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_input.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../subjects/data/models/subject_models.dart';
import '../../../subjects/data/repositories/subjects_repository.dart';

class AdminSubjectsPage extends ConsumerStatefulWidget {
  const AdminSubjectsPage({super.key});

  @override
  ConsumerState<AdminSubjectsPage> createState() => _AdminSubjectsPageState();
}

class _AdminSubjectsPageState extends ConsumerState<AdminSubjectsPage> {
  List<SubjectModel> _subjects = [];
  List<ClassModel> _classes = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(subjectsRepositoryProvider);
      final s = await repo.fetchSubjects(includeInactive: true);
      final c = await repo.fetchClasses();
      if (mounted) {
        setState(() {
          _subjects = s;
          _classes = c;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = ErrorService.message(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openSubjectEditor([SubjectModel? existing]) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final priceCtrl = TextEditingController(
      text: existing != null ? '${existing.priceLak}' : '0',
    );
    var isActive = existing?.isActive ?? true;
    final formKey = GlobalKey<FormState>();

    final saved = await showModalBottomSheet<bool>(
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
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    existing == null ? 'New subject' : 'Edit subject',
                    style: AppTypography.sectionTitle,
                  ),
                  const SizedBox(height: 14),
                  AppInput(
                    label: 'Subject name',
                    controller: nameCtrl,
                    validator: (v) =>
                        Validators.requiredName(v, fieldName: 'Subject name'),
                  ),
                  const SizedBox(height: 12),
                  AppInput(
                    label: 'Price (LAK integer)',
                    controller: priceCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    validator: Validators.priceLak,
                  ),
                  const SizedBox(height: 12),
                  AppInput(
                    label: 'Description (optional)',
                    controller: descCtrl,
                    maxLines: 2,
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeColor: AppColors.green,
                    title: const Text('Active', style: AppTypography.bodyMedium),
                    value: isActive,
                    onChanged: (v) => setModalState(() => isActive = v),
                  ),
                  const SizedBox(height: 14),
                  AppButton(
                    label: 'Save subject',
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;
                      await ref.read(subjectsRepositoryProvider).upsertSubject(
                            id: existing?.id,
                            name: nameCtrl.text,
                            description: descCtrl.text,
                            priceLak: int.parse(priceCtrl.text.trim()),
                            isActive: isActive,
                          );
                      if (ctx.mounted) Navigator.of(ctx).pop(true);
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    nameCtrl.dispose();
    descCtrl.dispose();
    priceCtrl.dispose();

    if (saved == true) _load();
  }

  Future<void> _createClassForSubject(SubjectModel subject) async {
    final nameCtrl = TextEditingController(text: 'Class A');
    final roomCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screenHorizontal,
          16,
          AppSpacing.screenHorizontal,
          MediaQuery.viewInsetsOf(ctx).bottom + 20,
        ),
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'New class for ${subject.name}',
                style: AppTypography.sectionTitle,
              ),
              const SizedBox(height: 14),
              AppInput(
                label: 'Class name (e.g. Class A)',
                controller: nameCtrl,
                validator: (v) =>
                    Validators.requiredName(v, fieldName: 'Class name'),
              ),
              const SizedBox(height: 12),
              AppInput(
                label: 'Room (optional)',
                controller: roomCtrl,
              ),
              const SizedBox(height: 16),
              AppButton(
                label: 'Create class',
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;
                  await ref.read(subjectsRepositoryProvider).createClass(
                        subjectId: subject.id,
                        name: nameCtrl.text,
                        room: roomCtrl.text,
                      );
                  if (ctx.mounted) Navigator.of(ctx).pop(true);
                },
              ),
            ],
          ),
        ),
      ),
    );

    nameCtrl.dispose();
    roomCtrl.dispose();
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Subjects & Prices',
          style: AppTypography.sectionTitle.copyWith(fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded),
            onPressed: () => _openSubjectEditor(),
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
                  title: 'Could not load subjects',
                  subtitle: _error,
                  actionLabel: 'Retry',
                  onAction: _load,
                )
              : RefreshIndicator(
                  color: AppColors.green,
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
                    itemCount: _subjects.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, i) {
                      final s = _subjects[i];
                      final subjectClasses =
                          _classes.where((c) => c.subjectId == s.id).toList();
                      return Container(
                        padding: const EdgeInsets.all(AppSpacing.cardPadding),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.cardRadius),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        s.name,
                                        style: AppTypography.sectionTitle
                                            .copyWith(fontSize: 17),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        CurrencyFormatter.formatLak(s.priceLak),
                                        style: AppTypography.tabular.copyWith(
                                          color: AppColors.greenLight,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: s.isActive
                                        ? AppColors.greenTint
                                        : AppColors.redTint,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    s.isActive ? 'Active' : 'Inactive',
                                    style: AppTypography.caption.copyWith(
                                      color: s.isActive
                                          ? AppColors.greenLight
                                          : AppColors.redLight,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.edit_outlined, size: 20),
                                  onPressed: () => _openSubjectEditor(s),
                                ),
                              ],
                            ),
                            if (subjectClasses.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: subjectClasses
                                    .map(
                                      (c) => Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.surfaceElevated,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          '${c.name} (${c.studentCount})',
                                          style: AppTypography.caption,
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ],
                            const SizedBox(height: 10),
                            AppButton(
                              label: 'Add class',
                              icon: Icons.add_rounded,
                              variant: AppButtonVariant.secondaryGreen,
                              expand: false,
                              height: 38,
                              onPressed: () => _createClassForSubject(s),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
