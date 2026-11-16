/// Minimal CSV writer for the report export.

/// Quotes a cell when needed. Text that starts with = + @ is prefixed with an
/// apostrophe so spreadsheets don't run it as a formula.
String csvCell(Object? value) {
  var t = value?.toString() ?? '';
  if (t.isNotEmpty && '=+@\t\r'.contains(t[0])) t = "'$t";
  if (t.contains(',') || t.contains('"') || t.contains('\n') || t.contains('\r')) {
    t = '"${t.replaceAll('"', '""')}"';
  }
  return t;
}

String buildCsv(List<String> header, List<List<Object?>> rows) {
  final lines = <String>[
    header.map(csvCell).join(','),
    for (final r in rows) r.map(csvCell).join(','),
  ];
  return '${lines.join('\r\n')}\r\n';
}

/// "2026-10-10 10:40" in local time, for spreadsheets.
String csvTimestamp(dynamic value) {
  final dt = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
  if (dt == null) return '';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}';
}
