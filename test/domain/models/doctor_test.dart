import 'package:clinica_vitalis_app/domain/models/doctor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Doctor', () {
    test('debe instanciar correctamente todas las propiedades por defecto', () {
      const doctor = Doctor(
        id: 'doc_1',
        name: 'Dr. Roberto Gómez',
        specialty: 'Cardiología',
        branch: 'Sede Central',
        photoUrl: 'https://example.com/photo.jpg',
      );

      expect(doctor.id, equals('doc_1'));
      expect(doctor.name, equals('Dr. Roberto Gómez'));
      expect(doctor.specialty, equals('Cardiología'));
      expect(doctor.branch, equals('Sede Central'));
      expect(doctor.photoUrl, equals('https://example.com/photo.jpg'));
      expect(doctor.isActive, isTrue);
      expect(doctor.medicalLicense, isEmpty);
      expect(doctor.allSpecialties, equals(['Cardiología']));
    });

    test('soporta matrícula profesional, múltiples especialidades y estado de actividad', () {
      const doctor = Doctor(
        id: 'doc_2',
        name: 'Dra. Laura Páez',
        specialty: 'Medicina General',
        specialties: ['Medicina General', 'Pediatría'],
        branch: 'Sede Norte',
        photoUrl: 'https://example.com/photo2.jpg',
        isActive: false,
        medicalLicense: 'MN 184920',
      );

      expect(doctor.isActive, isFalse);
      expect(doctor.medicalLicense, equals('MN 184920'));
      expect(doctor.specialties, equals(['Medicina General', 'Pediatría']));
      expect(doctor.allSpecialties, equals(['Medicina General', 'Pediatría']));
    });

    test('permite instancias constantes idénticas con const', () {
      const docA = Doctor(
        id: 'doc_1',
        name: 'Dr. Roberto Gómez',
        specialty: 'Cardiología',
        branch: 'Sede Central',
        photoUrl: 'https://example.com/photo.jpg',
      );
      const docB = Doctor(
        id: 'doc_1',
        name: 'Dr. Roberto Gómez',
        specialty: 'Cardiología',
        branch: 'Sede Central',
        photoUrl: 'https://example.com/photo.jpg',
      );

      expect(identical(docA, docB), isTrue);
      expect(docA == docB, isTrue);
      expect(docA.hashCode, equals(docB.hashCode));
    });

    test('copyWith clona y actualiza propiedades correctamente', () {
      const doc = Doctor(
        id: 'doc_1',
        name: 'Dr. Roberto Gómez',
        specialty: 'Cardiología',
        branch: 'Sede Central',
        photoUrl: 'https://example.com/photo.jpg',
      );

      final updated = doc.copyWith(
        isActive: false,
        medicalLicense: 'MN 112233',
        branch: 'Sede Belgrano',
      );

      expect(updated.id, equals('doc_1'));
      expect(updated.isActive, isFalse);
      expect(updated.medicalLicense, equals('MN 112233'));
      expect(updated.branch, equals('Sede Belgrano'));
      expect(updated.name, equals('Dr. Roberto Gómez'));
    });

    test('allSpecialties omite valores vacíos cuando falta especialidad', () {
      const doctor = Doctor(
        id: 'doc_empty',
        name: 'Dra. Prueba',
        specialty: '',
        specialties: ['', '  '],
        branch: 'Sede Central',
        photoUrl: '',
      );

      expect(doctor.allSpecialties, isEmpty);
    });
  });
}
