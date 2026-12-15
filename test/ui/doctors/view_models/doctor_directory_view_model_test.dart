import 'package:clinica_vitalis_app/domain/models/doctor.dart';
import 'package:clinica_vitalis_app/ui/core/enums/loading_status.dart';
import 'package:clinica_vitalis_app/ui/doctors/view_models/doctor_directory_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';

void main() {
  group('DoctorDirectoryViewModel', () {
    late MockAppointmentRepository mockRepository;
    late DoctorDirectoryViewModel viewModel;

    final testDoctors = [
      const Doctor(
        id: 'doc_1',
        name: 'Dr. Roberto Gómez',
        specialty: 'Cardiología',
        branch: 'Sede Central',
        photoUrl: 'https://example.com/doc1.jpg',
        isActive: true,
        medicalLicense: 'MN 145892',
        specialties: ['Cardiología'],
      ),
      const Doctor(
        id: 'doc_2',
        name: 'Dra. Laura Paez',
        specialty: 'Medicina General',
        branch: 'Sede Norte',
        photoUrl: 'https://example.com/doc2.jpg',
        isActive: true,
        medicalLicense: 'MN 158902',
        specialties: ['Medicina General', 'Dermatología'],
      ),
      const Doctor(
        id: 'doc_3',
        name: 'Dr. Carlos Mendez',
        specialty: 'Pediatría',
        branch: 'Sede Sur',
        photoUrl: 'https://example.com/doc3.jpg',
        isActive: false,
        medicalLicense: 'MN 112233',
        specialties: ['Pediatría'],
      ),
    ];

    setUp(() {
      mockRepository = MockAppointmentRepository();
      when(() => mockRepository.getSpecialties()).thenAnswer(
        (_) async => [
          'Cardiología',
          'Medicina General',
          'Dermatología',
          'Pediatría',
        ],
      );
      when(() => mockRepository.getAvailableDoctors())
          .thenAnswer((_) async => testDoctors);

      viewModel = DoctorDirectoryViewModel(repository: mockRepository);
    });

    test('estado inicial está configurado correctamente', () {
      expect(viewModel.status, equals(LoadingStatus.initial));
      expect(viewModel.doctors, isEmpty);
      expect(viewModel.specialties, isEmpty);
      expect(viewModel.searchQuery, isEmpty);
      expect(viewModel.selectedSpecialty, isNull);
      expect(viewModel.activeFilter, isNull);
    });

    test(
      'load() obtiene doctores, especialidades y calcula métricas KPI',
      () async {
        await viewModel.load();

        expect(viewModel.status, equals(LoadingStatus.success));
        expect(viewModel.doctors, hasLength(3));
        expect(viewModel.totalDoctorsCount, equals(3));
        expect(viewModel.activeDoctorsCount, equals(2));
        expect(viewModel.specialtiesCount, equals(4));
      },
    );

    test('filtra por búsqueda de texto por nombre y matrícula', () async {
      await viewModel.load();

      viewModel.setSearchQuery('Gómez');
      expect(viewModel.filteredDoctors, hasLength(1));
      expect(viewModel.filteredDoctors.first.name, contains('Gómez'));

      viewModel.setSearchQuery('158902');
      expect(viewModel.filteredDoctors, hasLength(1));
      expect(
        viewModel.filteredDoctors.first.medicalLicense,
        equals('MN 158902'),
      );
    });

    test('filtra por especialidad seleccionada', () async {
      await viewModel.load();

      viewModel.filterBySpecialty('Dermatología');
      expect(viewModel.filteredDoctors, hasLength(1));
      expect(viewModel.filteredDoctors.first.name, equals('Dra. Laura Paez'));

      viewModel.filterBySpecialty('Todas');
      expect(viewModel.filteredDoctors, hasLength(3));
    });

    test('filtra por estado activo/inactivo', () async {
      await viewModel.load();

      viewModel.filterByStatus(true);
      expect(viewModel.filteredDoctors, hasLength(2));
      expect(viewModel.filteredDoctors.every((d) => d.isActive), isTrue);

      viewModel.filterByStatus(false);
      expect(viewModel.filteredDoctors, hasLength(1));
      expect(viewModel.filteredDoctors.first.name, equals('Dr. Carlos Mendez'));
    });

    test('clearFilters() restablece todos los filtros activos', () async {
      await viewModel.load();

      viewModel.setSearchQuery('Gómez');
      viewModel.filterBySpecialty('Cardiología');
      viewModel.filterByStatus(true);

      viewModel.clearFilters();

      expect(viewModel.searchQuery, isEmpty);
      expect(viewModel.selectedSpecialty, isNull);
      expect(viewModel.activeFilter, isNull);
      expect(viewModel.filteredDoctors, hasLength(3));
    });

    test('E09: load() expone mensaje amigable al expirar timeout', () async {
      final slowVm = DoctorDirectoryViewModel(
        repository: mockRepository,
        requestTimeout: const Duration(milliseconds: 15),
      );
      when(() => mockRepository.getAvailableDoctors()).thenAnswer((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 80));
        return testDoctors;
      });

      await slowVm.load();

      expect(slowVm.status, equals(LoadingStatus.error));
      expect(
        slowVm.errorMessage,
        equals('La conexión es lenta. Por favor, reintenta.'),
      );
    });

    test('D07: createPractitioner registra profesional y lo agrega a la lista y especialidades', () async {
      await viewModel.load();

      const created = Doctor(
        id: 'doc_4',
        name: 'Dra. Sofía Vera',
        specialty: 'Neurología',
        branch: 'Sede Central',
        photoUrl: '',
        isActive: true,
        medicalLicense: 'MN 201122',
        specialties: ['Neurología'],
      );

      when(
        () => mockRepository.createPractitioner(
          email: 'sofia.vera@vitalis.com',
          password: 'password123',
          licenseNumber: 'MN 201122',
          firstName: 'Sofía',
          lastName: 'Vera',
          specialties: ['Neurología'],
          isActive: true,
        ),
      ).thenAnswer((_) async => created);

      final ok = await viewModel.createPractitioner(
        email: 'sofia.vera@vitalis.com',
        password: 'password123',
        licenseNumber: 'MN 201122',
        firstName: 'Sofía',
        lastName: 'Vera',
        specialties: ['Neurología'],
      );

      expect(ok, isTrue);
      expect(viewModel.mutationStatus, equals(LoadingStatus.success));
      expect(viewModel.doctors.first, equals(created));
      expect(viewModel.specialties, contains('Neurología'));
    });

    test(
      'D07: updatePractitioner actualiza datos y estado activo del profesional',
      () async {
        await viewModel.load();

        final updated = testDoctors.first.copyWith(
          isActive: false,
          medicalLicense: 'MN 999888',
          specialties: const ['Cardiología', 'Electrofisiología'],
        );

        when(
          () => mockRepository.updatePractitioner(
            practitionerId: 'doc_1',
            email: null,
            licenseNumber: 'MN 999888',
            firstName: 'Dr. Roberto',
            lastName: 'Gómez',
            specialties: ['Cardiología', 'Electrofisiología'],
            isActive: false,
          ),
        ).thenAnswer((_) async => updated);

        final ok = await viewModel.updatePractitioner(
          practitionerId: 'doc_1',
          licenseNumber: 'MN 999888',
          firstName: 'Dr. Roberto',
          lastName: 'Gómez',
          specialties: ['Cardiología', 'Electrofisiología'],
          isActive: false,
        );

        expect(ok, isTrue);
        expect(
          viewModel.doctors.firstWhere((d) => d.id == 'doc_1').isActive,
          isFalse,
        );
        expect(viewModel.activeDoctorsCount, equals(1));
        expect(viewModel.specialties, contains('Electrofisiología'));
      },
    );
  });
}
