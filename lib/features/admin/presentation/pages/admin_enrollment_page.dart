import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/error_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../subjects/data/models/subject_models.dart';
import '../../../subjects/data/repositories/subjects_repository.dart';
import '../../data/repositories/admin_repository.dart';

class AdminEnrollmentPage extends ConsumerStatefulWidget {
  const AdminEnrollmentPage({super.key});

  @override
  ConsumerState<AdminEnrollmentPage> createState() =>
      _AdminEnrollmentPageState();
}

class _AdminEnrollmentPageState extends ConsumerState<AdminEnrollmentPage> {
  List<ClassModel> _classes = [];
  ClassModel? _selectedClass;
  List<AdminUserSearchItem> _students = [];
  List<AdminUserSearchItem> _teachers = [];
  Set<String> _enrolledIds = {};
  Set<String> _assignedTeacherIds = {};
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
      final classes = await ref.read(subjectsRepositoryProvider).fetchClasses();
      final adminRepo = ref.read(adminRepositoryProvider);
      final students = await adminRepo.fetchUsers(roleFilter: 'student');
      final teachers = await adminRepo.fetchUsers(roleFilter: 'teacher');

      ClassModel? selected = _selectedClass;
      if (classes.isNotEmpty) {
        selected = classes.firstWhere(
          (c) => c.id == selected?.id,
          orElse: () => classes.first,
        );
      }

      Set<String> enrolled = {};
      Set<String> assigned = {};
      if (selected != null) {
        final roster = await adminRepo.fetchClassRosterIds(selected.id);
        enrolled = roster.studentIds.toSet();
        assigned = roster.teacherIds.toSet();
      }

      if (mounted) {
        setState(() {
          _classes = classes;
          _selectedClass = selected;
          _students = students;
          _teachers = teachers;
          _enrolledIds = enrolled;
          _assignedTeacherIds = assigned;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = ErrorService.message(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _selectClass(ClassModel cls) async {
    setState(() {
      _selectedClass = cls;
      _loading = true;
    });
    try {
      final roster =
          await ref.read(adminRepositoryProvider).fetchClassRosterIds(cls.id);
      if (mounted) {
        setState(() {
          _enrolledIds = roster.studentIds.toSet();
          _assignedTeacherIds = roster.teacherIds.toSet();
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = ErrorService.message(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleTeacher(String teacherId, bool assign) async {
    if (_selectedClass == null) return;
    final repo = ref.read(adminRepositoryProvider);
    try {
      if (assign) {
        await repo.assignTeacher(
            classId: _selectedClass!.id, teacherId: teacherId);
        setState(() => _assignedTeacherIds.add(teacherId));
      } else {
        await repo.removeTeacher(
            classId: _selectedClass!.id, teacherId: teacherId);
        setState(() => _assignedTeacherIds.remove(teacherId));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ErrorService.message(e))),
        );
      }
    }
  }

  Future<void> _toggleStudent(String studentId, bool enroll) async {
    if (_selectedClass == null) return;
    final repo = ref.read(adminRepositoryProvider);
    try {
      if (enroll) {
        await repo.enrollStudent(
            classId: _selectedClass!.id, studentId: studentId);
        setState(() => _enrolledIds.add(studentId));
      } else {
        await repo.removeStudent(
            classId: _selectedClass!.id, studentId: studentId);
        setState(() => _enrolledIds.remove(studentId));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ErrorService.message(e))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Class Enrollment',
          style: AppTypography.sectionTitle.copyWith(fontSize: 18),
        ),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.green),
            )
          : _error != null
              ? EmptyState(
                  icon: Icons.wifi_off_rounded,
                  title: 'Could not load enrollment',
                  subtitle: _error,
                  actionLabel: 'Retry',
                  onAction: _load,
                )
              : _classes.isEmpty
                  ? const EmptyState(
                      icon: Icons.class_outlined,
                      title: 'No classes yet',
                      subtitle: 'Create a class in Subjects & Prices first.',
                    )
                  : ListView(
                      padding:
                          const EdgeInsets.all(AppSpacing.screenHorizontal),
                      children: [
                        DropdownButtonFormField<ClassModel>(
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
                            if (c != null) _selectClass(c);
                          },
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          'Assigned teachers',
                          style: AppTypography.sectionTitle,
                        ),
                        const SizedBox(height: 8),
                        if (_teachers.isEmpty)
                          const Text(
                            'No active teachers.',
                            style: AppTypography.caption,
                          )
                        else
                          ..._teachers.map((t) {
                            final assigned =
                                _assignedTeacherIds.contains(t.profile.id);
                            return CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              activeColor: AppColors.green,
                              value: assigned,
                              title: Text(
                                '${t.profile.fullName} (${t.profile.publicId})',
                                style: AppTypography.bodyMedium,
                              ),
                              onChanged: (v) =>
                                  _toggleTeacher(t.profile.id, v ?? false),
                            );
                          }),
                        const SizedBox(height: 20),
                        const Text(
                          'Enrolled students',
                          style: AppTypography.sectionTitle,
                        ),
                        const SizedBox(height: 8),
                        if (_students.isEmpty)
                          const Text(
                            'No active students.',
                            style: AppTypography.caption,
                          )
                        else
                          ..._students.map((s) {
                            final enrolled =
                                _enrolledIds.contains(s.profile.id);
                            return CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              activeColor: AppColors.green,
                              value: enrolled,
                              title: Text(
                                '${s.profile.fullName} (${s.profile.publicId})',
                                style: AppTypography.bodyMedium,
                              ),
                              onChanged: (v) =>
                                  _toggleStudent(s.profile.id, v ?? false),
                            );
                          }),
                      ],
                    ),
    );
  }
}
