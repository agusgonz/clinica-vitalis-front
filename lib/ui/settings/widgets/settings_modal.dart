import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/toast_helper.dart';
import '../../core/widgets/modal_escape_wrapper.dart';
import '../../core/widgets/modal_sheet_header.dart';
import '../view_models/settings_view_model.dart';

/// Account settings and patient profile modal.
class SettingsModal extends StatelessWidget {
  /// Creates the modal connected to the ViewModel and optional global sign-out callback.
  const SettingsModal({super.key, required this.viewModel, this.onLogout});

  /// ViewModel exposing reactive patient data and session commands.
  final SettingsViewModel viewModel;
  final VoidCallback? onLogout;

  /// Fraction of screen height occupied by the modal.
  static const modalHeightFactor = 0.88;

  /// Maximum container width on large or desktop screens.
  static const maxModalWidth = 600.0;

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;

    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        return ModalEscapeWrapper(
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: maxModalWidth),
              child: Container(
                height: screenHeight * modalHeightFactor,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(32),
                    topRight: Radius.circular(32),
                  ),
                ),
                child: Column(
                  children: [
                    ModalSheetHeader(
                      title: 'Configuración de Cuenta',
                      icon: Icons.settings_outlined,
                      iconBgColor: AppColors.slate100,
                      iconColor: AppColors.slate700,
                      onClose: () => Navigator.pop(context),
                    ),
                    Expanded(
                      child: ListView(
                        children: [
                          PatientProfileCard(
                            name: viewModel.displayName,
                            dni: viewModel.displayDni,
                            phone: viewModel.displayPhone,
                            email: viewModel.displayEmail,
                            plan: viewModel.displayPlan,
                            photoUrl: viewModel.displayPhotoUrl,
                          ),
                          const SizedBox(height: 20),
                          const Text(
                            'AJUSTES GENERALES',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: AppColors.slate400,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(height: 8),
                          _SettingOptionTile(
                            icon: Icons.person_outline_rounded,
                            title: 'Editar Datos Personales',
                            onTap: () => _showEditProfileDialog(context),
                          ),
                          _SettingOptionTile(
                            icon: Icons.notifications_none_rounded,
                            title: 'Notificaciones y Alertas',
                            onTap: () async {
                              final granted = await viewModel
                                  .requestNotificationPermissions();
                              if (!context.mounted) return;
                              if (granted) {
                                ToastHelper.showSuccess(
                                  context,
                                  'Permisos de notificación concedidos con éxito.',
                                );
                              } else {
                                ToastHelper.showWarning(
                                  context,
                                  'Permisos denegados. Los avisos y turnos estarán disponibles dentro de la app.',
                                );
                              }
                            },
                          ),
                          const SizedBox(height: 20),
                          OutlinedButton.icon(
                            onPressed: () async {
                              await viewModel.logout();
                              if (!context.mounted) return;
                              ToastHelper.showWarning(
                                context,
                                'Sesión cerrada correctamente. Redirigiendo...',
                              );
                              Navigator.pop(context);
                              onLogout?.call();
                            },
                            icon: const Icon(
                              Icons.logout_rounded,
                              color: AppColors.rose600,
                              size: 18,
                            ),
                            label: const Text(
                              'Cerrar Sesión',
                              style: TextStyle(
                                color: AppColors.rose600,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: AppColors.rose50,
                              side: const BorderSide(color: AppColors.rose100),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showEditProfileDialog(BuildContext context) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _EditProfileDialog(viewModel: viewModel),
    );

    if (!context.mounted || saved == null) return;
    if (saved) {
      ToastHelper.showSuccess(context, 'Datos personales actualizados.');
    } else {
      ToastHelper.showError(
        context,
        viewModel.errorMessage ?? 'No se pudieron actualizar los datos.',
      );
    }
  }
}

class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog({required this.viewModel});

  final SettingsViewModel viewModel;

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _emailController;
  late final TextEditingController _addressController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.viewModel.displayName);
    _phoneController = TextEditingController(
      text: widget.viewModel.displayPhone,
    );
    _emailController = TextEditingController(
      text: widget.viewModel.displayEmail,
    );
    _addressController = TextEditingController(
      text: widget.viewModel.displayAddress,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Editar Datos Personales',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Nombre y Apellido',
                ),
                validator: (value) => (value == null || value.trim().isEmpty)
                    ? 'Ingrese su nombre completo'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _phoneController,
                decoration: const InputDecoration(labelText: 'Teléfono'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _emailController,
                decoration: const InputDecoration(
                  labelText: 'Correo electrónico',
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _addressController,
                decoration: const InputDecoration(labelText: 'Domicilio'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () async {
            if (!(_formKey.currentState?.validate() ?? false)) return;
            final ok = await widget.viewModel.updateProfile(
              name: _nameController.text.trim(),
              phone: _phoneController.text.trim(),
              email: _emailController.text.trim(),
              address: _addressController.text.trim(),
            );
            if (context.mounted) {
              Navigator.pop(context, ok);
            }
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

/// Card rendering the main patient profile details.
class PatientProfileCard extends StatelessWidget {
  /// Creates an immutable [PatientProfileCard] instance.
  const PatientProfileCard({
    super.key,
    required this.name,
    required this.dni,
    required this.phone,
    required this.email,
    required this.plan,
    required this.photoUrl,
  });

  /// Patient's full name.
  final String name;

  /// Patient's National Identity Document (DNI).
  final String dni;

  /// Patient's contact phone number.
  final String phone;

  /// Patient's email address.
  final String email;

  /// Patient's medical plan or coverage.
  final String plan;

  /// Patient's profile photo URL.
  final String photoUrl;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.skybrand50.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.skybrand100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.skybrand100,
                  border: Border.all(color: Colors.white, width: 2),
                  image: photoUrl.trim().isNotEmpty
                      ? DecorationImage(
                          image: NetworkImage(photoUrl),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: photoUrl.trim().isEmpty
                    ? const Icon(
                        Icons.person,
                        color: AppColors.skybrand600,
                        size: 24,
                      )
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppColors.slate800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      email,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.slate500,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.skybrand100,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'Paciente Verificado',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: AppColors.skybrand700,
                            ),
                          ),
                        ),
                        if (plan.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.slate100,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              plan,
                              style: const TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                color: AppColors.slate700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppColors.skybrand100),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _ProfileInfoItem(
                  icon: Icons.badge_outlined,
                  label: 'DNI',
                  value: dni,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ProfileInfoItem(
                  icon: Icons.phone_outlined,
                  label: 'Teléfono',
                  value: phone,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProfileInfoItem extends StatelessWidget {
  const _ProfileInfoItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: AppColors.skybrand600),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  color: AppColors.slate400,
                ),
              ),
              Text(
                value,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.slate700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SettingOptionTile extends StatelessWidget {
  const _SettingOptionTile({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: ListTile(
        onTap: onTap,
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        leading: Icon(icon, color: AppColors.skybrand500, size: 20),
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.slate700,
          ),
        ),
        trailing: const Icon(
          Icons.chevron_right_rounded,
          color: AppColors.slate400,
          size: 18,
        ),
      ),
    );
  }
}
