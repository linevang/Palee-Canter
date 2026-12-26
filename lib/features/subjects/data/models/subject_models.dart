class SubjectModel {
  const SubjectModel({
    required this.id,
    required this.name,
    this.description,
    required this.priceLak,
    required this.isActive,
  });

  final String id;
  final String name;
  final String? description;
  final int priceLak;
  final bool isActive;

  factory SubjectModel.fromJson(Map<String, dynamic> json) {
    return SubjectModel(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      priceLak: (json['price_lak'] as num?)?.toInt() ?? 0,
      isActive: (json['is_active'] as bool?) ?? true,
    );
  }
}

class ClassModel {
  const ClassModel({
    required this.id,
    required this.subjectId,
    required this.subjectName,
    required this.name,
    this.room,
    required this.isActive,
    this.studentCount = 0,
    this.teacherNames = const [],
    this.chatGroupId,
  });

  final String id;
  final String subjectId;
  final String subjectName;
  final String name;
  final String? room;
  final bool isActive;
  final int studentCount;
  final List<String> teacherNames;
  final String? chatGroupId;
}

class ScheduleModel {
  const ScheduleModel({
    required this.id,
    required this.classId,
    this.dayOfWeek,
    this.specificDate,
    required this.startTime,
    required this.endTime,
    required this.period,
  });

  final String id;
  final String classId;
  final int? dayOfWeek;
  final DateTime? specificDate;
  final String startTime; // HH:MM:SS
  final String endTime; // HH:MM:SS
  final String period; // 'morning' or 'evening'

  factory ScheduleModel.fromJson(Map<String, dynamic> json) {
    return ScheduleModel(
      id: json['id'] as String,
      classId: json['class_id'] as String,
      dayOfWeek: (json['day_of_week'] as num?)?.toInt(),
      specificDate: json['specific_date'] != null
          ? DateTime.tryParse(json['specific_date'] as String)
          : null,
      startTime: json['start_time'] as String,
      endTime: json['end_time'] as String,
      period: (json['period'] as String?) ?? 'morning',
    );
  }
}

class TodayScheduleItem {
  const TodayScheduleItem({
    required this.scheduleId,
    required this.classId,
    required this.subjectName,
    required this.className,
    required this.startTime,
    required this.endTime,
    required this.period,
    required this.teacherNames,
    this.enrolledStudentCount = 0,
    this.chatGroupId,
  });

  final String scheduleId;
  final String classId;
  final String subjectName;
  final String className;
  final String startTime;
  final String endTime;
  final String period;
  final List<String> teacherNames;
  final int enrolledStudentCount;
  final String? chatGroupId;
}
