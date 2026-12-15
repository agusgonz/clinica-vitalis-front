import '../network/exceptions/api_exception.dart';

/// Contract interface for appointment, schedules and medical directory services.
abstract class AppointmentService {
  factory AppointmentService() = InMemoryAppointmentService;

  Future<List<String>> getSpecialties();

  Future<List<Map<String, dynamic>>> getAvailableDoctors();

  Future<Map<String, dynamic>> getPractitionerById({
    required String practitionerId,
  });

  Future<Map<String, dynamic>> createPractitioner({
    required Map<String, dynamic> practitionerData,
  });

  Future<Map<String, dynamic>> updatePractitioner({
    required String practitionerId,
    required Map<String, dynamic> practitionerData,
  });

  Future<List<Map<String, dynamic>>> getPractitionerAvailability({
    required String practitionerId,
  });

  Future<List<Map<String, dynamic>>> getDoctorSchedules({String? doctorId});

  Future<Map<String, dynamic>> saveDoctorSchedule({
    required Map<String, dynamic> scheduleData,
  });

  Future<List<Map<String, dynamic>>> getAvailableTimeSlots({
    required String doctorId,
    required String date,
  });

  Future<List<Map<String, dynamic>>> getScheduledAppointments();

  Future<Map<String, dynamic>> createAppointment({
    required Map<String, dynamic> appointmentData,
  });

  Future<Map<String, dynamic>> rescheduleOrUpdateAppointment({
    required String appointmentId,
    required Map<String, dynamic> updates,
  });

  Future<Map<String, dynamic>> cancelAppointment({
    required String appointmentId,
    String? cancellationReason,
  });
}

/// In-memory mock implementation of [AppointmentService] for development and offline testing.
class InMemoryAppointmentService implements AppointmentService {
  final List<Map<String, dynamic>> _createdAppointments = [];
  final List<Map<String, dynamic>> _doctors = [
    {
      'id': 'doc_1',
      'name': 'Dr. Roberto Gómez',
      'firstName': 'Roberto',
      'lastName': 'Gómez',
      'email': 'roberto.gomez@vitalis.com',
      'matricula': 'MN 145892',
      'licenseNumber': 'MN 145892',
      'specialty': 'Cardiología',
      'specialties': ['Cardiología'],
      'branch': 'Sede Central',
      'photo_url': 'https://images.unsplash.com/photo-1622253692010-333f2da6031d?w=80&auto=format&fit=crop&q=80',
      'is_active': true,
      'isActive': true,
    },
    {
      'id': 'doc_2',
      'name': 'Dra. Laura Páez',
      'firstName': 'Laura',
      'lastName': 'Páez',
      'email': 'laura.paez@vitalis.com',
      'matricula': 'MN 167431',
      'licenseNumber': 'MN 167431',
      'specialty': 'Medicina General',
      'specialties': ['Medicina General', 'Pediatría'],
      'branch': 'Sede Norte',
      'photo_url': 'https://images.unsplash.com/photo-1758691462651-611d730c5272?w=80&auto=format&fit=crop&q=80',
      'is_active': true,
      'isActive': true,
    },
    {
      'id': 'doc_3',
      'name': 'Dr. Martín Silva',
      'firstName': 'Martín',
      'lastName': 'Silva',
      'email': 'martin.silva@vitalis.com',
      'matricula': 'MN 189024',
      'licenseNumber': 'MN 189024',
      'specialty': 'Dermatología',
      'specialties': ['Dermatología'],
      'branch': 'Sede Central',
      'photo_url': 'https://images.unsplash.com/photo-1537368910025-700350fe46c7?w=80&auto=format&fit=crop&q=80',
      'is_active': true,
      'isActive': true,
    },
    {
      'id': 'doc_4',
      'name': 'Dra. Sofía Benítez',
      'firstName': 'Sofía',
      'lastName': 'Benítez',
      'email': 'sofia.benitez@vitalis.com',
      'matricula': 'MN 198452',
      'licenseNumber': 'MN 198452',
      'specialty': 'Traumatología',
      'specialties': ['Traumatología'],
      'branch': 'Sede Belgrano',
      'photo_url': 'https://images.unsplash.com/photo-1559839734-2b71ea197ec2?w=80&auto=format&fit=crop&q=80',
      'is_active': true,
      'isActive': true,
    },
  ];

