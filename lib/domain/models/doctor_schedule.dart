class DoctorSchedule {
  const DoctorSchedule({
    required this.id,
    required this.doctorId,
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    this.slotDurationMinutes = 30,
    this.office = 'Consultorio 1',
    this.isActive = true,
  });

  final String id;
  final String doctorId;
  final int dayOfWeek; // 0: Sunday to 6: Saturday (matching backend model)
  final String startTime; // "HH:mm", e.g. "08:00"
  final String endTime; // "HH:mm", e.g. "13:00"
  final int slotDurationMinutes;
  final String office;
  final bool isActive;

  DoctorSchedule copyWith({
    String? id,
    String? doctorId,
    int? dayOfWeek,
    String? startTime,
    String? endTime,
    int? slotDurationMinutes,
    String? office,
    bool? isActive,
  }) {
    return DoctorSchedule(
      id: id ?? this.id,
      doctorId: doctorId ?? this.doctorId,
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      slotDurationMinutes: slotDurationMinutes ?? this.slotDurationMinutes,
      office: office ?? this.office,
      isActive: isActive ?? this.isActive,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DoctorSchedule &&
        other.id == id &&
        other.doctorId == doctorId &&
        other.dayOfWeek == dayOfWeek &&
        other.startTime == startTime &&
        other.endTime == endTime &&
        other.slotDurationMinutes == slotDurationMinutes &&
        other.office == office &&
        other.isActive == isActive;
  }

  @override
  int get hashCode => Object.hash(
    id,
    doctorId,
    dayOfWeek,
    startTime,
    endTime,
    slotDurationMinutes,
    office,
    isActive,
  );
}
