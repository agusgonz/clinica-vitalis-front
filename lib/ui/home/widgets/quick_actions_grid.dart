import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

class QuickActionsGrid extends StatelessWidget {
  final VoidCallback onBookAppointment;
  final VoidCallback onViewAppointments;
  final VoidCallback onMedicalHistory;
  final VoidCallback onSettings;
  final int activeAppointmentsCount;

  const QuickActionsGrid({
    super.key,
    required this.onBookAppointment,
    required this.onViewAppointments,
    required this.onMedicalHistory,
    required this.onSettings,
    this.activeAppointmentsCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            '¿QUÉ DESEAS REALIZAR?',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: AppColors.slate600,
              letterSpacing: 0.8,
            ),
          ),
        ),
        const SizedBox(height: 12),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.15,
          children: [
            QuickActionCard(
              title: 'Pedir Turno',
              subtitle: 'Reserva online en 3 pasos',
              icon: Icons.calendar_month_rounded,
              cardBgColor: AppColors.skybrand100,
              borderColor: AppColors.skybrand200,
              iconBgColor: Colors.white,
              iconColor: AppColors.skybrand700,
              onTap: onBookAppointment,
            ),
            QuickActionCard(
              title: 'Ver Tus Turnos',
              subtitle: 'Consulta e historial',
              icon: Icons.event_available_rounded,
              cardBgColor: AppColors.emerald100,
              borderColor: AppColors.emerald500.withAlpha(50),
              iconBgColor: Colors.white,
              iconColor: AppColors.emerald600,
              badgeText: activeAppointmentsCount > 0
                  ? (activeAppointmentsCount == 1
                        ? '1 Activo'
                        : '$activeAppointmentsCount Activos')
                  : null,
              onTap: onViewAppointments,
            ),
            QuickActionCard(
              title: 'Historia Clínica',
              subtitle: 'Consultas, diagnósticos e indicaciones',
              icon: Icons.description_outlined,
              cardBgColor: AppColors.skybrand50,
              borderColor: AppColors.skybrand200,
              iconBgColor: Colors.white,
              iconColor: AppColors.skybrand600,
              onTap: onMedicalHistory,
            ),
            QuickActionCard(
              title: 'Configuración',
              subtitle: 'Perfil y cerrar sesión',
              icon: Icons.settings_outlined,
              cardBgColor: AppColors.slate100,
              borderColor: AppColors.slate200,
              iconBgColor: Colors.white,
              iconColor: AppColors.slate600,
              onTap: onSettings,
            ),
          ],
        ),
      ],
    );
  }
}

class QuickActionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color cardBgColor;
  final Color borderColor;
  final Color iconBgColor;
  final Color iconColor;
  final VoidCallback onTap;
  final String? badgeText;

  const QuickActionCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.cardBgColor,
    required this.borderColor,
    required this.iconBgColor,
    required this.iconColor,
    required this.onTap,
    this.badgeText,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: cardBgColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        mouseCursor: SystemMouseCursors.click,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: iconBgColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: iconColor, size: 22),
                  ),
                  if (badgeText != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        badgeText!,
                        style: TextStyle(
                          color: iconColor,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppColors.slate800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.slate600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
