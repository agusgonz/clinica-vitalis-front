class TimeSlot {
  const TimeSlot({
    required this.startTime,
    required this.endTime,
    this.isAvailable = true,
    this.office = 'Consultorio 1',
  });

  final String startTime; // "HH:mm", e.g. "09:00"
  final String endTime; // "HH:mm", e.g. "09:30"
  final bool isAvailable;
  final String office;

  /// Formatted label for visual display (e.g. "09:00 HS").
  String get label => '$startTime HS';

  /// Determines whether the time slot belongs to the morning window (before 13:00).
  bool get isMorning {
    final hour = int.tryParse(startTime.split(':').first) ?? 0;
    return hour < 13;
  }

  /// Determines whether the time slot belongs to the afternoon window (from 13:00 onwards).
  bool get isAfternoon => !isMorning;

  TimeSlot copyWith({
    String? startTime,
    String? endTime,
    bool? isAvailable,
    String? office,
  }) {
    return TimeSlot(
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      isAvailable: isAvailable ?? this.isAvailable,
      office: office ?? this.office,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TimeSlot &&
        other.startTime == startTime &&
        other.endTime == endTime &&
        other.isAvailable == isAvailable &&
        other.office == office;
  }

  @override
  int get hashCode => Object.hash(startTime, endTime, isAvailable, office);
}
