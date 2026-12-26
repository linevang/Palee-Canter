import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/utils/date_formatter.dart';
import '../models/subject_models.dart';

final subjectsRepositoryProvider = Provider<SubjectsRepository>((ref) {
  return SubjectsRepository(ref.watch(supabaseClientProvider));
});

class SubjectsRepository {
  SubjectsRepository(this._client);

  final SupabaseClient _client;

  Future<List<SubjectModel>> fetchSubjects({bool includeInactive = false}) async {
    var query = _client.from('subjects').select();
    if (!includeInactive) {
      query = query.eq('is_active', true);
    }
    final rows = await query.order('name', ascending: true);
    return List<Map<String, dynamic>>.from(rows)
        .map(SubjectModel.fromJson)
        .toList();
  }

  Future<void> upsertSubject({
    String? id,
    required String name,
    String? description,
    required int priceLak,
    required bool isActive,
  }) async {
    final payload = {
      'name': name.trim(),
      'description': description?.trim().isEmpty == true ? null : description?.trim(),
      'price_lak': priceLak,
      'is_active': isActive,
    };
    if (id == null) {
      await _client.from('subjects').insert(payload);
    } else {
      await _client.from('subjects').update(payload).eq('id', id);
    }
  }

  Future<List<ClassModel>> fetchClasses() async {
    final classRows = await _client
        .from('classes')
        .select('id, subject_id, name, room, is_active, subjects(name)')
        .order('name', ascending: true);

    final classes = List<Map<String, dynamic>>.from(classRows);
    if (classes.isEmpty) return [];

    final classIds = classes.map((e) => e['id'] as String).toList();

    final studentRows = await _client
        .from('class_students')
        .select('class_id, student_id')
        .inFilter('class_id', classIds);
    final studentCounts = <String, int>{};
    for (final r in List<Map<String, dynamic>>.from(studentRows)) {
      final cid = r['class_id'] as String;
      studentCounts[cid] = (studentCounts[cid] ?? 0) + 1;
    }

    final teacherRows = await _client
        .from('class_teachers')
        .select('class_id, teacher_id')
        .inFilter('class_id', classIds);
    final teacherList = List<Map<String, dynamic>>.from(teacherRows);
    final teacherIds = teacherList.map((e) => e['teacher_id'] as String).toSet().toList();

    final teacherProfiles = <String, String>{};
    if (teacherIds.isNotEmpty) {
      final profRows = await _client
          .from('public_profiles')
          .select('id, first_name, last_name')
          .inFilter('id', teacherIds);
      for (final p in List<Map<String, dynamic>>.from(profRows)) {
        teacherProfiles[p['id'] as String] =
            '${p['first_name'] ?? ''} ${p['last_name'] ?? ''}'.trim();
      }
    }

    final classTeacherNames = <String, List<String>>{};
    for (final t in teacherList) {
      final cid = t['class_id'] as String;
      final name = teacherProfiles[t['teacher_id']] ?? 'Teacher';
      classTeacherNames.putIfAbsent(cid, () => []).add(name);
    }

    final groupRows = await _client
        .from('chat_groups')
        .select('id, class_id')
        .inFilter('class_id', classIds);
    final groupMap = <String, String>{
      for (final g in List<Map<String, dynamic>>.from(groupRows))
        if (g['class_id'] != null) g['class_id'] as String: g['id'] as String,
    };

    return classes.map((c) {
      final cid = c['id'] as String;
      final subject = c['subjects'] as Map<String, dynamic>?;
      return ClassModel(
        id: cid,
        subjectId: c['subject_id'] as String,
        subjectName: (subject?['name'] as String?) ?? 'Subject',
        name: c['name'] as String,
        room: c['room'] as String?,
        isActive: (c['is_active'] as bool?) ?? true,
        studentCount: studentCounts[cid] ?? 0,
        teacherNames: classTeacherNames[cid] ?? const [],
        chatGroupId: groupMap[cid],
      );
    }).toList();
  }

  Future<void> createClass({
    required String subjectId,
    required String name,
    String? room,
  }) async {
    await _client.from('classes').insert({
      'subject_id': subjectId,
      'name': name.trim(),
      'room': room?.trim().isEmpty == true ? null : room?.trim(),
    });
  }

