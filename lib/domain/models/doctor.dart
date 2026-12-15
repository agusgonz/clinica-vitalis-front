import 'package:flutter/foundation.dart';

/// Immutable domain model representing a healthcare professional in Clínica Vitalis.
@immutable
class Doctor {
  const Doctor({
    required this.id,
    required this.name,
    required this.specialty,
    required this.branch,
    required this.photoUrl,
    this.isActive = true,
    this.medicalLicense = '',
    List<String>? specialties,
  }) : specialties = specialties ?? const [];

  final String id;
  final String name;
  final String specialty;
  final List<String> specialties;
  final String branch;
  final String photoUrl;
  final bool isActive;
  final String medicalLicense;

  /// Returns all specialties associated with the doctor, including the primary specialty.
  List<String> get allSpecialties {
    final cleanedSpecialties = specialties
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final cleanPrimary = specialty.trim();
    if (cleanedSpecialties.isNotEmpty) {
      if (cleanPrimary.isEmpty || cleanedSpecialties.contains(cleanPrimary)) {
        return cleanedSpecialties;
      }
      return [cleanPrimary, ...cleanedSpecialties];
    }
    if (cleanPrimary.isNotEmpty) {
      return [cleanPrimary];
    }
    return const [];
  }

  Doctor copyWith({
    String? id,
    String? name,
    String? specialty,
    List<String>? specialties,
    String? branch,
    String? photoUrl,
    bool? isActive,
    String? medicalLicense,
  }) {
    return Doctor(
      id: id ?? this.id,
      name: name ?? this.name,
      specialty: specialty ?? this.specialty,
      specialties: specialties ?? this.specialties,
      branch: branch ?? this.branch,
      photoUrl: photoUrl ?? this.photoUrl,
      isActive: isActive ?? this.isActive,
      medicalLicense: medicalLicense ?? this.medicalLicense,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Doctor &&
        other.id == id &&
        other.name == name &&
        other.specialty == specialty &&
        listEquals(other.specialties, specialties) &&
        other.branch == branch &&
        other.photoUrl == photoUrl &&
        other.isActive == isActive &&
        other.medicalLicense == medicalLicense;
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    specialty,
    Object.hashAll(specialties),
    branch,
    photoUrl,
    isActive,
    medicalLicense,
  );

  @override
  String toString() =>
      'Doctor(id: $id, name: $name, specialty: $specialty, license: $medicalLicense, active: $isActive)';

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'specialty': specialty,
    'specialties': specialties,
    'branch': branch,
    'photo_url': photoUrl,
    'is_active': isActive,
    'medical_license': medicalLicense,
  };

  factory Doctor.fromJson(Map<String, dynamic> json) {
    final rawSpecialties = json['specialties'];
    final List<String> parsedSpecialties;
    if (rawSpecialties is List) {
      parsedSpecialties = rawSpecialties.map((e) => e.toString()).toList();
    } else {
      parsedSpecialties = const [];
    }

    return Doctor(
      id: (json['id'] ?? '') as String,
      name: (json['name'] ?? '') as String,
      specialty: (json['specialty'] ?? '') as String,
      specialties: parsedSpecialties,
      branch: (json['branch'] ?? '') as String,
      photoUrl: (json['photo_url'] ?? json['photoUrl'] ?? '') as String,
      isActive: (json['is_active'] ?? json['isActive'] ?? true) as bool,
      medicalLicense:
          (json['medical_license'] ?? json['medicalLicense'] ?? '') as String,
    );
  }
}
