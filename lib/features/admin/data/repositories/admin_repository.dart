import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../shared/models/user_profile.dart';

class AdminDashboardCounts {
  const AdminDashboardCounts({
    required this.students,
    required this.teachers,
    required this.activeSubjects,
    required this.activeClasses,
    required this.todayScheduledClasses,
  });

  final int students;
  final int teachers;
  final int activeSubjects;
  final int activeClasses;
  final int todayScheduledClasses;
}

class SubjectOverviewItem {
  const SubjectOverviewItem({
    required this.subjectId,
    required this.subjectName,
    required this.priceLak,
    required this.isActive,
    required this.enrolledStudentsCount,
    required this.teachersCount,
    required this.classesCount,
    required this.morningSchedulesCount,
    required this.eveningSchedulesCount,
  });

  final String subjectId;
  final String subjectName;
  final int priceLak;
  final bool isActive;
  final int enrolledStudentsCount;
  final int teachersCount;
  final int classesCount;
  final int morningSchedulesCount;
  final int eveningSchedulesCount;
}

class AdminUserSearchItem {
  const AdminUserSearchItem({
    required this.profile,
    required this.classNames,
    required this.subjectNames,
  });

  final UserProfile profile;
  final List<String> classNames;
  final List<String> subjectNames;
}

final adminRepositoryProvider = Provider<AdminRepository>((ref) {
  return AdminRepository(ref.watch(supabaseClientProvider));
});

class AdminRepository {
  AdminRepository(this._client);

  final SupabaseClient _client;

  Future<AdminDashboardCounts> fetchDashboardCounts() async {
    final res = await _client.rpc('admin_dashboard_counts');
    final map = Map<String, dynamic>.from(res as Map);
    return AdminDashboardCounts(
      students: (map['students'] as num?)?.toInt() ?? 0,
      teachers: (map['teachers'] as num?)?.toInt() ?? 0,
      activeSubjects: (map['active_subjects'] as num?)?.toInt() ?? 0,
      activeClasses: (map['active_classes'] as num?)?.toInt() ?? 0,
      todayScheduledClasses:
          (map['today_scheduled_classes'] as num?)?.toInt() ?? 0,
    );
  }

  Future<List<SubjectOverviewItem>> fetchSubjectOverviews() async {
    final subjects = List<Map<String, dynamic>>.from(
      await _client.from('subjects').select().order('name', ascending: true),
    );
    if (subjects.isEmpty) return [];

    final classes = List<Map<String, dynamic>>.from(
      await _client.from('classes').select('id, subject_id'),
    );
    final classToSubject = <String, String>{
      for (final c in classes) c['id'] as String: c['subject_id'] as String,
    };

    final students = List<Map<String, dynamic>>.from(
      await _client.from('class_students').select('class_id, student_id'),
    );
    final teachers = List<Map<String, dynamic>>.from(
      await _client.from('class_teachers').select('class_id, teacher_id'),
    );
    final schedules = List<Map<String, dynamic>>.from(
      await _client.from('class_schedules').select('class_id, period'),
    );

    final classCountBySubject = <String, int>{};
    for (final c in classes) {
      final sid = c['subject_id'] as String;
      classCountBySubject[sid] = (classCountBySubject[sid] ?? 0) + 1;
    }

    final studentsBySubject = <String, Set<String>>{};
    for (final s in students) {
      final sid = classToSubject[s['class_id']];
      if (sid != null) {
        studentsBySubject.putIfAbsent(sid, () => {}).add(s['student_id'] as String);
      }
    }

    final teachersBySubject = <String, Set<String>>{};
    for (final t in teachers) {
      final sid = classToSubject[t['class_id']];
      if (sid != null) {
        teachersBySubject.putIfAbsent(sid, () => {}).add(t['teacher_id'] as String);
      }
    }

    final morningBySubject = <String, int>{};
    final eveningBySubject = <String, int>{};
    for (final sch in schedules) {
      final sid = classToSubject[sch['class_id']];
      if (sid == null) continue;
      if (sch['period'] == 'morning') {
        morningBySubject[sid] = (morningBySubject[sid] ?? 0) + 1;
      } else {
        eveningBySubject[sid] = (eveningBySubject[sid] ?? 0) + 1;
      }
    }

    return subjects.map((s) {
      final sid = s['id'] as String;
      return SubjectOverviewItem(
        subjectId: sid,
        subjectName: s['name'] as String,
        priceLak: (s['price_lak'] as num?)?.toInt() ?? 0,
        isActive: (s['is_active'] as bool?) ?? true,
        enrolledStudentsCount: studentsBySubject[sid]?.length ?? 0,
        teachersCount: teachersBySubject[sid]?.length ?? 0,
        classesCount: classCountBySubject[sid] ?? 0,
        morningSchedulesCount: morningBySubject[sid] ?? 0,
        eveningSchedulesCount: eveningBySubject[sid] ?? 0,
      );
    }).toList();
  }

