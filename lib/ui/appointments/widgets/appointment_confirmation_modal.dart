import 'package:flutter/material.dart';

import '../../core/enums/loading_status.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/toast_helper.dart';
import '../../core/widgets/modal_escape_wrapper.dart';
import '../view_models/appointment_view_model.dart';

class AppointmentConfirmationModal extends StatelessWidget {
  const AppointmentConfirmationModal({
    super.key,
    required this.viewModel,
    this.office = 'Consultorio 204',
    this.branch = 'Sede Central Belgrano',
    this.patientName,
    this.patientId,
    this.canPerformMutations = true,
  });

  final AppointmentViewModel viewModel;
  final String office;
  final String branch;
  final String? patientName;
  final String? patientId;
  final bool canPerformMutations;

  static Future<bool?> show(
    BuildContext context, {
    required AppointmentViewModel viewModel,
    String office = 'Consultorio 204',
    String branch = 'Sede Central Belgrano',
    String? patientName,
    String? patientId,
    bool canPerformMutations = true,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AppointmentConfirmationModal(
        viewModel: viewModel,
        office: office,
        branch: branch,
        patientName: patientName,
        patientId: patientId,
        canPerformMutations: canPerformMutations,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final doctor = viewModel.selectedDoctor;
        final specialty =
            viewModel.selectedSpecialty ??
            doctor?.specialty ??
            'Medicina General';
        final date = viewModel.formattedSelectedDate;
        final time = viewModel.selectedTime;
        final isBooking = viewModel.bookingStatus == LoadingStatus.loading;
        final effectiveOffice = viewModel.selectedSlot?.office ?? office;

        return ModalEscapeWrapper(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(32),
                topRight: Radius.circular(32),
              ),
            ),
            child: SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.slate200,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.skybrand50,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.assignment_turned_in_rounded,
                          color: AppColors.skybrand600,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Resumen de Turno',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.slate800,
                            ),
                          ),
                          Text(
                            'Revisá los detalles antes de agendar',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.slate500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.slate50,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.slate200),
                    ),
                    child: Column(
                      children: [
                        if (patientName != null) ...[
                          _SummaryRow(
                            icon: Icons.person_outline_rounded,
                            label: 'Paciente',
                            value: patientName!,
                          ),
                          const Divider(height: 20, color: AppColors.slate200),
                        ],
                        _SummaryRow(
                          icon: Icons.person_rounded,
                          label: 'Profesional',
                          value: doctor?.name ?? 'No especificado',
                          badge: doctor?.medicalLicense.isNotEmpty == true
                              ? doctor!.medicalLicense
                              : null,
                        ),
                        const Divider(height: 20, color: AppColors.slate200),
                        _SummaryRow(
                          icon: Icons.medical_services_outlined,
                          label: 'Especialidad',
                          value: specialty,
                        ),
                        const Divider(height: 20, color: AppColors.slate200),
                        _SummaryRow(
                          icon: Icons.calendar_today_rounded,
                          label: 'Fecha',
                          value: date,
                        ),
                        const Divider(height: 20, color: AppColors.slate200),
                        _SummaryRow(
                          icon: Icons.access_time_rounded,
                          label: 'Horario',
                          value: time,
                        ),
                        const Divider(height: 20, color: AppColors.slate200),
                        _SummaryRow(
                          icon: Icons.apartment_rounded,
                          label: 'Ubicación',
                          value: '$effectiveOffice - $branch',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: isBooking
                              ? null
                              : () => Navigator.pop(context, false),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            side: const BorderSide(color: AppColors.slate200),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            'Modificar',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppColors.slate600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: (!canPerformMutations || isBooking)
                              ? null
                              : () async {
                                  final success = await viewModel
                                      .confirmAppointment(patientId: patientId);
                                  if (success) {
                                    await viewModel
                                        .requestReminderPermissionIfNeeded();
                                  }
                                  if (context.mounted) {
                                    if (!success) {
                                      ToastHelper.showError(
                                        context,
                                        viewModel.bookingErrorMessage ?? 'No se pudo agendar el turno. Por favor verifica la disponibilidad.',
                                      );
                                    }
                                    Navigator.pop(context, success);
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.skybrand600,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: isBooking
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white,
                                    ),
                                  ),
                                )
                              : const Text(
                                  'Confirmar Reserva',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.icon,
    required this.label,
    required this.value,
    this.badge,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppColors.skybrand600),
        const SizedBox(width: 10),
        SizedBox(
          width: 90,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.slate500,
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppColors.slate800,
                ),
              ),
              if (badge != null) ...[
                const SizedBox(height: 2),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.skybrand100,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    badge!,
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: AppColors.skybrand600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
