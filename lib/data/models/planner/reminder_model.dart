import 'package:heliumapp/data/models/base_model.dart';
import 'package:heliumapp/data/models/id_or_entity.dart';
import 'package:heliumapp/data/models/planner/course_model.dart';
import 'package:heliumapp/data/models/planner/event_model.dart';
import 'package:heliumapp/data/models/planner/homework_model.dart';
import 'package:heliumapp/utils/conversion_helpers.dart';
import 'package:heliumapp/utils/date_time_helpers.dart';
import 'package:heliumapp/utils/unknown_enum_value.dart';
import 'package:timezone/timezone.dart' as tz;

class ReminderModel extends BaseModel {
  final String message;
  final DateTime? startOfRange;
  final int offset;
  final int offsetType;
  final int type;
  final bool sent;
  final bool dismissed;
  final IdOrEntity<HomeworkModel>? homework;
  final IdOrEntity<EventModel>? event;
  final IdOrEntity<CourseModel>? course;

  ReminderModel({
    required super.id,
    required this.message,
    this.startOfRange,
    required this.offset,
    required this.offsetType,
    required this.type,
    required this.sent,
    required this.dismissed,
    this.homework,
    this.event,
    this.course,
  });

  /// The start of the occurrence this reminder is for: its [startOfRange] with the offset added back. Minutes and
  /// hours are elapsed time; days and weeks are calendar days in [timeZone], keeping the local time across a DST
  /// change, as the platform counts them. Null for an offset type this app version doesn't know.
  DateTime? occurrenceStartIn(tz.Location timeZone) {
    final start = startOfRange;
    if (start == null) return null;
    switch (offsetType) {
      case 0:
        return start.add(Duration(minutes: offset));
      case 1:
        return start.add(Duration(hours: offset));
      case 2:
        return _addCalendarDays(start, offset, timeZone);
      case 3:
        return _addCalendarDays(start, offset * 7, timeZone);
    }
    UnknownEnumValue.report('reminder.offset_type', offsetType);
    return null;
  }

  factory ReminderModel.fromJson(Map<String, dynamic> json) {
    return ReminderModel(
      id: json['id'],
      message: json['message'],
      startOfRange: json['start_of_range'] != null ? DateTime.parse(json['start_of_range']) : null,
      offset: json['offset'],
      offsetType: json['offset_type'],
      type: json['type'],
      sent: json['sent'],
      dismissed: json['dismissed'],
      homework: json['homework'] != null ? idOrEntityFrom(json['homework'], HomeworkModel.fromJson) : null,
      event: json['event'] != null ? idOrEntityFrom(json['event'], EventModel.fromJson) : null,
      course: json['course'] != null ? idOrEntityFrom(json['course'], CourseModel.fromJson) : null,
    );
  }

  ReminderModel copyWith({
    int? id,
    String? message,
    DateTime? startOfRange,
    int? offset,
    int? offsetType,
    int? type,
    bool? sent,
    bool? dismissed,
    IdOrEntity<HomeworkModel>? homework,
    IdOrEntity<EventModel>? event,
    IdOrEntity<CourseModel>? course,
  }) {
    return ReminderModel(
      id: id ?? this.id,
      message: message ?? this.message,
      startOfRange: startOfRange ?? this.startOfRange,
      offset: offset ?? this.offset,
      offsetType: offsetType ?? this.offsetType,
      type: type ?? this.type,
      sent: sent ?? this.sent,
      dismissed: dismissed ?? this.dismissed,
      homework: homework ?? this.homework,
      event: event ?? this.event,
      course: course ?? this.course,
    );
  }

  static DateTime _addCalendarDays(DateTime start, int days, tz.Location timeZone) {
    final local = tz.TZDateTime.from(start, timeZone);
    return HeliumDateTime.wallClockIn(
      tz.TZDateTime(timeZone, local.year, local.month, local.day + days, local.hour, local.minute, local.second),
      timeZone,
    ).toUtc();
  }
}
