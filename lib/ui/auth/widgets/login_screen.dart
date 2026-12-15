import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../domain/models/auth_user.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/toast_helper.dart';
import '../view_models/auth_view_model.dart';
import 'register_screen.dart';

/// Clínica Vitalis Sign-In Screen.
///
/// Protects access to the application by requiring identity verification
/// via email and password before allowing health data display.
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.viewModel,
    this.useMockApi = const bool.fromEnvironment(
      'USE_MOCK_API',
      defaultValue: false,
    ),
  });

  final AuthViewModel viewModel;
  final bool useMockApi;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _showRegister = false;
  UserRole _selectedRole = UserRole.patient;
  int _selectedPractitionerIndex = 0;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submitLogin() {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      ToastHelper.showError(
        context,
        'Por favor, ingresa tu correo electrónico y contraseña para continuar.',
      );
      return;
    }

    widget.viewModel.login(email: email, password: password);
  }

  static const List<({String name, String email, String password})>
  _demoPractitioners = [
    (
      name: 'Dr. Carlos Mendoza',
      email: 'carlos.mendoza@vitalis.com',
      password: 'Password123!',
    ),
    (
      name: 'Dra. Laura Fernández',
      email: 'laura.fernandez@vitalis.com',
      password: 'Password123!',
    ),
  ];

  void _fillDemoCredentials() {
    setState(() {
      _emailController.text = _demoEmail;
      _passwordController.text = _demoPassword;
    });
    widget.viewModel.clearError();
  }

  bool get _showDemoCredentials => kDebugMode && widget.useMockApi;

  String get _demoUserName => switch (_selectedRole) {
    UserRole.patient => 'María González',
    UserRole.administrative => 'Administrador Vitalis',
    UserRole.healthStaff => _demoPractitioners[_selectedPractitionerIndex].name,
  };

  String get _demoEmail => switch (_selectedRole) {
    UserRole.patient => 'maria.gonzalez@email.com',
    UserRole.administrative => 'admin@vitalis.com',
    UserRole.healthStaff =>
      _demoPractitioners[_selectedPractitionerIndex].email,
  };

  String get _demoPassword => switch (_selectedRole) {
    UserRole.patient => 'Password123!',
    UserRole.administrative => 'Admin1234!',
    UserRole.healthStaff =>
      _demoPractitioners[_selectedPractitionerIndex].password,
  };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        if (_showRegister) {
          return RegisterScreen(
            viewModel: widget.viewModel,
            onBackToLogin: () => setState(() => _showRegister = false),
          );
        }

        final isLoading = widget.viewModel.isLoading;
        final errorMessage = widget.viewModel.errorMessage;

        return Scaffold(
          backgroundColor: AppColors.slate50,
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24.0,
                  vertical: 20.0,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Brand logo
                      Center(
                        child: Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                AppColors.skybrand500,
                                AppColors.skybrand600,
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.skybrand600.withValues(
                                  alpha: 0.3,
                                ),
                                blurRadius: 16,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.local_hospital_rounded,
                            color: Colors.white,
                            size: 36,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Clínica Vitalis',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: AppColors.slate800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Portal de acceso a Clínica Vitalis',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: AppColors.slate500,
                        ),
                      ),
                      const SizedBox(height: 32),

                      // Form container
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: AppColors.slate200),
                          boxShadow: const [
                            BoxShadow(
                              color: AppColors.cardShadow,
                              blurRadius: 16,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                        child: FocusTraversalGroup(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'Iniciar Sesión',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.slate800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Ingresa tu correo electrónico y contraseña.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.slate500,
                                ),
                              ),
                              const SizedBox(height: 20),

                              if (errorMessage != null) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.rose50,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: AppColors.rose100,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.error_outline_rounded,
                                        color: AppColors.rose600,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          errorMessage,
                                          style: const TextStyle(
                                            color: AppColors.rose600,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),
                              ],

                              const Text(
                                'Correo electrónico',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.slate700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              TextField(
                                key: const Key('login-email-field'),
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(
                                  hintText: 'Ingresa tu correo electrónico',
                                  hintStyle: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.slate400,
                                  ),
                                  prefixIcon: const Icon(
                                    Icons.email_outlined,
                                    size: 20,
                                    color: AppColors.slate400,
                                  ),
                                  filled: true,
                                  fillColor: AppColors.slate50,
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                    horizontal: 16,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: const BorderSide(
                                      color: AppColors.slate200,
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: const BorderSide(
                                      color: AppColors.slate200,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: const BorderSide(
                                      color: AppColors.skybrand500,
                                      width: 2,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),

                              const Text(
                                'Contraseña',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.slate700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              TextField(
                                key: const Key('login-password-field'),
                                controller: _passwordController,
                                obscureText: _obscurePassword,
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) => _submitLogin(),
                                decoration: InputDecoration(
                                  hintText: 'Ingresa tu contraseña',
                                  hintStyle: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.slate400,
                                  ),
                                  prefixIcon: const Icon(
                                    Icons.lock_outline_rounded,
                                    size: 20,
                                    color: AppColors.slate400,
                                  ),
                                  suffixIcon: IconButton(
                                    icon: Icon(
                                      _obscurePassword
                                          ? Icons.visibility_off_outlined
                                          : Icons.visibility_outlined,
                                      size: 20,
                                      color: AppColors.slate400,
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        _obscurePassword = !_obscurePassword;
                                      });
                                    },
                                  ),
                                  filled: true,
                                  fillColor: AppColors.slate50,
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                    horizontal: 16,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: const BorderSide(
                                      color: AppColors.slate200,
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: const BorderSide(
                                      color: AppColors.slate200,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: const BorderSide(
                                      color: AppColors.skybrand500,
                                      width: 2,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 24),

                              ElevatedButton(
                                onPressed: isLoading ? null : _submitLogin,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.skybrand600,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 15,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  elevation: 0,
                                ),
                                child: isLoading
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                                Colors.white,
                                              ),
                                        ),
                                      )
                                    : const Text(
                                        'Ingresar al Portal',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                              ),
                              TextButton(
                                onPressed: () {
                                  widget.viewModel.clearError();
                                  setState(() => _showRegister = true);
                                },
                                child: const Text('Crear una cuenta'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_showDemoCredentials) ...[
                        const SizedBox(height: 20),

                        // Demo credentials card (only visible in debug mode with USE_MOCK_API=true)
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.skybrand50.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: AppColors.skybrand100),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.vpn_key_outlined,
                                    size: 18,
                                    color: AppColors.skybrand700,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Acceso demo: $_demoUserName',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.skybrand800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              _RoleAccessSelector(
                                selectedRole: _selectedRole,
                                onSelected: (role) {
                                  setState(() => _selectedRole = role);
                                  widget.viewModel.clearError();
                                },
                              ),
                              if (_selectedRole == UserRole.healthStaff) ...[
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: List.generate(
                                    _demoPractitioners.length,
                                    (index) => ChoiceChip(
                                      label: Text(
                                        _demoPractitioners[index].name,
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                      selected:
                                          _selectedPractitionerIndex == index,
                                      onSelected: (_) {
                                        setState(() {
                                          _selectedPractitionerIndex = index;
                                        });
                                      },
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 8),
                              Text(
                                'Correo: $_demoEmail\nContraseña: $_demoPassword',
                                style: const TextStyle(
                                  fontSize: 11,
                                  height: 1.5,
                                  color: AppColors.slate600,
                                ),
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: _fillDemoCredentials,
                                  icon: const Icon(
                                    Icons.person_pin_circle_outlined,
                                    size: 16,
                                  ),
                                  label: const Text(
                                    'Completar acceso demo',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.skybrand700,
                                    backgroundColor: Colors.white,
                                    side: const BorderSide(
                                      color: AppColors.skybrand200,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RoleAccessSelector extends StatelessWidget {
  const _RoleAccessSelector({
    required this.selectedRole,
    required this.onSelected,
  });

  final UserRole selectedRole;
  final ValueChanged<UserRole> onSelected;

  @override
  Widget build(BuildContext context) {
    const roles = [
      (UserRole.patient, 'Paciente', Icons.person_outline_rounded),
      (
        UserRole.administrative,
        'Administración',
        Icons.assignment_ind_outlined,
      ),
      (UserRole.healthStaff, 'Salud', Icons.medical_services_outlined),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final role in roles)
          ChoiceChip(
            label: Text(role.$2),
            avatar: Icon(role.$3, size: 18),
            selected: selectedRole == role.$1,
            onSelected: (_) => onSelected(role.$1),
          ),
      ],
    );
  }
}
