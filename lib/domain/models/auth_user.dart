/// User roles recognized by the system for Role-Based Access Control (RBAC).
enum UserRole {
  /// Registered clinic patient (access to the Patient Portal).
  patient,

  /// Healthcare staff / Doctors (access to medical schedule and clinical records).
  healthStaff,

  /// Administrative staff (access to appointment management and patient registry).
  administrative,
}

/// Immutable domain model representing the authenticated session user.
class AuthUser {
  const AuthUser({
    required this.id,
    required this.dni,
    required this.name,
    required this.email,
    required this.role,
    this.profileId,
    this.plan,
    this.specialty,
    this.branch,
    this.photoUrl,
  });

  /// Unique user identifier (e.g., 'pac_123', 'doc_1', 'adm_001').
  final String id;

  /// Associated domain profile identifier (`profileId` / `patientId` / `practitionerId`).
  final String? profileId;

  /// National Identity Document (numeric).
  final String dni;

  /// Full first and last name.
  final String name;

  /// User's email address.
  final String email;

  /// Assigned role within the system (RBAC).
  final UserRole role;

  /// Health insurance or medical plan (patients only).
  final String? plan;

  /// Medical specialty (healthcare professionals only).
  final String? specialty;

  /// Assigned clinic branch.
  final String? branch;

  /// Profile photo URL.
  final String? photoUrl;
}
