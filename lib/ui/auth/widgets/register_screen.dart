import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../view_models/auth_view_model.dart';

/// Registration screen collecting the patient schema required by `POST /auth/register`.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({
    super.key,
    required this.viewModel,
    required this.onBackToLogin,
  });

  final AuthViewModel viewModel;
  final VoidCallback onBackToLogin;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  static const List<({String value, String label})> _genderOptions = [
    (value: 'M', label: 'Masculino (M)'),
    (value: 'F', label: 'Femenino (F)'),
    (value: 'OTHER', label: 'Otro'),
  ];

  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _dniController = TextEditingController();
  final _birthDateController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();

  DateTime? _birthDate;
  String? _selectedGender;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _dniController.dispose();
    _birthDateController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _selectBirthDate() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: DateTime(now.year, now.month, now.day - 1),
      helpText: 'Selecciona tu fecha de nacimiento',
    );
    if (selected == null) return;

    setState(() {
      _birthDate = selected;
      _birthDateController.text =
          '${selected.year.toString().padLeft(4, '0')}-${selected.month.toString().padLeft(2, '0')}-${selected.day.toString().padLeft(2, '0')}';
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final phone = _phoneController.text.trim();
    final address = _addressController.text.trim();

    final registered = await widget.viewModel.register(
      email: _emailController.text.trim(),
      password: _passwordController.text,
      dni: _dniController.text.trim(),
      firstName: _firstNameController.text.trim(),
      lastName: _lastNameController.text.trim(),
      birthDate: _birthDateController.text.trim(),
      gender: _selectedGender!,
      phone: phone.isEmpty ? null : phone,
      address: address.isEmpty ? null : address,
    );
    if (registered && mounted) widget.onBackToLogin();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) => Scaffold(
        backgroundColor: AppColors.slate50,
        appBar: AppBar(
          backgroundColor: AppColors.slate50,
          leading: IconButton(
            tooltip: 'Volver al login',
            onPressed: widget.onBackToLogin,
            icon: const Icon(Icons.arrow_back),
          ),
          title: const Text(
            'Crear cuenta',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.slate800,
            ),
          ),
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Container(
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
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Registro de paciente',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: AppColors.slate800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Completa tus datos para crear tu cuenta en Clínica Vitalis.',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.slate500,
                            ),
                          ),
                          const SizedBox(height: 20),
                          _textField(
                            fieldKey: const Key('register-first-name'),
                            controller: _firstNameController,
                            label: 'Nombre',
                            validator: (value) =>
                                value == null || value.trim().length < 2
                                ? 'Ingresa tu nombre (mínimo 2 caracteres).'
                                : null,
                          ),
                          const SizedBox(height: 16),
                          _textField(
                            fieldKey: const Key('register-last-name'),
                            controller: _lastNameController,
                            label: 'Apellido',
                            validator: (value) =>
                                value == null || value.trim().length < 2
                                ? 'Ingresa tu apellido (mínimo 2 caracteres).'
                                : null,
                          ),
                          const SizedBox(height: 16),
                          _textField(
                            fieldKey: const Key('register-dni'),
                            controller: _dniController,
                            label: 'DNI',
                            keyboardType: TextInputType.number,
                            validator: (value) {
                              final digits = (value ?? '').replaceAll(
                                RegExp(r'[^0-9]'),
                                '',
                              );
                              return RegExp(r'^\d{7,10}$').hasMatch(digits)
                                  ? null
                                  : 'Ingresa un DNI válido de 7 a 10 dígitos.';
                            },
                          ),
                          const SizedBox(height: 16),
                          _textField(
                            fieldKey: const Key('register-birth-date'),
                            controller: _birthDateController,
                            label: 'Fecha de nacimiento',
                            readOnly: true,
                            onTap: _selectBirthDate,
                            suffixIcon: const Icon(
                              Icons.calendar_month_outlined,
                            ),
                            validator: (_) => _birthDate == null
                                ? 'Selecciona tu fecha de nacimiento.'
                                : null,
                          ),
                          const SizedBox(height: 16),
                          DropdownButtonFormField<String>(
                            key: const Key('register-gender'),
                            initialValue: _selectedGender,
                            decoration: const InputDecoration(
                              labelText: 'Sexo',
                            ),
                            items: _genderOptions
                                .map(
                                  (option) => DropdownMenuItem<String>(
                                    value: option.value,
                                    child: Text(option.label),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) =>
                                setState(() => _selectedGender = value),
                            validator: (value) =>
                                value == null ? 'Selecciona tu sexo.' : null,
                          ),
                          const SizedBox(height: 16),
                          _textField(
                            fieldKey: const Key('register-email'),
                            controller: _emailController,
                            label: 'Correo electrónico',
                            keyboardType: TextInputType.emailAddress,
                            validator: (value) {
                              final email = (value ?? '').trim();
                              return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                      .hasMatch(email)
                                  ? null
                                  : 'Ingresa un correo electrónico válido.';
                            },
                          ),
                          const SizedBox(height: 16),
                          _textField(
                            fieldKey: const Key('register-password'),
                            controller: _passwordController,
                            label: 'Contraseña',
                            obscureText: _obscurePassword,
                            suffixIcon: IconButton(
                              tooltip: _obscurePassword
                                  ? 'Mostrar contraseña'
                                  : 'Ocultar contraseña',
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility
                                    : Icons.visibility_off,
                              ),
                            ),
                            validator: (value) =>
                                (value ?? '').length >= 8 ? null : 'La contraseña debe tener al menos 8 caracteres.',
                          ),
                          const SizedBox(height: 16),
                          _textField(
                            fieldKey: const Key('register-phone'),
                            controller: _phoneController,
                            label: 'Teléfono (opcional)',
                            keyboardType: TextInputType.phone,
                          ),
                          const SizedBox(height: 16),
                          _textField(
                            fieldKey: const Key('register-address'),
                            controller: _addressController,
                            label: 'Dirección (opcional)',
                          ),
                          if (widget.viewModel.errorMessage != null) ...[
                            const SizedBox(height: 16),
                            Text(
                              widget.viewModel.errorMessage!,
                              key: const Key('register-error'),
                              style: const TextStyle(color: AppColors.rose600),
                            ),
                          ],
                          const SizedBox(height: 24),
                          ElevatedButton(
                            key: const Key('register-submit'),
                            onPressed: widget.viewModel.isLoading
                                ? null
                                : _submit,
                            child: widget.viewModel.isLoading
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text('Crear cuenta'),
                          ),
                          const SizedBox(height: 12),
                          TextButton(
                            onPressed: widget.onBackToLogin,
                            child: const Text('Ya tengo una cuenta'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _textField({
    Key? fieldKey,
    required TextEditingController controller,
    required String label,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    bool obscureText = false,
    bool readOnly = false,
    VoidCallback? onTap,
    Widget? suffixIcon,
  }) {
    return TextFormField(
      key: fieldKey,
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      readOnly: readOnly,
      onTap: onTap,
      validator: validator,
      decoration: InputDecoration(labelText: label, suffixIcon: suffixIcon),
    );
  }
}
