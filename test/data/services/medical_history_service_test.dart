import 'package:clinica_vitalis_app/data/services/medical_history_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MedicalHistoryService', () {
    late MedicalHistoryService service;

    setUp(() {
      service = const MedicalHistoryService();
    });

    test(
      'getRecords retorna consultas e indicaciones reales sin datos fantasma',
      () async {
        final records = await service.getRecords();

        expect(records, hasLength(2));
        expect(records[0]['record_type'], equals('encounter'));
        expect(records[0]['_id'], equals('enc_001'));
        expect(records[1]['record_type'], equals('prescription'));
        expect(records[1]['encounterId'], equals('enc_001'));
      },
    );

    test('getMedicalHistory retorna encounters, medicalProblems y prescriptions alineados al OpenAPI', () async {
      final history = await service.getMedicalHistory();

      final encounters = history['encounters'] as List<dynamic>;
      final problems = history['medicalProblems'] as List<dynamic>;
      final prescriptions = history['prescriptions'] as List<dynamic>;

      expect(encounters, hasLength(1));
      expect(problems, hasLength(1));
      expect(prescriptions, hasLength(1));
      expect(
        (prescriptions.first as Map<String, dynamic>)['planInstructions'],
        contains('Enalapril'),
      );
    });

    test('getLatestEncounter retorna datos del último encuentro clínico con signos vitales y SOAP', () async {
      final encounter = await service.getLatestEncounter();

      expect(encounter, isNotNull);
      expect(encounter!['id'], equals('enc_001'));
      expect(encounter['doctor_name'], equals('Dra. Laura Paez'));
      expect(encounter['specialty'], equals('Medicina General'));

      final vitals = encounter['vitals'] as Map<String, dynamic>;
      expect(vitals['systolic_pressure'], equals(120));
      expect(vitals['diastolic_pressure'], equals(80));
      expect(vitals['weight'], equals(68.5));
      expect(vitals['temperature'], equals(36.5));

      final soap = encounter['soap'] as Map<String, dynamic>;
      expect(soap['assessment'], contains('Hipertensión'));
      expect(soap['plan'], contains('Enalapril'));
    });
  });
}
