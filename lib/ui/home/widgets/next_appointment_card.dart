import 'package:flutter/material.dart';

import '../../../core/time/clock.dart';
import '../../../domain/models/appointment.dart';
import '../../core/theme/app_colors.dart';

class NextAppointmentCard extends StatelessWidget {
  final Appointment? appointment;
  final VoidCallback onViewDetails;
  final VoidCallback onCancelAppointment;
  final bool isCancelling;
  final bool canPerformMutations;
  final Clock clock;

  const NextAppointmentCard({
    super.key,
    required this.appointment,
    required this.onViewDetails,
    required this.onCancelAppointment,
    this.isCancelling = false,
    this.canPerformMutations = true,
    this.clock = Clock.system,
  });

  String _resolveDateBadge(Appointment current) {
    final parsed = current.scheduledDateTime;
    if (parsed != null) {
      final today = DateUtils.dateOnly(clock.now());
      final apptDay = DateUtils.dateOnly(parsed);
      if (apptDay == today) return 'Hoy';
      if (apptDay == today.add(const Duration(days: 1))) return 'Mañana';
      final day = parsed.day.toString().padLeft(2, '0');
      final month = parsed.month.toString().padLeft(2, '0');
      return '$day/$month/${parsed.year}';
    }
    final rawDate = current.dateTime.contains('-')
        ? current.dateTime.split('-').first.trim()
        : current.dateTime.trim();
    return rawDate.isNotEmpty ? rawDate : 'Próximo';
  }

  String _resolveTimeLabel(Appointment current) {
    if (current.dateTime.contains('-')) {
      return current.dateTime.split('-').last.trim();
    }
    final parsed = current.scheduledDateTime;
    if (parsed != null) {
      final hour = parsed.hour.toString().padLeft(2, '0');
      final minute = parsed.minute.toString().padLeft(2, '0');
      return '$hour:$minute hs';
    }
    return '';
  }

  String _resolveDateLabel(Appointment current) {
    if (current.dateTime.contains('-')) {
      return current.dateTime.split('-').first.trim();
    }
    final parsed = current.scheduledDateTime;
    if (parsed != null) {
      final day = parsed.day.toString().padLeft(2, '0');
      final month = parsed.month.toString().padLeft(2, '0');
      return '$day/$month/${parsed.year}';
    }
    return current.dateTime;
  }

  @override
  Widget build(BuildContext context) {
    final current = appointment;
    if (current == null ||
        !current.isUpcoming ||
        current.status != AppointmentStatus.booked) {
      return const SizedBox.shrink();
    }

    final doctor = current.doctor;
    final dateBadge = _resolveDateBadge(current);
    final timeLabel = _resolveTimeLabel(current);
    final dateLabel = _resolveDateLabel(current);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.emerald50,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.emerald100),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: AppColors.emerald500,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Text(
                      'Próximo Turno Confirmado',
                      style: TextStyle(
                        color: AppColors.emerald600,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.skybrand50,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    dateBadge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.skybrand700,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.skybrand50.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.skybrand100),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    doctor.photoUrl,
                    width: 48,
                    height: 48,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      width: 48,
                      height: 48,
                      color: AppColors.slate200,
                      child: const Icon(
                        Icons.person,
                        color: AppColors.slate400,
                        size: 24,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              doctor.name,
                              style: const TextStyle(
                                color: AppColors.slate800,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (doctor.medicalLicense.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.skybrand100,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                doctor.medicalLicense,
                                style: const TextStyle(
                                  fontSize: 8,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.skybrand700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      Text(
                        doctor.specialty,
                        style: const TextStyle(
                          color: AppColors.skybrand600,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_rounded,
                            size: 12,
                            color: AppColors.slate400,
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              '${doctor.branch} - ${appointment!.office}',
                              style: const TextStyle(
                                color: AppColors.slate500,
                                fontSize: 10,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.only(left: 10),
                  decoration: const BoxDecoration(
                    border: Border(
                      left: BorderSide(color: AppColors.skybrand200),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (timeLabel.isNotEmpty)
                        Text(
                          timeLabel,
                          style: const TextStyle(
                            color: AppColors.skybrand800,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      Text(
                        dateLabel,
                        style: const TextStyle(
                          color: AppColors.slate500,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                TextButton.icon(
                  onPressed: onViewDetails,
                  icon: const Icon(
                    Icons.info_outline_rounded,
                    size: 14,
                    color: AppColors.skybrand600,
                  ),
                  label: const Text(
                    'Ver detalles del turno',
                    style: TextStyle(
                      color: AppColors.skybrand600,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                ),
                OutlinedButton.icon(
                  onPressed: (isCancelling || !canPerformMutations)
                      ? null
                      : onCancelAppointment,
                  icon: const Icon(
                    Icons.cancel_outlined,
                    size: 14,
                    color: AppColors.rose600,
                  ),
                  label: const Text(
                    'Cancelar Turno',
                    style: TextStyle(
                      color: AppColors.rose600,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.rose100),
                    backgroundColor: AppColors.rose50,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
