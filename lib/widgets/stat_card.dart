import 'package:flutter/material.dart';
import '../core/constants/app_constants.dart';

class StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final Color? backgroundColor;
  final VoidCallback? onTap;

  const StatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.backgroundColor,
    this.onTap,
  });

  Color _accessibleTextColor(Color base) {
    if (base == AppConstants.statusHadirColor) return AppConstants.statusHadirText;
    if (base == AppConstants.statusTerlambatColor) return AppConstants.statusTerlambatText;
    if (base == AppConstants.statusIzinColor) return AppConstants.statusIzinText;
    if (base == AppConstants.statusAlphaColor) return AppConstants.statusAlphaText;
    return base;
  }

  @override
  Widget build(BuildContext context) {
    final valueColor = _accessibleTextColor(color);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppConstants.radius16),
      child: Container(
        padding: const EdgeInsets.all(AppConstants.space16),
        decoration: BoxDecoration(
          color: AppConstants.surface,
          borderRadius: BorderRadius.circular(AppConstants.radius16),
          border: Border.all(color: AppConstants.border, width: 1),
          boxShadow: AppConstants.cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: backgroundColor ?? color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppConstants.radius12),
                  ),
                  child: Icon(icon, color: valueColor, size: 20),
                ),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: valueColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppConstants.space12),
            Text(
              title,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppConstants.textMuted,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
