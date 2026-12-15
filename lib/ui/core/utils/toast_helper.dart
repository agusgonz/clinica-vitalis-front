import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Centralized helper for feedback notifications and toasts in Clínica Vitalis.
class ToastHelper {
  const ToastHelper._();

  static void showSuccess(BuildContext context, String message) {
    _showToast(
      context,
      message,
      bgColor: AppColors.emerald600,
      iconData: Icons.check_circle_outline,
    );
  }

  static void showError(BuildContext context, String message) {
    _showToast(
      context,
      message,
      bgColor: AppColors.rose600,
      iconData: Icons.error_outline_rounded,
    );
  }

  static void showWarning(BuildContext context, String message) {
    _showToast(
      context,
      message,
      bgColor: AppColors.amber600,
      iconData: Icons.warning_amber_rounded,
    );
  }

  static void showInfo(BuildContext context, String message) {
    _showToast(
      context,
      message,
      bgColor: AppColors.skybrand600,
      iconData: Icons.info_outline,
    );
  }

  static void _showToast(
    BuildContext context,
    String message, {
    required Color bgColor,
    required IconData iconData,
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        duration: const Duration(seconds: 3),
        content: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Icon(iconData, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Convenience function for displaying toasts with legacy syntax.
void showAppToast(
  BuildContext context,
  String message, {
  String type = 'info',
}) {
  switch (type) {
    case 'success':
      ToastHelper.showSuccess(context, message);
      break;
    case 'warning':
      ToastHelper.showWarning(context, message);
      break;
    case 'danger':
    case 'error':
      ToastHelper.showError(context, message);
      break;
    case 'info':
    default:
      ToastHelper.showInfo(context, message);
      break;
  }
}
