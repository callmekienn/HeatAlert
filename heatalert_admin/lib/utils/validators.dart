/// Form validation rules for the admin pages.
/// Limits follow the column types in initial_schema.sql:
///   areas.latitude  NUMERIC(9,6)  -90..90
///   areas.longitude NUMERIC(9,6)  -180..180
///   areas.radius_km NUMERIC(4,1)  up to 999.9
///   thresholds.min/max_heat_index NUMERIC(4,1), min < max
///   recommendations.hydration_interval_minutes INTEGER > 0

/// Parses "14.5" or "14,5". Returns null when the text is not a plain number.
double? parseDecimal(String? text) {
  if (text == null) return null;
  final t = text.trim().replaceAll(',', '.');
  if (!RegExp(r'^-?\d+(\.\d+)?$').hasMatch(t)) return null;
  return double.tryParse(t);
}

int _decimals(String text) {
  final t = text.trim().replaceAll(',', '.');
  final i = t.indexOf('.');
  return i < 0 ? 0 : t.length - i - 1;
}

String? validateAreaName(String? value, {Iterable<String> existingNames = const []}) {
  final t = value?.trim() ?? '';
  if (t.isEmpty) return 'Enter the area name.';
  if (t.length > 100) return 'Area name is too long (100 characters max).';
  final lower = t.toLowerCase();
  if (existingNames.any((n) => n.trim().toLowerCase() == lower)) {
    return 'An area with this name already exists.';
  }
  return null;
}

String? validateLatitude(String? value) {
  if (value == null || value.trim().isEmpty) return 'Enter the latitude.';
  final n = parseDecimal(value);
  if (n == null) return 'Latitude must be a number.';
  if (n < -90 || n > 90) return 'Latitude must be between -90 and 90.';
  if (_decimals(value) > 6) return 'Use at most 6 decimal places.';
  return null;
}

String? validateLongitude(String? value) {
  if (value == null || value.trim().isEmpty) return 'Enter the longitude.';
  final n = parseDecimal(value);
  if (n == null) return 'Longitude must be a number.';
  if (n < -180 || n > 180) return 'Longitude must be between -180 and 180.';
  if (_decimals(value) > 6) return 'Use at most 6 decimal places.';
  return null;
}

String? validateRadius(String? value) {
  if (value == null || value.trim().isEmpty) return 'Enter the coverage radius.';
  final n = parseDecimal(value);
  if (n == null) return 'Radius must be a number.';
  if (n <= 0) return 'Radius must be more than 0 km.';
  if (n > 999.9) return 'Radius must be 999.9 km or less.';
  if (_decimals(value) > 1) return 'Use at most 1 decimal place.';
  return null;
}

String? validateHydrationInterval(String? value) {
  final t = value?.trim() ?? '';
  if (t.isEmpty) return 'Enter the hydration interval.';
  if (!RegExp(r'^\d+$').hasMatch(t)) return 'Use a whole number of minutes.';
  final n = int.parse(t);
  if (n < 1 || n > 1440) return 'Enter 1 to 1440 minutes.';
  return null;
}

String? validateAdvice(String? value) {
  final t = value?.trim() ?? '';
  if (t.isEmpty) return 'Enter the default advice.';
  if (t.length > 300) return 'Keep the advice under 300 characters.';
  return null;
}

/// One row of the heat threshold table as typed in the form.
class ThresholdDraft {
  final String level;
  final String minText;

  /// null for the open-ended last level ("and above").
  final String? maxText;

  const ThresholdDraft(this.level, this.minText, this.maxText);
}

double? _parseHeat(String? text) {
  final n = parseDecimal(text);
  if (n == null || n < 0 || n > 999.9) return null;
  if (_decimals(text!) > 1) return null;
  return n;
}

String _num(double n) => n == n.roundToDouble() ? n.toInt().toString() : n.toString();

/// Returns every problem found; an empty list means the ranges are valid.
/// Drafts must be in ascending order (Caution ... Extreme Danger).
List<String> validateThresholds(List<ThresholdDraft> drafts) {
  final problems = <String>[];
  double? prevMax;
  String? prevLevel;

  for (final d in drafts) {
    final min = _parseHeat(d.minText);
    if (min == null) {
      problems.add('${d.level}: enter a valid minimum (0 to 999.9, 1 decimal place at most).');
    }

    double? max;
    if (d.maxText != null) {
      max = _parseHeat(d.maxText);
      if (max == null) {
        problems.add('${d.level}: enter a valid maximum (0 to 999.9, 1 decimal place at most).');
      } else if (min != null && max <= min) {
        problems.add('${d.level}: the maximum must be higher than the minimum.');
      }
    }

    if (min != null && prevMax != null && min <= prevMax) {
      problems.add(
        '${d.level} overlaps $prevLevel: it must start above ${_num(prevMax)}.',
      );
    }

    prevMax = max;
    prevLevel = d.level;
  }
  return problems;
}

// ---------- Alerts and reports ----------

const alertMessageMaxPush = 300;
const alertMessageMaxSms = 160;

/// Largest message allowed for a channel ('Push' or 'SMS').
int alertMessageLimit(String? channel) =>
    channel == 'SMS' ? alertMessageMaxSms : alertMessageMaxPush;

String? validateAlertMessage(String? value, String? channel) {
  final t = value?.trim() ?? '';
  if (t.isEmpty) return 'Enter the alert message.';
  final max = alertMessageLimit(channel);
  if (t.length > max) {
    return 'Message is too long ($max characters max for ${channel == 'SMS' ? 'SMS' : 'push'}).';
  }
  return null;
}

/// A scheduled alert must be at least a minute in the future.
String? validateScheduledAt(DateTime? value, {DateTime? now}) {
  if (value == null) return 'Pick a date and time.';
  final current = now ?? DateTime.now();
  if (!value.isAfter(current.add(const Duration(minutes: 1)))) {
    return 'Pick a time in the future.';
  }
  return null;
}

/// Report filter: "To" can't be earlier than "From". Either may be empty.
String? validateDateRange(DateTime? from, DateTime? to) {
  if (from != null && to != null) {
    final f = DateTime(from.year, from.month, from.day);
    final t = DateTime(to.year, to.month, to.day);
    if (t.isBefore(f)) return 'The "To" date can\'t be earlier than the "From" date.';
  }
  return null;
}

// ---------- Settings (account) ----------

/// profiles.name is NOT NULL.
String? validateFullName(String? value) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return 'Enter your full name.';
  if (v.length < 2) return 'Name is too short.';
  if (v.length > 80) return 'Name must be 80 characters or fewer.';
  return null;
}

const int minPasswordLength = 8;

String? validateNewPassword(String? value) {
  final v = value ?? '';
  if (v.isEmpty) return 'Enter a new password.';
  if (v.length < minPasswordLength) return 'Use at least $minPasswordLength characters.';
  return null;
}

String? validateConfirmPassword(String? value, String newPassword) {
  if ((value ?? '').isEmpty) return 'Confirm your new password.';
  if (value != newPassword) return 'Passwords do not match.';
  return null;
}