  Future<List<AdminUserSearchItem>> fetchUsers({String? roleFilter}) async {
    var query = _client.from('profiles').select().eq('is_active', true);
    if (roleFilter != null && roleFilter.isNotEmpty) {
      query = query.eq('role', roleFilter);
    }
    final profRows = List<Map<String, dynamic>>.from(
      await query.order('created_at', ascending: false),
    );
    if (profRows.isEmpty) return [];

    final csRows = List<Map<String, dynamic>>.from(
      await _client
          .from('class_students')
          .select('student_id, classes(name, subjects(name))'),
    );
    final ctRows = List<Map<String, dynamic>>.from(
      await _client
          .from('class_teachers')
          .select('teacher_id, classes(name, subjects(name))'),
    );

    final userClasses = <String, Set<String>>{};
    final userSubjects = <String, Set<String>>{};

    for (final r in csRows) {
      final uid = r['student_id'] as String;
      final cls = r['classes'] as Map<String, dynamic>?;
      final subj = cls?['subjects'] as Map<String, dynamic>?;
      if (cls?['name'] != null) {
        userClasses.putIfAbsent(uid, () => {}).add(cls!['name'] as String);
      }
      if (subj?['name'] != null) {
        userSubjects.putIfAbsent(uid, () => {}).add(subj!['name'] as String);
      }
    }

    for (final r in ctRows) {
      final uid = r['teacher_id'] as String;
      final cls = r['classes'] as Map<String, dynamic>?;
      final subj = cls?['subjects'] as Map<String, dynamic>?;
      if (cls?['name'] != null) {
        userClasses.putIfAbsent(uid, () => {}).add(cls!['name'] as String);
      }
      if (subj?['name'] != null) {
        userSubjects.putIfAbsent(uid, () => {}).add(subj!['name'] as String);
      }
    }

    return profRows.map((p) {
      final prof = UserProfile.fromJson(p);
      return AdminUserSearchItem(
        profile: prof,
        classNames: (userClasses[prof.id] ?? {}).toList(),
        subjectNames: (userSubjects[prof.id] ?? {}).toList(),
      );
    }).toList();
  }

  Future<void> changeUserRole({
    required String userId,
    required String newRole,
  }) async {
    await _client.rpc(
      'admin_change_user_role',
      params: {'p_user_id': userId, 'p_new_role': newRole},
    );
  }

  Future<void> deactivateUser(String userId) async {
    await _client.rpc(
      'admin_deactivate_user',
      params: {'p_user_id': userId},
    );
  }

  Future<void> enrollStudent({
    required String classId,
    required String studentId,
  }) async {
    await _client.from('class_students').upsert(
      {'class_id': classId, 'student_id': studentId},
      onConflict: 'class_id,student_id',
    );
  }

  Future<void> removeStudent({
    required String classId,
    required String studentId,
  }) async {
    await _client
        .from('class_students')
        .delete()
        .eq('class_id', classId)
        .eq('student_id', studentId);
  }

  Future<void> assignTeacher({
    required String classId,
    required String teacherId,
  }) async {
    await _client.from('class_teachers').upsert(
      {'class_id': classId, 'teacher_id': teacherId},
      onConflict: 'class_id,teacher_id',
    );
  }

  Future<void> removeTeacher({
    required String classId,
    required String teacherId,
  }) async {
    await _client
        .from('class_teachers')
        .delete()
        .eq('class_id', classId)
        .eq('teacher_id', teacherId);
  }

  Future<({List<String> studentIds, List<String> teacherIds})>
      fetchClassRosterIds(String classId) async {
    final sRows = List<Map<String, dynamic>>.from(
      await _client
          .from('class_students')
          .select('student_id')
          .eq('class_id', classId),
    );
    final tRows = List<Map<String, dynamic>>.from(
      await _client
          .from('class_teachers')
          .select('teacher_id')
          .eq('class_id', classId),
    );
    return (
      studentIds: sRows.map((e) => e['student_id'] as String).toList(),
      teacherIds: tRows.map((e) => e['teacher_id'] as String).toList(),
    );
  }
}
