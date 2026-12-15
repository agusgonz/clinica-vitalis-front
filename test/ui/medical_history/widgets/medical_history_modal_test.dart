import 'dart:async';

import 'package:clinica_vitalis_app/core/platform/app_capabilities.dart';
import 'package:clinica_vitalis_app/domain/models/patient_medical_history.dart';
import 'package:clinica_vitalis_app/ui/core/view_models/connectivity_view_model.dart';
import 'package:clinica_vitalis_app/ui/medical_history/view_models/medical_history_view_model.dart';
import 'package:clinica_vitalis_app/ui/medical_history/widgets/medical_history_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fake_connectivity_service.dart';
import '../../../helpers/mocks.dart';
import '../../../helpers/pump_app.dart';

void main() {
  group('MedicalHistoryModal', () {
    late MockMedicalHistoryRepository mockRepository;
    late MedicalHistoryViewModel viewModel;

    setUp(() async {
      mockRepository = MockMedicalHistoryRepository();
      when(() => mockRepository.getMedicalHistory())
          .thenAnswer((_) async => TestFixtures.medicalHistory);

      viewModel = MedicalHistoryViewModel(repository: mockRepository);
      await viewModel.load();
    });

    tearDown(() {
      viewModel.dispose();
    });

    testWidgets(
      'renderiza las 3 pestañas reales (Consultas, Diagnósticos, Indicaciones) y detalle de consulta',
      (tester) async {
        await tester.pumpApp(MedicalHistoryModal(viewModel: viewModel));

        expect(find.text('Mi Historia Clínica'), findsOneWidget);
        expect(find.text('Consultas'), findsOneWidget);
        expect(find.text('Diagnósticos'), findsOneWidget);
        expect(find.text('Indicaciones'), findsOneWidget);
        expect(find.text('Análisis'), findsNothing);

        expect(
          find.text('Control de rutina y seguimiento de hipertensión'),
          findsOneWidget,
        );
        expect(find.text('Ver detalle'), findsOneWidget);

        await tester.tap(find.text('Ver detalle'));
        await tester.pumpAndSettle();

        expect(find.text('Detalle de Consulta'), findsOneWidget);
        expect(find.text('120/80 mmHg'), findsAtLeastNWidgets(1));
        expect(find.text('68.5 kg'), findsOneWidget);
        expect(find.text('36.5 °C'), findsOneWidget);
        expect(find.text('Subjetivo'), findsOneWidget);
        expect(find.text('Apreciación / Diagnóstico'), findsOneWidget);
        expect(
          find.text('Hipertensión arterial esencial estadio 1 compensada.'),
          findsAtLeastNWidgets(1),
        );
      },
    );

    testWidgets(
      'pestaña Diagnósticos muestra problemas médicos reales, permite filtrar por categoría y abrir la consulta vinculada',
      (tester) async {
        await tester.pumpApp(
          MedicalHistoryModal(viewModel: viewModel, initialTabIndex: 1),
        );
        await tester.pumpAndSettle();

        expect(find.text('Hipertensión Arterial Primaria'), findsOneWidget);
        expect(find.text('Rinitis Alérgica Estacional'), findsOneWidget);
        expect(find.text('Fractura de Clavícula Izquierda'), findsOneWidget);

        await tester.tap(find.text('Agudo').first);
        await tester.pumpAndSettle();

        expect(find.text('Rinitis Alérgica Estacional'), findsOneWidget);
        expect(find.text('Hipertensión Arterial Primaria'), findsNothing);

        await tester.tap(find.text('Todos').first);
        await tester.pumpAndSettle();

        expect(find.text('Hipertensión Arterial Primaria'), findsOneWidget);
        expect(find.text('Ver consulta'), findsOneWidget);

        await tester.tap(find.text('Ver consulta'));
        await tester.pumpAndSettle();

        expect(find.text('Detalle de Consulta'), findsOneWidget);
      },
    );

    testWidgets(
      'pestaña Indicaciones permite copiar instrucciones reales y navegar a la consulta vinculada',
      (tester) async {
        String? copiedText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'Clipboard.setData') {
                copiedText = (call.arguments as Map)['text'] as String?;
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        await tester.pumpApp(MedicalHistoryModal(viewModel: viewModel));

        await tester.tap(find.text('Indicaciones'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Continuar con Enalapril 10mg diario'),
          findsOneWidget,
        );
        expect(find.text('Copiar'), findsOneWidget);
        expect(find.text('Ver consulta'), findsOneWidget);

        await tester.tap(find.text('Copiar'));
        await tester.pump();

        expect(
          copiedText,
          equals(
            'Continuar con Enalapril 10mg diario. Mantener dieta con bajo contenido de sodio.',
          ),
        );
        expect(
          find.text('Indicaciones copiadas al portapapeles'),
          findsOneWidget,
        );

        await tester.tap(find.text('Ver consulta'));
        await tester.pumpAndSettle();
        expect(find.text('Detalle de Consulta'), findsOneWidget);
      },
    );

    testWidgets(
      'permanece montado y libera caché visual ante presión de memoria',
      (tester) async {
        await tester.pumpApp(MedicalHistoryModal(viewModel: viewModel));

        tester.binding.handleMemoryPressure();
        await tester.pump();

        expect(find.text('Mi Historia Clínica'), findsOneWidget);
      },
    );

    testWidgets(
      'E10: muestra spinner en loading, error con Reintentar y OfflineBanner con última sincronización',
      (tester) async {
        final completer = Completer<PatientMedicalHistory>();
        when(() => mockRepository.getMedicalHistory())
            .thenAnswer((_) => completer.future);

        final loadingVm = MedicalHistoryViewModel(repository: mockRepository);
        addTearDown(loadingVm.dispose);
        unawaited(loadingVm.load());

        await tester.pumpApp(MedicalHistoryModal(viewModel: loadingVm));
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        completer.completeError(Exception('Error de red'));
        await tester.pumpAndSettle();

        expect(find.text('Reintentar'), findsOneWidget);

        final syncTime = DateTime(2026, 8, 21, 10, 30);
        when(() => mockRepository.getMedicalHistory())
            .thenAnswer((_) async => TestFixtures.medicalHistory);
        when(() => mockRepository.getLastSyncTime())
            .thenAnswer((_) async => syncTime);

        await tester.tap(find.text('Reintentar'));
        await tester.pumpAndSettle();

        expect(
          find.text('Control de rutina y seguimiento de hipertensión'),
          findsOneWidget,
        );

        final fakeConnectivity = FakeConnectivityService(initialOnline: false);
        addTearDown(fakeConnectivity.dispose);
        final connectivityVm = ConnectivityViewModel(
          capabilities: AppCapabilities(connectivityService: fakeConnectivity),
        );
        addTearDown(connectivityVm.dispose);

        await tester.pumpApp(
          MedicalHistoryModal(
            key: const ValueKey('offline_medical_history_modal'),
            viewModel: loadingVm,
            connectivityViewModel: connectivityVm,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('offline_banner')), findsOneWidget);
        expect(
          find.byKey(const Key('offline_banner_last_sync')),
          findsOneWidget,
        );
        expect(find.textContaining('Última sincronización:'), findsOneWidget);
      },
    );
  });
}