  Future<List<TodayScheduleItem>> fetchTodaySchedulesForUser({
    required String userId,
    required bool isTeacher,
  }) async {
    final nowTz = DateFormatter.nowInInstitutionTz();
    final todayIso = DateFormat('yyyy-MM-dd').format(nowTz);
    final dow = nowTz.weekday; // 1=Mon..7=Sun

    final membershipRows = isTeacher
        ? await _client
            .from('class_teachers')
            .select('class_id')
            .eq('teacher_id', userId)
        : await _client
            .from('class_students')
            .select('class_id')
            .eq('student_id', userId);

    final classIds = List<Map<String, dynamic>>.from(membershipRows)
        .map((e) => e['class_id'] as String)
        .toSet()
        .toList();
    if (classIds.isEmpty) return [];

    final scheduleRows = await _client
        .from('class_schedules')
        .select('id, class_id, day_of_week, specific_date, start_time, end_time, period')
        .inFilter('class_id', classIds)
        .order('start_time', ascending: true);

    final todays = List<Map<String, dynamic>>.from(scheduleRows).where((s) {
      final spec = s['specific_date'] as String?;
      final sDow = (s['day_of_week'] as num?)?.toInt();
      return spec == todayIso || sDow == dow;
    }).toList();

    if (todays.isEmpty) return [];

    final classRows = await _client
        .from('classes')
        .select('id, name, is_active, subjects(name)')
        .inFilter('id', classIds)
        .eq('is_active', true);

    final classMap = <String, Map<String, dynamic>>{
      for (final c in List<Map<String, dynamic>>.from(classRows))
        c['id'] as String: c,
    };

    // Fetch teachers for those classes
    final teacherRows = await _client
        .from('class_teachers')
        .select('class_id, teacher_id')
        .inFilter('class_id', classIds);
    final tList = List<Map<String, dynamic>>.from(teacherRows);
    final tIds = tList.map((e) => e['teacher_id'] as String).toSet().toList();

    final tNamesMap = <String, String>{};
    if (tIds.isNotEmpty) {
      final profs = await _client
          .from('public_profiles')
          .select('id, first_name, last_name')
          .inFilter('id', tIds);
      for (final p in List<Map<String, dynamic>>.from(profs)) {
        tNamesMap[p['id'] as String] =
            '${p['first_name'] ?? ''} ${p['last_name'] ?? ''}'.trim();
      }
    }

    final classTeachers = <String, List<String>>{};
    for (final t in tList) {
      final cid = t['class_id'] as String;
      final name = tNamesMap[t['teacher_id']] ?? 'Teacher';
      classTeachers.putIfAbsent(cid, () => []).add(name);
    }

    final studentCounts = <String, int>{};
    final groupMap = <String, String>{};
    if (isTeacher) {
      final sRows = await _client
          .from('class_students')
          .select('class_id')
          .inFilter('class_id', classIds);
      for (final r in List<Map<String, dynamic>>.from(sRows)) {
        final cid = r['class_id'] as String;
        studentCounts[cid] = (studentCounts[cid] ?? 0) + 1;
      }

      final gRows = await _client
          .from('chat_groups')
          .select('id, class_id')
          .inFilter('class_id', classIds);
      for (final g in List<Map<String, dynamic>>.from(gRows)) {
        if (g['class_id'] != null) {
          groupMap[g['class_id'] as String] = g['id'] as String;
        }
      }
    }

    final items = <TodayScheduleItem>[];
    for (final s in todays) {
      final cid = s['class_id'] as String;
      final cls = classMap[cid];
      if (cls == null) continue;
      final subj = cls['subjects'] as Map<String, dynamic>?;
      items.add(
        TodayScheduleItem(
          scheduleId: s['id'] as String,
          classId: cid,
          subjectName: (subj?['name'] as String?) ?? 'Subject',
          className: cls['name'] as String,
          startTime: s['start_time'] as String,
          endTime: s['end_time'] as String,
          period: (s['period'] as String?) ?? 'morning',
          teacherNames: classTeachers[cid] ?? const ['TBA'],
          enrolledStudentCount: studentCounts[cid] ?? 0,
          chatGroupId: groupMap[cid],
        ),
      );
    }
    return items;
  }

  Future<List<ScheduleModel>> fetchSchedulesForClass(String classId) async {
    final rows = await _client
        .from('class_schedules')
        .select()
        .eq('class_id', classId)
        .order('start_time', ascending: true);
    return List<Map<String, dynamic>>.from(rows)
        .map(ScheduleModel.fromJson)
        .toList();
  }

  Future<List<String>> checkScheduleConflicts({
    required String classId,
    int? dayOfWeek,
    DateTime? specificDate,
    required String startTime,
    required String endTime,
    String? excludeScheduleId,
  }) async {
    final rows = await _client.rpc(
      'check_schedule_conflicts',
      params: {
        'p_class_id': classId,
        'p_day_of_week': dayOfWeek,
        'p_specific_date': specificDate != null
            ? DateFormat('yyyy-MM-dd').format(specificDate)
            : null,
        'p_start_time': startTime,
        'p_end_time': endTime,
        'p_exclude_schedule_id': excludeScheduleId,
      },
    );
    return List<Map<String, dynamic>>.from(rows as List)
        .map((e) => e['description'] as String)
        .toList();
  }

  Future<void> upsertSchedule({
    String? id,
    required String classId,
    int? dayOfWeek,
    DateTime? specificDate,
    required String startTime,
    required String endTime,
  }) async {
    final payload = {
      'class_id': classId,
      'day_of_week': dayOfWeek,
      'specific_date': specificDate != null
          ? DateFormat('yyyy-MM-dd').format(specificDate)
          : null,
      'start_time': startTime,
      'end_time': endTime,
    };
    if (id == null) {
      await _client.from('class_schedules').insert(payload);
    } else {
      await _client.from('class_schedules').update(payload).eq('id', id);
    }
  }

  Future<void> deleteSchedule(String scheduleId) async {
    await _client.from('class_schedules').delete().eq('id', scheduleId);
  }
}
