/// Service contract for creating and querying clinical encounters.
abstract interface class ClinicalEncounterService {
  Future<Map<String, dynamic>> createEncounter({
    required Map<String, dynamic> encounterData,
  });

  Future<List<Map<String, dynamic>>> getEncounters({
    String? patientId,
    String? practitionerId,
    String? date,
  });
}

/// Stateless mock implementation for development and testing.
class InMemoryClinicalEncounterService implements ClinicalEncounterService {
  static const simulatedDelay = Duration(milliseconds: 250);

  @override
  Future<Map<String, dynamic>> createEncounter({
    required Map<String, dynamic> encounterData,
  }) async {
    await Future<void>.delayed(simulatedDelay);
    return {
      ...encounterData,
      'id': 'enc_${DateTime.now().microsecondsSinceEpoch}',
      'date': DateTime.now().toIso8601String(),
    };
  }

  @override
  Future<List<Map<String, dynamic>>> getEncounters({
    String? patientId,
    String? practitionerId,
    String? date,
  }) async {
    await Future<void>.delayed(simulatedDelay);
    return const [];
  }
}
