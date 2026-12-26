import 'package:intl/intl.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

abstract final class DateFormatter {
  static bool _tzInitialized = false;

  static void ensureInitialized() {
    if (_tzInitialized) return;
    tz_data.initializeTimeZones();
    _tzInitialized = true;
  }

  static tz.TZDateTime nowInInstitutionTz([String timezoneName = 'Asia/Vientiane']) {
    ensureInitialized();
    final location = tz.getLocation(timezoneName);
    return tz.TZDateTime.now(location);
  }

  static DateTime toInstitutionTz(DateTime utcOrLocal, [String timezoneName = 'Asia/Vientiane']) {
    ensureInitialized();
    final location = tz.getLocation(timezoneName);
    return tz.TZDateTime.from(utcOrLocal.toUtc(), location);
  }

  static String formatPostTimestamp(DateTime dateTime) {
    final local = toInstitutionTz(dateTime);
    final now = nowInInstitutionTz();
    final diff = now.difference(local);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (local.year == now.year && local.month == now.month && local.day == now.day) {
      return 'Today, ${DateFormat('HH:mm').format(local)}';
    }
    return DateFormat('d MMM yyyy · HH:mm').format(local);
  }

  static String formatTodayHeader([String timezoneName = 'Asia/Vientiane']) {
    final now = nowInInstitutionTz(timezoneName);
    return DateFormat('EEEE, d MMMM yyyy').format(now);
  }

  static String formatTimeRange(String startTime, String endTime) {
    return '${_hhmm(startTime)} – ${_hhmm(endTime)}';
  }

  static String _hhmm(String dbTime) {
    final parts = dbTime.split(':');
    if (parts.length >= 2) {
      return '${parts[0].padLeft(2, '0')}:${parts[1].padLeft(2, '0')}';
    }
    return dbTime;
  }

  static String formatChatTimestamp(DateTime dateTime) {
    final local = toInstitutionTz(dateTime);
    final now = nowInInstitutionTz();
    if (local.year == now.year && local.month == now.month && local.day == now.day) {
      return DateFormat('HH:mm').format(local);
    }
    if (now.difference(local).inDays < 7) {
      return DateFormat('EEE HH:mm').format(local);
    }
    return DateFormat('d/M/yy').format(local);
  }

  static String formatDateSeparator(DateTime dateTime) {
    final local = toInstitutionTz(dateTime);
    final now = nowInInstitutionTz();
    if (local.year == now.year && local.month == now.month && local.day == now.day) {
      return 'Today';
    }
    final yesterday = now.subtract(const Duration(days: 1));
    if (local.year == yesterday.year &&
        local.month == yesterday.month &&
        local.day == yesterday.day) {
      return 'Yesterday';
    }
    return DateFormat('d MMMM yyyy').format(local);
  }

  static String weekdayName(int isoDay) {
    const names = {
      1: 'Mon',
      2: 'Tue',
      3: 'Wed',
      4: 'Thu',
      5: 'Fri',
      6: 'Sat',
      7: 'Sun',
    };
    return names[isoDay] ?? 'Day $isoDay';
  }
}
