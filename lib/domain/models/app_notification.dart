enum NotificationType { appointmentReminder, resultAvailable, general }

class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.date,
    required this.isRead,
    this.type = NotificationType.general,
  });

  final String id;
  final String title;
  final String message;
  final String date;
  final bool isRead;
  final NotificationType type;
}
