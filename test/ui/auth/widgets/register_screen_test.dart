import 'package:clinica_vitalis_app/ui/auth/view_models/auth_view_model.dart';
import 'package:clinica_vitalis_app/ui/auth/widgets/register_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';

void main() {
  group('RegisterScreen', () {
    late MockAuthRepository mockRepository;
    late AuthViewModel viewModel;

    setUp(() {
      mockRepository = MockAuthRepository();
      when(() => mockRepository.isAuthenticated).thenReturn(false);
      when(() => mockRepository.currentUser).thenReturn(null);
      viewModel = AuthViewModel(authRepository: mockRepository);
    });

    testWidgets('validates all required backend register fields', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(800, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: RegisterScreen(viewModel: viewModel, onBackToLogin: () {}),
        ),
      );

      await tester.ensureVisible(find.byKey(const Key('register-submit')));
      await tester.tap(find.byKey(const Key('register-submit')));
      await tester.pump();

      expect(
        find.text('Ingresa tu nombre (mínimo 2 caracteres).'),
        findsOneWidget,
      );
      expect(
        find.text('Ingresa tu apellido (mínimo 2 caracteres).'),
        findsOneWidget,
      );
      expect(
        find.text('Ingresa un DNI válido de 7 a 10 dígitos.'),
        findsOneWidget,
      );
      expect(find.text('Selecciona tu fecha de nacimiento.'), findsOneWidget);
      expect(find.text('Selecciona tu sexo.'), findsOneWidget);
      expect(
        find.text('Ingresa un correo electrónico válido.'),
        findsOneWidget,
      );
      expect(
        find.text('La contraseña debe tener al menos 8 caracteres.'),
        findsOneWidget,
      );
    });

    testWidgets(
      'registers patient with full schema, returns to login, and keeps session closed',
      (tester) async {
        var returnedToLogin = false;
        await tester.binding.setSurfaceSize(const Size(800, 1400));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        when(
          () => mockRepository.register(
            email: 'lucia@example.com',
            password: 'Password123!',
            dni: '40123456',
            firstName: 'Lucía',
            lastName: 'Fernández',
            birthDate: any(named: 'birthDate'),
            gender: 'F',
            phone: '2615551234',
            address: 'San Martín 456',
          ),
        ).thenAnswer((_) async => TestFixtures.authUser);

        await tester.pumpWidget(
          MaterialApp(
            home: RegisterScreen(
              viewModel: viewModel,
              onBackToLogin: () => returnedToLogin = true,
            ),
          ),
        );

        await tester.enterText(
          find.byKey(const Key('register-first-name')),
          'Lucía',
        );
        await tester.enterText(
          find.byKey(const Key('register-last-name')),
          'Fernández',
        );
        await tester.enterText(
          find.byKey(const Key('register-dni')),
          '40123456',
        );

        await tester.tap(find.byKey(const Key('register-birth-date')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('register-gender')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Femenino (F)').last);
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('register-email')),
          'lucia@example.com',
        );
        await tester.enterText(
          find.byKey(const Key('register-password')),
          'Password123!',
        );
        await tester.enterText(
          find.byKey(const Key('register-phone')),
          '2615551234',
        );
        await tester.enterText(
          find.byKey(const Key('register-address')),
          'San Martín 456',
        );

        await tester.ensureVisible(find.byKey(const Key('register-submit')));
        await tester.tap(find.byKey(const Key('register-submit')));
        await tester.pump();
        await tester.pump();

        expect(returnedToLogin, isTrue);
        expect(viewModel.isAuthenticated, isFalse);
        verify(
          () => mockRepository.register(
            email: 'lucia@example.com',
            password: 'Password123!',
            dni: '40123456',
            firstName: 'Lucía',
            lastName: 'Fernández',
            birthDate: any(named: 'birthDate'),
            gender: 'F',
            phone: '2615551234',
            address: 'San Martín 456',
          ),
        ).called(1);
      },
    );

    testWidgets('allows returning to login screen', (tester) async {
      var returnedToLogin = false;
      await tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: RegisterScreen(
            viewModel: viewModel,
            onBackToLogin: () => returnedToLogin = true,
          ),
        ),
      );

      await tester.tap(find.text('Ya tengo una cuenta'));
      expect(returnedToLogin, isTrue);
    });
  });
}