  final List<Map<String, dynamic>> _seedAppointments = [
    {
      'id': 'turno_101',
      'paciente_id': 'pac_123',
      'motivo': 'Control Cardiológico',
      'doctor': {
        'id': 'doc_1',
        'name': 'Dr. Roberto Gómez',
        'matricula': 'MN 145892',
        'specialty': 'Cardiología',
        'specialties': ['Cardiología'],
        'branch': 'Sede Central',
        'photo_url': 'https://images.unsplash.com/photo-1622253692010-333f2da6031d?w=100&auto=format&fit=crop&q=80',
        'is_active': true,
      },
      'date_time': 'Viernes, 21 de Agosto - 10:30 hs',
      'office': 'Consultorio 304',
      'branch': 'Sede Central',
      'status': 'booked',
      'is_upcoming': true,
    },
    {
      'id': 'turno_100',
      'paciente_id': 'pac_123',
      'motivo': 'Chequeo Clínico',
      'doctor': {
        'id': 'doc_2',
        'name': 'Dra. Laura Páez',
        'matricula': 'MN 167431',
        'specialty': 'Medicina General',
        'specialties': ['Medicina General', 'Pediatría'],
        'branch': 'Sede Norte',
        'photo_url': 'https://images.unsplash.com/photo-1622253692010-333f2da6031d?w=100&auto=format&fit=crop&q=80',
        'is_active': true,
      },
      'date_time': '10 Jul 2026',
      'office': 'Consultorio 102',
      'branch': 'Sede Norte',
      'status': 'attended',
      'is_upcoming': false,
    },
  ];

