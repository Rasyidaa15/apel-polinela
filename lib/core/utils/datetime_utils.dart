import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class DateTimeUtils {
  DateTimeUtils._();

  /// Format as "Senin, 14 November 2026"
  static String formatFullDate(DateTime dateTime) {
    return DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(dateTime);
  }

  /// Format as "14 Nov 2026"
  static String formatShortDate(DateTime dateTime) {
    return DateFormat('d MMM yyyy', 'id_ID').format(dateTime);
  }

  /// Format as "14/11/2026"
  static String formatNumericDate(DateTime dateTime) {
    return DateFormat('dd/MM/yyyy', 'id_ID').format(dateTime);
  }

  /// Format as "07:30 WIB"
  static String formatTime(DateTime dateTime) {
    return '${DateFormat('HH:mm', 'id_ID').format(dateTime)} WIB';
  }

  /// Format as "07:30"
  static String formatTimeShort(DateTime dateTime) {
    return DateFormat('HH:mm', 'id_ID').format(dateTime);
  }

  /// Format timestamp to "14 Nov 2026, 07:30 WIB"
  static String formatDateTime(DateTime dateTime) {
    return '${DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(dateTime)} WIB';
  }

  /// Format Firestore Timestamp
  static String formatTimestamp(Timestamp? timestamp) {
    if (timestamp == null) return '-';
    return formatDateTime(timestamp.toDate());
  }

  /// Format Firestore Timestamp time only
  static String formatTimestampTime(Timestamp? timestamp) {
    if (timestamp == null) return '-';
    return formatTime(timestamp.toDate());
  }

  /// Format Firestore Timestamp time short (e.g. 07:30)
  static String formatTimestampTimeShort(Timestamp? timestamp) {
    if (timestamp == null) return '--:--';
    return formatTimeShort(timestamp.toDate());
  }

  /// Format Firestore Timestamp full date
  static String formatTimestampDate(Timestamp? timestamp) {
    if (timestamp == null) return '-';
    return formatFullDate(timestamp.toDate());
  }

  /// Check if two DateTimes are the same calendar day
  static bool isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  /// Strip time portion to midnight for date-only comparison
  static DateTime toDateOnly(DateTime dateTime) {
    return DateTime(dateTime.year, dateTime.month, dateTime.day);
  }

  /// Calculate countdown string (e.g., "15m 30d" or "02j 15m")
  static String getCountdownString(DateTime target) {
    final now = DateTime.now();
    final difference = target.difference(now);
    if (difference.isNegative) return '00:00';

    final hours = difference.inHours;
    final minutes = difference.inMinutes % 60;
    final seconds = difference.inSeconds % 60;

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}j ${minutes.toString().padLeft(2, '0')}m';
    }
    return '${minutes.toString().padLeft(2, '0')}m ${seconds.toString().padLeft(2, '0')}d';
  }
}
