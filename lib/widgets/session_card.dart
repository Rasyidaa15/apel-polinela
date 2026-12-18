import 'package:flutter/material.dart';
import '../core/constants/app_constants.dart';
import '../core/utils/attendance_utils.dart';
import '../core/utils/datetime_utils.dart';
import '../models/apel_sesi_model.dart';
import 'status_badge.dart';

class SessionCard extends StatelessWidget {
  final ApelSesiModel session;
  final Widget? actionButton;

  const SessionCard({
    super.key,
    required this.session,
    this.actionButton,
  });

  @override
  Widget build(BuildContext context) {
    final state = AttendanceUtils.getSessionState(session);

    return Container(
      decoration: BoxDecoration(
        color: AppConstants.surface,
        borderRadius: BorderRadius.circular(AppConstants.radius16),
        border: Border.all(color: AppConstants.border),
        boxShadow: AppConstants.cardShadow,
      ),
      padding: const EdgeInsets.all(AppConstants.space16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Location name & status badge
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppConstants.primaryLight,
                  borderRadius: BorderRadius.circular(AppConstants.radius12),
                ),
                child: const Icon(
                  Icons.campaign_outlined,
                  color: AppConstants.primary,
                  size: 24,
                ),
              ),
              const SizedBox(width: AppConstants.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.namaLokasi.isNotEmpty
                          ? session.namaLokasi
                          : 'Apel Pagi Polinela',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppConstants.textDark,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      DateTimeUtils.formatTimestampDate(session.tanggal),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppConstants.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              _buildStateChip(state),
            ],
          ),

          const SizedBox(height: AppConstants.space16),
          const Divider(height: 1),
          const SizedBox(height: AppConstants.space16),

          // 3 Session Times
          Row(
            children: [
              _buildTimeItem(
                label: 'Buka',
                time: DateTimeUtils.formatTimestampTimeShort(session.jamBuka),
                color: AppConstants.primary,
                icon: Icons.login,
              ),
              _buildVerticalDivider(),
              _buildTimeItem(
                label: 'Batas Hadir',
                time: DateTimeUtils.formatTimestampTimeShort(
                    session.batasTepatWaktu),
                color: AppConstants.statusTerlambatText,
                icon: Icons.timer_outlined,
              ),
              _buildVerticalDivider(),
              _buildTimeItem(
                label: 'Tutup',
                time: DateTimeUtils.formatTimestampTimeShort(session.jamTutup),
                color: AppConstants.statusAlphaText,
                icon: Icons.lock_clock_outlined,
              ),
            ],
          ),

          if (actionButton != null) ...[
            const SizedBox(height: AppConstants.space16),
            actionButton!,
          ],
        ],
      ),
    );
  }

  Widget _buildVerticalDivider() {
    return Container(
      height: 36,
      width: 1,
      color: AppConstants.border,
      margin: const EdgeInsets.symmetric(horizontal: 8),
    );
  }

  Widget _buildTimeItem({
    required String label,
    required String time,
    required Color color,
    required IconData icon,
  }) {
    return Expanded(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 12, color: color),
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: AppConstants.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            time,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStateChip(String state) {
    switch (state) {
      case AppConstants.sesiBelumBuka:
        return const StatusBadge(
          status: 'belum_absen',
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        );
      case AppConstants.sesiBuka:
        return const StatusBadge(
          status: 'hadir',
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        );
      case AppConstants.sesiTerlambat:
        return const StatusBadge(
          status: 'terlambat',
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        );
      case AppConstants.sesiTutup:
        return const StatusBadge(
          status: 'alpha',
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        );
      default:
        return const SizedBox.shrink();
    }
  }
}
