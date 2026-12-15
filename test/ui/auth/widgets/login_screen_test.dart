import 'package:clinica_vitalis_app/data/network/exceptions/api_exception.dart';
import 'package:clinica_vitalis_app/domain/models/auth_user.dart';
import 'package:clinica_vitalis_app/ui/auth/view_models/auth_view_model.dart';
import 'package:clinica_vitalis_app/ui/auth/widgets/login_screen.dart';
import 'package:clinica_vitalis_app/ui/auth/widgets/register_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';

void main() {
  group('LoginScreen', () {
    late MockAuthRepository mockRepository;
    late AuthViewModel viewModel;

    setUp(() {
      mockRepository = MockAuthRepository();
      when(() => mockRepository.isAuthenticated).thenReturn(false);
      when(() => mockRepository.currentUser).thenReturn(null);
      viewModel = AuthViewModel(authRepository: mockRepository);
    });

    Widget createWidgetUnderTest({bool useMockApi = false}) {
      return MaterialApp(
        home: LoginScreen(viewModel: viewModel, useMockApi: useMockApi),
      );
    }

    testWidgets(
      'oculta la tarjeta de credenciales demo cuando useMockApi es false',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1200));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(home: LoginScreen(viewModel: viewModel)),
        );

        expect(find.text('Iniciar Sesión'), findsOneWidget);
        expect(find.text('Paciente'), findsNothing);
        expect(find.text('Administración'), findsNothing);
        expect(find.text('Salud'), findsNothing);
        expect(find.textContaining('Acceso demo:'), findsNothing);
        expect(find.text('Completar acceso demo'), findsNothing);
        expect(find.textContaining('Password123!'), findsNothing);
      },
    );

    testWidgets(
      'renderiza la marca, campos de correo electrónico, contraseña y tarjeta de demo de María cuando useMockApi es true',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1200));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(createWidgetUnderTest(useMockApi: true));

        expect(find.text('Clínica Vitalis'), findsOneWidget);
        expect(find.text('Portal de acceso a Clínica Vitalis'), findsOneWidget);
        expect(find.text('Iniciar Sesión'), findsOneWidget);
        expect(find.text('Correo electrónico'), findsOneWidget);
        expect(find.text('Contraseña'), findsOneWidget);
        expect(find.text('Ingresar al Portal'), findsOneWidget);

        expect(find.text('Acceso demo: María González'), findsOneWidget);
        expect(
          find.textContaining('maria.gonzalez@email.com'),
          findsAtLeastNWidgets(1),
        );
      },
    );

    testWidgets('demo quick-fill button populates email and password fields', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(createWidgetUnderTest(useMockApi: true));

      final quickFillButton = find.text('Completar acceso demo');
      await tester.ensureVisible(quickFillButton);
      await tester.tap(quickFillButton);
      await tester.pump();

      expect(find.text('maria.gonzalez@email.com'), findsAtLeastNWidgets(1));
      expect(find.text('Password123!'), findsOneWidget);
    });

    testWidgets('shows SnackBar warning when submitting empty fields', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(createWidgetUnderTest());

      final submitButton = find.text('Ingresar al Portal');
      await tester.ensureVisible(submitButton);
      await tester.tap(submitButton);
      await tester.pump();

      expect(
        find.text(
          'Por favor, ingresa tu correo electrónico y contraseña para continuar.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('submits email and password to ViewModel on tap', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      when(
        () => mockRepository.login(
          email: 'maria.gonzalez@email.com',
          password: 'Password123!',
        ),
      ).thenAnswer((_) async => TestFixtures.authUser);

      await tester.pumpWidget(createWidgetUnderTest(useMockApi: true));

      final quickFillButton = find.text('Completar acceso demo');
      await tester.ensureVisible(quickFillButton);
      await tester.tap(quickFillButton);
      await tester.pump();

      await tester.tap(find.text('Ingresar al Portal'));
      await tester.pump();

      verify(
        () => mockRepository.login(
          email: 'maria.gonzalez@email.com',
          password: 'Password123!',
        ),
      ).called(1);
    });

    testWidgets(
      'permite autenticar cualquier cuenta sin selector de rol y completa las credenciales demo correspondientes',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1200));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        when(
          () => mockRepository.login(
            email: 'admin@vitalis.com',
            password: 'Admin1234!',
          ),
        ).thenAnswer(
          (_) async => const AuthUser(
            id: 'adm_001',
            dni: '',
            name: '',
            email: 'admin@vitalis.com',
            role: UserRole.administrative,
          ),
        );

        await tester.pumpWidget(createWidgetUnderTest(useMockApi: true));
        await tester.ensureVisible(find.text('Administración'));
        await tester.tap(find.text('Administración'));
        await tester.pump();

        final fillButton = find.text('Completar acceso demo');
        await tester.ensureVisible(fillButton);
        await tester.tap(fillButton);
        await tester.pump();

        expect(
          tester
              .widget<TextField>(find.byType(TextField).first)
              .controller!
              .text,
          'admin@vitalis.com',
        );
        expect(
          tester
              .widget<TextField>(find.byType(TextField).last)
              .controller!
              .text,
          'Admin1234!',
        );

        await tester.ensureVisible(find.text('Ingresar al Portal'));
        await tester.tap(find.text('Ingresar al Portal'));
        await tester.pump();

        verify(
          () => mockRepository.login(
            email: 'admin@vitalis.com',
            password: 'Admin1234!',
          ),
        ).called(1);
      },
    );

    testWidgets(
      'permite elegir entre los dos profesionales del seed al seleccionar Personal de Salud',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1200));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(createWidgetUnderTest(useMockApi: true));
        await tester.tap(find.text('Salud'));
        await tester.pump();

        final fillButton = find.text('Completar acceso demo');
        await tester.ensureVisible(fillButton);
        await tester.tap(fillButton);
        await tester.pump();

        expect(
          tester
              .widget<TextField>(find.byType(TextField).first)
              .controller!
              .text,
          'carlos.mendoza@vitalis.com',
        );
        expect(
          tester
              .widget<TextField>(find.byType(TextField).last)
              .controller!
              .text,
          'Password123!',
        );

        await tester.tap(find.text('Dra. Laura Fernández'));
        await tester.pump();
        await tester.tap(fillButton);
        await tester.pump();

        expect(
          tester
              .widget<TextField>(find.byType(TextField).first)
              .controller!
              .text,
          'laura.fernandez@vitalis.com',
        );
        expect(
          tester
              .widget<TextField>(find.byType(TextField).last)
              .controller!
              .text,
          'Password123!',
        );
      },
    );

    testWidgets('renders error banner when login fails', (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      when(
        () => mockRepository.login(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenThrow(
        const AuthException(
          'Correo o contraseña incorrectos.',
          code: 'INVALID_CREDENTIALS',
        ),
      );

      await tester.pumpWidget(createWidgetUnderTest());

      await tester.enterText(
        find.byKey(const Key('login-email-field')),
        'usuario@vitalis.com',
      );
      await tester.enterText(
        find.byKey(const Key('login-password-field')),
        'pass',
      );
      await tester.tap(find.text('Ingresar al Portal'));
      await tester.pump();

      expect(find.text('Correo o contraseña incorrectos.'), findsOneWidget);
    });

    testWidgets('navigates to RegisterScreen and back to LoginScreen', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(createWidgetUnderTest());
      final registerLink = find.text('Crear una cuenta');
      await tester.ensureVisible(registerLink);
      await tester.tap(registerLink);
      await tester.pumpAndSettle();

      expect(find.byType(RegisterScreen), findsOneWidget);
      expect(find.text('Registro de paciente'), findsOneWidget);

      await tester.tap(find.text('Ya tengo una cuenta'));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(RegisterScreen), findsNothing);
    });
  });
}