  @override
  Future<List<String>> getSpecialties() async {
    await Future.delayed(const Duration(milliseconds: 150));
    return const [
      'Cardiología',
      'Dermatología',
      'Medicina General',
      'Pediatría',
      'Traumatología',
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> getAvailableDoctors() async {
    await Future.delayed(const Duration(milliseconds: 300));
    return _doctors.map((d) => Map<String, dynamic>.from(d)).toList();
  }

  @override
  Future<Map<String, dynamic>> getPractitionerById({
    required String practitionerId,
  }) async {
    await Future.delayed(const Duration(milliseconds: 150));
    final index = _doctors.indexWhere((d) => d['id'] == practitionerId);
    if (index == -1) {
      throw const NotFoundException(message: 'Profesional no encontrado.');
    }
    return Map<String, dynamic>.from(_doctors[index]);
  }

  @override
  Future<Map<String, dynamic>> createPractitioner({
    required Map<String, dynamic> practitionerData,
  }) async {
    await Future.delayed(const Duration(milliseconds: 200));
    final email = (practitionerData['email'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    final license =
        (practitionerData['licenseNumber'] ??
                practitionerData['matricula'] ??
                '')
            .toString()
            .trim();
    final duplicate = _doctors.any(
      (d) =>
          (email.isNotEmpty && d['email']?.toString().toLowerCase() == email) ||
          (license.isNotEmpty &&
              (d['licenseNumber'] == license || d['matricula'] == license)),
    );
    if (duplicate) {
      throw const ConflictException(
        message: 'Ya existe un profesional con ese correo o matrícula.',
      );
    }

    final firstName = (practitionerData['firstName'] ?? '').toString().trim();
    final lastName = (practitionerData['lastName'] ?? '').toString().trim();
    final fullName = [firstName, lastName].where((s) => s.isNotEmpty).join(' ');
    final rawSpecialties = practitionerData['specialties'];
    final specialties = rawSpecialties is List
        ? rawSpecialties.map((e) => e.toString()).toList()
        : <String>[];
    final isActive = practitionerData['isActive'] as bool? ?? true;

    final created = <String, dynamic>{
      'id': 'doc_${DateTime.now().microsecondsSinceEpoch}',
      'email': email,
      'firstName': firstName,
      'lastName': lastName,
      'name': fullName.isNotEmpty
          ? fullName
          : (practitionerData['name'] ?? '').toString(),
      'licenseNumber': license,
      'matricula': license,
      'specialties': specialties,
      'specialty': specialties.isNotEmpty ? specialties.first : '',
      'branch': (practitionerData['branch'] ?? 'Sede Central').toString(),
      'photo_url': (practitionerData['photo_url'] ?? '').toString(),
      'isActive': isActive,
      'is_active': isActive,
    };
    _doctors.add(created);
    return Map<String, dynamic>.from(created);
  }

  @override
  Future<Map<String, dynamic>> updatePractitioner({
    required String practitionerId,
    required Map<String, dynamic> practitionerData,
  }) async {
    await Future.delayed(const Duration(milliseconds: 200));
    final index = _doctors.indexWhere((d) => d['id'] == practitionerId);
    if (index == -1) {
      throw const NotFoundException(message: 'Profesional no encontrado.');
    }

    final current = Map<String, dynamic>.from(_doctors[index]);
    final firstName =
        (practitionerData['firstName'] ?? current['firstName'] ?? '')
            .toString()
            .trim();
    final lastName = (practitionerData['lastName'] ?? current['lastName'] ?? '')
        .toString()
        .trim();
    final combinedName = [
      firstName,
      lastName,
    ].where((s) => s.isNotEmpty).join(' ');
    final specialties = practitionerData['specialties'] is List
        ? (practitionerData['specialties'] as List)
              .map((e) => e.toString())
              .toList()
        : (current['specialties'] as List?)
                  ?.map((e) => e.toString())
                  .toList() ??
              const <String>[];
    final isActive =
        practitionerData['isActive'] as bool? ??
        current['isActive'] as bool? ??
        true;
    final license =
        (practitionerData['licenseNumber'] ??
                practitionerData['matricula'] ??
                current['licenseNumber'] ??
                '')
            .toString()
            .trim();

    final updated = <String, dynamic>{
      ...current,
      ...practitionerData,
      'id': practitionerId,
      'firstName': firstName,
      'lastName': lastName,
      'name': combinedName.isNotEmpty
          ? combinedName
          : (practitionerData['name'] ?? current['name'] ?? '').toString(),
      'licenseNumber': license,
      'matricula': license,
      'specialties': specialties,
      'specialty': specialties.isNotEmpty
          ? specialties.first
          : (current['specialty'] ?? '').toString(),
      'isActive': isActive,
      'is_active': isActive,
    };
    _doctors[index] = updated;
    return Map<String, dynamic>.from(updated);
  }

  @override
  Future<List<Map<String, dynamic>>> getPractitionerAvailability({
    required String practitionerId,
  }) => getDoctorSchedules(doctorId: practitionerId);

  @override
  Future<List<Map<String, dynamic>>> getDoctorSchedules({
    String? doctorId,
  }) async {
    await Future.delayed(const Duration(milliseconds: 200));
    final allSchedules = [
      {
        'id': 'sch_1',
        'profesionalId': 'doc_1',
        'diaSemana': 1, // Lunes
        'horaInicio': '08:00',
        'horaFin': '13:00',
        'duracionTurnoMinutos': 30,
        'consultorio': 'Consultorio 304',
        'activo': true,
      },
      {
        'id': 'sch_2',
        'profesionalId': 'doc_1',
        'diaSemana': 3, // Wednesday
        'horaInicio': '14:00',
        'horaFin': '18:00',
        'duracionTurnoMinutos': 30,
        'consultorio': 'Consultorio 304',
        'activo': true,
      },
      {
        'id': 'sch_3',
        'profesionalId': 'doc_1',
        'diaSemana': 5, // Friday
        'horaInicio': '09:00',
        'horaFin': '16:00',
        'duracionTurnoMinutos': 30,
        'consultorio': 'Consultorio 304',
        'activo': true,
      },
      {
        'id': 'sch_4',
        'profesionalId': 'doc_2',
        'diaSemana': 2, // Martes
        'horaInicio': '08:30',
        'horaFin': '12:30',
        'duracionTurnoMinutos': 30,
        'consultorio': 'Consultorio 102',
        'activo': true,
      },
      {
        'id': 'sch_5',
        'profesionalId': 'doc_2',
        'diaSemana': 4, // Jueves
        'horaInicio': '14:00',
        'horaFin': '18:30',
        'duracionTurnoMinutos': 30,
        'consultorio': 'Consultorio 102',
        'activo': true,
      },
    ];

    if (doctorId != null && doctorId.isNotEmpty) {
      return allSchedules.where((s) => s['profesionalId'] == doctorId).toList();
    }
    return allSchedules;
  }

  @override
  Future<Map<String, dynamic>> saveDoctorSchedule({
    required Map<String, dynamic> scheduleData,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final id = (scheduleData['id'] as String?)?.trim();
    return {
      ...scheduleData,
      'id': id == null || id.isEmpty
          ? 'sch_${DateTime.now().microsecondsSinceEpoch}'
          : id,
    };
  }

  @override
  Future<List<Map<String, dynamic>>> getAvailableTimeSlots({
    required String doctorId,
    required String date,
  }) async {
    await Future.delayed(const Duration(milliseconds: 200));
    return [
      {
        'horaInicio': '08:30',
        'horaFin': '09:00',
        'consultorio': 'Consultorio 304',
        'disponible': true,
      },
      {
        'horaInicio': '09:00',
        'horaFin': '09:30',
        'consultorio': 'Consultorio 304',
        'disponible': true,
      },
      {
        'horaInicio': '09:30',
        'horaFin': '10:00',
        'consultorio': 'Consultorio 304',
        'disponible': true,
      },
      {
        'horaInicio': '10:30',
        'horaFin': '11:00',
        'consultorio': 'Consultorio 304',
        'disponible': true,
      },
      {
        'horaInicio': '11:30',
        'horaFin': '12:00',
        'consultorio': 'Consultorio 304',
        'disponible': false,
      },
      {
        'horaInicio': '14:00',
        'horaFin': '14:30',
        'consultorio': 'Consultorio 304',
        'disponible': true,
      },
      {
        'horaInicio': '15:00',
        'horaFin': '15:30',
        'consultorio': 'Consultorio 304',
        'disponible': true,
      },
      {
        'horaInicio': '16:00',
        'horaFin': '16:30',
        'consultorio': 'Consultorio 304',
        'disponible': true,
      },
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> getScheduledAppointments() async {
    await Future.delayed(const Duration(milliseconds: 300));
    return [
      ..._seedAppointments.map((a) => Map<String, dynamic>.from(a)),
      ..._createdAppointments.map((a) => Map<String, dynamic>.from(a)),
    ];
  }

  @override
  Future<Map<String, dynamic>> createAppointment({
    required Map<String, dynamic> appointmentData,
  }) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final createdAppointment = <String, dynamic>{
      'id': 'turno_${DateTime.now().microsecondsSinceEpoch}',
      'doctor': appointmentData['doctor'],
      'paciente_id':
          appointmentData['paciente_id'] ??
          appointmentData['patient_id'] ??
          appointmentData['patientId'] ??
          'pac_123',
      'motivo':
          appointmentData['motivo'] ??
          appointmentData['reason'] ??
          'Consulta Médica',
      if (appointmentData['date'] != null) 'date': appointmentData['date'],
      if (appointmentData['startTime'] != null)
        'startTime': appointmentData['startTime'],
      if (appointmentData['endTime'] != null)
        'endTime': appointmentData['endTime'],
      'date_time': appointmentData['date_time'],
      'office': appointmentData['office'] ?? 'Consultorio 304',
      'branch': appointmentData['branch'] ?? 'Sede Central',
      'status': 'booked',
      'is_upcoming': true,
    };
    _createdAppointments.insert(0, createdAppointment);
    return Map<String, dynamic>.from(createdAppointment);
  }

  @override
  Future<Map<String, dynamic>> rescheduleOrUpdateAppointment({
    required String appointmentId,
    required Map<String, dynamic> updates,
  }) async {
    await Future.delayed(const Duration(milliseconds: 200));

    final allLists = [_createdAppointments, _seedAppointments];
    Map<String, dynamic>? target;
    List<Map<String, dynamic>>? targetList;
    int targetIndex = -1;

    for (final list in allLists) {
      final idx = list.indexWhere((a) => a['id'] == appointmentId);
      if (idx != -1) {
        target = Map<String, dynamic>.from(list[idx]);
        targetList = list;
        targetIndex = idx;
        break;
      }
    }

    if (target == null || targetList == null) {
      throw const NotFoundException(message: 'Turno no encontrado.');
    }

    final nextPractitionerId =
        (updates['practitionerId'] ??
                (target['doctor'] is Map
                    ? (target['doctor'] as Map)['id']
                    : null) ??
                '')
            .toString();
    final nextDate = (updates['date'] ?? target['date'] ?? '').toString();
    final nextStart = (updates['startTime'] ?? target['startTime'] ?? '')
        .toString();

    if (nextPractitionerId.isNotEmpty &&
        nextDate.isNotEmpty &&
        nextStart.isNotEmpty) {
      final hasConflict = [..._createdAppointments, ..._seedAppointments].any((
        other,
      ) {
        if (other['id'] == appointmentId) return false;
        if (other['status'] == 'cancelled') return false;
        final otherDocId = other['doctor'] is Map
            ? (other['doctor'] as Map)['id']?.toString()
            : other['practitionerId']?.toString();
        return otherDocId == nextPractitionerId &&
            other['date']?.toString() == nextDate &&
            other['startTime']?.toString() == nextStart;
      });
      if (hasConflict) {
        throw const ConflictException(
          message: 'El horario seleccionado ya se encuentra reservado.',
        );
      }
    }

    if (updates['practitionerId'] != null) {
      final docMatch = _doctors
          .where((d) => d['id'] == updates['practitionerId'])
          .firstOrNull;
      if (docMatch != null) {
        target['doctor'] = Map<String, dynamic>.from(docMatch);
      }
    }
    if (updates['date'] != null) target['date'] = updates['date'];
    if (updates['startTime'] != null) {
      target['startTime'] = updates['startTime'];
    }
    if (updates['endTime'] != null) target['endTime'] = updates['endTime'];
    if (updates['office'] != null) target['office'] = updates['office'];
    if (updates['specialty'] != null) {
      target['specialty'] = updates['specialty'];
    }
    if (updates['status'] != null) {
      target['status'] = updates['status'];
      target['is_upcoming'] = updates['status'] == 'booked';
    }
    if (updates['date'] != null || updates['startTime'] != null) {
      final d = (target['date'] ?? '').toString();
      final t = (target['startTime'] ?? '').toString();
      if (d.isNotEmpty && t.isNotEmpty) {
        final parts = d.split('-');
        final formattedDate = parts.length == 3
            ? '${parts[2]}/${parts[1]}/${parts[0]}'
            : d;
        target['date_time'] = '$formattedDate - $t hs';
      }
    }

    targetList[targetIndex] = target;
    return Map<String, dynamic>.from(target);
  }

  @override
  Future<Map<String, dynamic>> cancelAppointment({
    required String appointmentId,
    String? cancellationReason,
  }) async {
    await Future.delayed(const Duration(milliseconds: 200));
    final reason = cancellationReason?.trim();
    for (final list in [_createdAppointments, _seedAppointments]) {
      final idx = list.indexWhere((a) => a['id'] == appointmentId);
      if (idx != -1) {
        list[idx] = {
          ...list[idx],
          'status': 'cancelled',
          'is_upcoming': false,
          if (reason != null && reason.isNotEmpty) 'cancellationReason': reason,
        };
        break;
      }
    }
    return {
      'id': appointmentId,
      'status': 'cancelled',
      'estado': 'cancelada',
      'cancelled_at': DateTime.now().toIso8601String(),
      if (reason != null && reason.isNotEmpty) 'cancellationReason': reason,
    };
  }
}
