import 'dart:async';

import 'package:clinica_vitalis_app/core/platform/app_capabilities.dart';
import 'package:clinica_vitalis_app/core/platform/app_policies.dart';
import 'package:clinica_vitalis_app/ui/core/view_models/connectivity_view_model.dart';
import 'package:clinica_vitalis_app/ui/core/widgets/offline_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fake_connectivity_service.dart';

class MockAppCapabilities extends Mock implements AppCapabilities {}

void main() {
  group('OfflineBanner Widget Tests', () {
    testWidgets(
      'Muestra OfflineBanner cuando hay pérdida de red y existen datos en caché',
      (tester) async {
        final mockCapabilities = MockAppCapabilities();
        final controller = StreamController<bool>.broadcast();

        when(() => mockCapabilities.isNetworkConnectivityAvailable)
            .thenAnswer((_) async => false);
        when(() => mockCapabilities.hasNetworkConnectivity)
            .thenAnswer((_) => controller.stream);

        final viewModel = ConnectivityViewModel(capabilities: mockCapabilities);
        controller.add(false);
        await tester.pump();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: OfflineBanner(
                viewModel: viewModel,
                policies: const AppPolicies(),
                hasCachedData: true,
              ),
            ),
          ),
        );

        expect(find.byKey(const Key('offline_banner')), findsOneWidget);
        expect(
          find.text('Modo sin conexión - Visualizando copia local'),
          findsOneWidget,
        );

        viewModel.dispose();
        await controller.close();
      },
    );

    testWidgets('Oculta OfflineBanner cuando hay red o no hay datos en caché', (
      tester,
    ) async {
      final mockCapabilities = MockAppCapabilities();
      final controller = StreamController<bool>.broadcast();

      when(() => mockCapabilities.isNetworkConnectivityAvailable)
          .thenAnswer((_) async => true);
      when(() => mockCapabilities.hasNetworkConnectivity)
          .thenAnswer((_) => controller.stream);

      final viewModel = ConnectivityViewModel(capabilities: mockCapabilities);
      controller.add(true);
      await tester.pump();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OfflineBanner(
              viewModel: viewModel,
              policies: const AppPolicies(),
              hasCachedData: false,
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('offline_banner')), findsNothing);

      viewModel.dispose();
      await controller.close();
    });

    testWidgets(
      'T013: FakeConnectivityService conmuta OfflineBanner dinámicamente y bloquea mutaciones transaccionales',
      (tester) async {
        final fakeService = FakeConnectivityService(initialOnline: true);
        final capabilities = AppCapabilities(connectivityService: fakeService);
        final viewModel = ConnectivityViewModel(capabilities: capabilities);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  OfflineBanner(
                    viewModel: viewModel,
                    policies: const AppPolicies(),
                    hasCachedData: true,
                  ),
                  ListenableBuilder(
                    listenable: viewModel,
                    builder: (context, _) {
                      return ElevatedButton(
                        key: const Key('mutation_button'),
                        onPressed: viewModel.canPerformMutations ? () {} : null,
                        child: const Text('Confirmar'),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Initially online: no banner is shown and button is enabled
        expect(find.byKey(const Key('offline_banner')), findsNothing);
        final buttonOnline = tester.widget<ElevatedButton>(
          find.byKey(const Key('mutation_button')),
        );
        expect(buttonOnline.onPressed, isNotNull);

        // Simulate network outage with FakeConnectivityService
        fakeService.setConnectivity(false);
        await tester.pumpAndSettle();

        // Now offline: banner is shown and button is disabled
        expect(find.byKey(const Key('offline_banner')), findsOneWidget);
        final buttonOffline = tester.widget<ElevatedButton>(
          find.byKey(const Key('mutation_button')),
        );
        expect(buttonOffline.onPressed, isNull);

        // Restore network connectivity
        fakeService.setConnectivity(true);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('offline_banner')), findsNothing);
        final buttonRestored = tester.widget<ElevatedButton>(
          find.byKey(const Key('mutation_button')),
        );
        expect(buttonRestored.onPressed, isNotNull);

        viewModel.dispose();
        fakeService.dispose();
      },
    );

    testWidgets(
      'T002: OfflineBanner muestra permanentemente "Modo sin conexión - Visualizando copia local" usando hasCachedData por defecto',
      (tester) async {
        final fakeService = FakeConnectivityService(initialOnline: false);
        final capabilities = AppCapabilities(connectivityService: fakeService);
        final viewModel = ConnectivityViewModel(capabilities: capabilities);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: OfflineBanner(
                viewModel: viewModel,
                // hasCachedData omitted; defaults to true
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('offline_banner')), findsOneWidget);
        expect(
          find.text('Modo sin conexión - Visualizando copia local'),
          findsOneWidget,
        );

        viewModel.dispose();
        fakeService.dispose();
      },
    );

    testWidgets(
      'T002: GlobalOfflineBanner envuelve un hijo y despliega el banner superior cuando no hay red',
      (tester) async {
        final fakeService = FakeConnectivityService(initialOnline: false);
        final capabilities = AppCapabilities(connectivityService: fakeService);
        final viewModel = ConnectivityViewModel(capabilities: capabilities);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: GlobalOfflineBanner(
                viewModel: viewModel,
                child: const Center(
                  child: Text('Contenido Principal de la App'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('offline_banner')), findsOneWidget);
        expect(
          find.text('Modo sin conexión - Visualizando copia local'),
          findsOneWidget,
        );
        expect(find.text('Contenido Principal de la App'), findsOneWidget);

        // Simulate connectivity restoration
        fakeService.setConnectivity(true);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('offline_banner')), findsNothing);
        expect(find.text('Contenido Principal de la App'), findsOneWidget);

        viewModel.dispose();
        fakeService.dispose();
      },
    );

    testWidgets(
      'T004: OfflineBanner renderiza la marca temporal de última sincronización cuando se provee lastSyncMessage',
      (tester) async {
        final fakeService = FakeConnectivityService(initialOnline: false);
        final capabilities = AppCapabilities(connectivityService: fakeService);
        final viewModel = ConnectivityViewModel(capabilities: capabilities);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: OfflineBanner(
                viewModel: viewModel,
                lastSyncMessage:
                    'Última sincronización: 18/11/2026 a las 15:30 hs',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('offline_banner')), findsOneWidget);
        expect(
          find.text('Modo sin conexión - Visualizando copia local'),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('offline_banner_last_sync')),
          findsOneWidget,
        );
        expect(
          find.text('Última sincronización: 18/11/2026 a las 15:30 hs'),
          findsOneWidget,
        );

        viewModel.dispose();
        fakeService.dispose();
      },
    );

    testWidgets(
      'E07: OfflineBanner no produce RenderFlex overflow con textScaler 2.0x en pantallas angostas',
      (tester) async {
        final fakeService = FakeConnectivityService(initialOnline: false);
        final capabilities = AppCapabilities(connectivityService: fakeService);
        final viewModel = ConnectivityViewModel(capabilities: capabilities);

        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
              child: Scaffold(
                body: SizedBox(
                  width: 300,
                  child: OfflineBanner(viewModel: viewModel),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('offline_banner')), findsOneWidget);
        expect(tester.takeException(), isNull);

        viewModel.dispose();
        fakeService.dispose();
      },
    );
  });
}
