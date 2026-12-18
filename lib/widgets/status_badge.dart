import 'package:flutter/material.dart';
import '../core/constants/app_constants.dart';

class StatusBadge extends StatelessWidget {
  final String status;
  final double fontSize;
  final EdgeInsetsGeometry padding;

  const StatusBadge({
    super.key,
    required this.status,
    this.fontSize = 11,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
  });

  @override
  Widget build(BuildContext context) {
    Color textColor;
    Color bgColor;
    String label;
    IconData? icon;

    switch (status.toLowerCase()) {
      case AppConstants.statusHadir:
        textColor = AppConstants.statusHadirText;
        bgColor = AppConstants.statusHadirBg;
        label = 'Hadir';
        icon = Icons.check_circle_outline;
        break;
      case AppConstants.statusTerlambat:
        textColor = AppConstants.statusTerlambatText;
        bgColor = AppConstants.statusTerlambatBg;
        label = 'Terlambat';
        icon = Icons.access_time;
        break;
      case AppConstants.leaveTypeIzin:
        textColor = AppConstants.statusIzinText;
        bgColor = AppConstants.statusIzinBg;
        label = 'Izin';
        icon = Icons.assignment_outlined;
        break;
      case AppConstants.leaveTypeSakit:
        textColor = AppConstants.statusSakitText;
        bgColor = AppConstants.statusSakitBg;
        label = 'Sakit';
        icon = Icons.medical_services_outlined;
        break;
      case AppConstants.leaveTypeDinasLuar:
        textColor = AppConstants.statusDinasText;
        bgColor = AppConstants.statusDinasBg;
        label = 'Dinas Luar';
        icon = Icons.flight_takeoff;
        break;
      case AppConstants.statusAlpha:
        textColor = AppConstants.statusAlphaText;
        bgColor = AppConstants.statusAlphaBg;
        label = 'Alpha';
        icon = Icons.cancel_outlined;
        break;
      case AppConstants.izinMenunggu:
        textColor = AppConstants.statusTerlambatText;
        bgColor = AppConstants.statusTerlambatBg;
        label = 'Menunggu';
        icon = Icons.hourglass_empty;
        break;
      case AppConstants.izinDisetujui:
        textColor = AppConstants.statusHadirText;
        bgColor = AppConstants.statusHadirBg;
        label = 'Disetujui';
        icon = Icons.check_circle_outline;
        break;
      case AppConstants.izinDitolak:
        textColor = AppConstants.statusAlphaText;
        bgColor = AppConstants.statusAlphaBg;
        label = 'Ditolak';
        icon = Icons.highlight_off;
        break;
      case AppConstants.statusAktif:
        textColor = AppConstants.statusHadirText;
        bgColor = AppConstants.statusHadirBg;
        label = 'Aktif';
        icon = Icons.check;
        break;
      case AppConstants.statusNonaktif:
        textColor = AppConstants.textMuted;
        bgColor = AppConstants.softChipBg;
        label = 'Nonaktif';
        icon = Icons.block;
        break;
      case 'belum_absen':
        textColor = AppConstants.textMuted;
        bgColor = AppConstants.softChipBg;
        label = 'Belum Absen';
        icon = Icons.schedule;
        break;
      default:
        textColor = AppConstants.textMuted;
        bgColor = AppConstants.softChipBg;
        label = status;
        icon = null;
    }

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: fontSize + 2, color: textColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}
