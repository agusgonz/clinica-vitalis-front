import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Standardized modal bottom-sheet header shared across patient and admin views.
class ModalSheetHeader extends StatelessWidget {
  const ModalSheetHeader({
    super.key,
    required this.title,
    required this.icon,
    required this.onClose,
    this.subtitle,
    this.iconBgColor = AppColors.skybrand100,
    this.iconColor = AppColors.skybrand600,
    this.actions = const <Widget>[],
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final Color iconBgColor;
  final Color iconColor;
  final List<Widget> actions;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: iconBgColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, color: iconColor, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.slate800,
                          ),
                        ),
                        if (subtitle != null && subtitle!.isNotEmpty)
                          Text(
                            subtitle!,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.slate500,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (actions.isNotEmpty) ...[const SizedBox(width: 8), ...actions],
            IconButton(
              tooltip: 'Cerrar',
              onPressed: onClose,
              icon: const Icon(
                Icons.close,
                color: AppColors.slate500,
                size: 20,
              ),
            ),
          ],
        ),
        const Divider(color: AppColors.slate100),
      ],
    );
  }
}
