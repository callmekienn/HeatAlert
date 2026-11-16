import 'package:flutter/material.dart';

class AppColors {
  static const sidebar = Color(0xFF2A1810);
  static const background = Color(0xFFFBF6F0);
  static const accent = Color(0xFFC2410C);
  static const accentLight = Color(0xFFFFE9D6);
  static const ink = Color(0xFF2A1810);
  static const muted = Color(0xFF7A6A60);
  static const border = Color(0xFFF0E4D8);
  static const tableHeader = Color(0xFFF7EDE4);
  static const green = Color(0xFF16A34A);
  static const greenLight = Color(0xFFDCFCE7);
  static const greenDark = Color(0xFF166534);
  static const red = Color(0xFFB91C1C);
  static const redLight = Color(0xFFFDE2E2);
}

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

class PageHeader extends StatelessWidget {
  final String title;
  final String subtitle;

  const PageHeader({super.key, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: const TextStyle(fontSize: 16, color: AppColors.muted),
        ),
      ],
    );
  }
}

class MetricCard extends StatelessWidget {
  final IconData icon;
  final Color iconBackground;
  final Color iconColor;
  final String label;
  final Widget value;

  const MetricCard({
    super.key,
    required this.icon,
    required this.iconBackground,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: iconBackground,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: iconColor),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, color: AppColors.muted),
                ),
                const SizedBox(height: 2),
                value,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AppPill extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;
  final Color? dot;

  const AppPill({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    this.dot,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot != null) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}

class RiskPill extends StatelessWidget {
  final String? level;

  const RiskPill({super.key, required this.level});

  @override
  Widget build(BuildContext context) {
    switch (level) {
      case 'Caution':
        return const AppPill(
          label: 'Caution',
          background: Color(0xFFFEF3C7),
          foreground: Color(0xFF713F12),
          dot: Color(0xFFFACC15),
        );
      case 'Extreme Caution':
        return const AppPill(
          label: 'Extreme Caution',
          background: Color(0xFFFFEDD5),
          foreground: Color(0xFF7C2D12),
          dot: Color(0xFFFB923C),
        );
      case 'Danger':
        return const AppPill(
          label: 'Danger',
          background: AppColors.redLight,
          foreground: Color(0xFF991B1B),
          dot: Color(0xFFDC2626),
        );
      case 'Extreme Danger':
        return const AppPill(
          label: 'Extreme Danger',
          background: Color(0xFFFBE0EC),
          foreground: Color(0xFF6B1D3F),
          dot: Color(0xFF6B1D3F),
        );
      default:
        return AppPill(
          label: level ?? 'No data',
          background: const Color(0xFFEDE7E1),
          foreground: const Color(0xFF57534E),
          dot: const Color(0xFF9CA3AF),
        );
    }
  }
}

class StatusPill extends StatelessWidget {
  final String status;

  const StatusPill({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final active = status == 'Active';
    return AppPill(
      label: status,
      background: active ? AppColors.greenLight : const Color(0xFFEDE7E1),
      foreground: active ? AppColors.greenDark : const Color(0xFF57534E),
      dot: active ? AppColors.green : const Color(0xFF9CA3AF),
    );
  }
}

class SmallActionButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool danger;

  const SmallActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: danger ? AppColors.red : AppColors.ink,
        side: BorderSide(
          color: danger ? const Color(0xFFF3C4C4) : const Color(0xFFE3D3C4),
        ),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      child: Text(label),
    );
  }
}

const riskLevels = ['Caution', 'Extreme Caution', 'Danger', 'Extreme Danger'];

/// Shared text-field look for the admin forms.
InputDecoration appInputDecoration({String? label, String? hint, Widget? suffixIcon}) {
  OutlineInputBorder border(Color c) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c),
      );
  return InputDecoration(
    labelText: label,
    hintText: hint,
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    enabledBorder: border(const Color(0xFFE3D3C4)),
    focusedBorder: border(AppColors.accent),
    errorBorder: border(AppColors.red),
    focusedErrorBorder: border(AppColors.red),
  );
}

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool danger = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (_) => ConfirmDialog(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      danger: danger,
    ),
  );
  return result ?? false;
}

class ConfirmDialog extends StatelessWidget {
  final String title;
  final String message;
  final String confirmLabel;
  final bool danger;

  const ConfirmDialog({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.danger,
  });

  @override
  Widget build(BuildContext context) {
    final color = danger ? AppColors.red : AppColors.accent;
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: danger ? AppColors.redLight : AppColors.accentLight,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.warning_amber_rounded, color: color),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.ink),
              ),
              const SizedBox(height: 8),
              Text(message, style: const TextStyle(fontSize: 15, color: AppColors.muted, height: 1.4)),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.ink,
                        side: const BorderSide(color: Color(0xFFE3D3C4)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).pop(true),
                      style: FilledButton.styleFrom(
                        backgroundColor: color,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: Text(confirmLabel),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 46 -> "46", 46.5 -> "46.5", null -> "".
String numText(dynamic v) {
  if (v == null) return '';
  final n = num.tryParse(v.toString());
  if (n == null) return v.toString();
  return n == n.roundToDouble() ? n.toInt().toString() : n.toString();
}

/// Coordinates with at least 4 and at most 6 decimals, e.g. 14.7011.
String formatCoord(dynamic v) {
  final n = num.tryParse(v?.toString() ?? '');
  if (n == null) return 'N/A';
  var s = n.toStringAsFixed(6);
  while (s.endsWith('0') && s.length - s.indexOf('.') - 1 > 4) {
    s = s.substring(0, s.length - 1);
  }
  return s;
}

/// Time only if it was today, otherwise "Oct 12, 9:40 AM".
String formatUpdated(dynamic value) {
  if (value == null) return 'No data yet';
  final dt = DateTime.tryParse(value.toString())?.toLocal();
  if (dt == null) return 'N/A';
  final now = DateTime.now();
  if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
    return formatTime(value);
  }
  return '${_months[dt.month - 1].substring(0, 3)} ${dt.day}, ${formatTime(value)}';
}

/// Reads a Postgres TIME value such as "06:00:00".
TimeOfDay? parseSqlTime(dynamic v) {
  final m = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(v?.toString() ?? '');
  if (m == null) return null;
  final h = int.parse(m[1]!);
  final min = int.parse(m[2]!);
  if (h > 23 || min > 59) return null;
  return TimeOfDay(hour: h, minute: min);
}

/// "06:00 AM"
String formatTimeOfDay(TimeOfDay t) {
  final h = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
  final period = t.period == DayPeriod.am ? 'AM' : 'PM';
  return '${h.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')} $period';
}

/// "06:00:00" for Postgres TIME columns.
String toSqlTime(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:00';

String formatSqlTime(dynamic v) {
  final t = parseSqlTime(v);
  return t == null ? 'N/A' : formatTimeOfDay(t);
}

/// Placeholder body for pages that are not built yet.
class ComingSoonCard extends StatelessWidget {
  final String pageName;

  const ComingSoonCard({super.key, required this.pageName});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(32),
      child: Row(
        children: [
          const Icon(Icons.construction_outlined, size: 32, color: AppColors.accent),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$pageName is coming soon',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'This page will be built in a later sprint.',
                  style: TextStyle(color: AppColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// h:mm AM/PM in local time.
String formatTime(dynamic value) {
  if (value == null) return 'N/A';
  final dt = DateTime.tryParse(value.toString())?.toLocal();
  if (dt == null) return 'N/A';
  final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
  final m = dt.minute.toString().padLeft(2, '0');
  return '$h:$m ${dt.hour >= 12 ? 'PM' : 'AM'}';
}

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// e.g. January 2, 2026
String formatDate(dynamic value) {
  if (value == null) return 'N/A';
  final dt = DateTime.tryParse(value.toString())?.toLocal();
  if (dt == null) return 'N/A';
  return '${_months[dt.month - 1]} ${dt.day}, ${dt.year}';
}

/// e.g. 46°C or 46.5°C
String formatHeat(dynamic value) {
  if (value == null) return 'N/A';
  final n = num.tryParse(value.toString());
  if (n == null) return 'N/A';
  final text =
      n == n.roundToDouble() ? n.toInt().toString() : n.toStringAsFixed(1);
  return '$text°C';
}

/// e.g. 1248 -> 1,248
String formatCount(int n) {
  final s = n.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return buf.toString();
}

/// e.g. "October 10, 10:45 AM" (adds the year when it is not this year).
String formatDateTime(dynamic value) {
  if (value == null) return '-';
  final dt = DateTime.tryParse(value.toString())?.toLocal();
  if (dt == null) return 'N/A';
  final year = dt.year == DateTime.now().year ? '' : ', ${dt.year}';
  return '${_months[dt.month - 1]} ${dt.day}$year, ${formatTime(value)}';
}

/// e.g. "Oct 10"
String formatShortDate(DateTime d) => '${_months[d.month - 1].substring(0, 3)} ${d.day}';

/// Green / amber / red / grey badge for delivery and API statuses.
class DeliveryPill extends StatelessWidget {
  final String status;

  const DeliveryPill({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    switch (status) {
      case 'Sent':
      case 'OK':
      case 'Online':
        return AppPill(
          label: status,
          background: AppColors.greenLight,
          foreground: AppColors.greenDark,
          dot: AppColors.green,
        );
      case 'Scheduled':
      case 'Delayed':
      case 'Degraded':
        return AppPill(
          label: status,
          background: const Color(0xFFFEF3C7),
          foreground: const Color(0xFF713F12),
          dot: const Color(0xFFFACC15),
        );
      case 'Failed':
      case 'Error':
      case 'Offline':
        return AppPill(
          label: status,
          background: AppColors.redLight,
          foreground: const Color(0xFF991B1B),
          dot: const Color(0xFFDC2626),
        );
      default:
        return AppPill(
          label: status,
          background: const Color(0xFFEDE7E1),
          foreground: const Color(0xFF57534E),
          dot: const Color(0xFF9CA3AF),
        );
    }
  }
}

/// A radio-style choice (round indicator + label).
class RadioOption extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  const RadioOption({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              size: 20,
              color: selected ? AppColors.accent : AppColors.muted,
            ),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(fontSize: 15, color: AppColors.ink)),
          ],
        ),
      ),
    );
  }
}

/// "Showing 1-10 of 42" with Prev / Next.
class PagerBar extends StatelessWidget {
  final int page;
  final int pageSize;
  final int total;
  final ValueChanged<int> onPage;

  const PagerBar({
    super.key,
    required this.page,
    required this.pageSize,
    required this.total,
    required this.onPage,
  });

  @override
  Widget build(BuildContext context) {
    if (total == 0) return const SizedBox.shrink();
    final pages = (total + pageSize - 1) ~/ pageSize;
    final from = page * pageSize + 1;
    final end = (page + 1) * pageSize;
    final to = end > total ? total : end;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Showing $from\u2013$to of ${formatCount(total)}',
              style: const TextStyle(color: AppColors.muted),
            ),
          ),
          TextButton(
            onPressed: page > 0 ? () => onPage(page - 1) : null,
            child: const Text('Prev'),
          ),
          Text('Page ${page + 1} of $pages', style: const TextStyle(color: AppColors.muted)),
          TextButton(
            onPressed: page + 1 < pages ? () => onPage(page + 1) : null,
            child: const Text('Next'),
          ),
        ],
      ),
    );
  }
}

// ---------- Loading and feedback ----------

/// Pulsing grey bars shown in place of a table while its data loads.
class TableSkeleton extends StatefulWidget {
  final int rows;

  const TableSkeleton({super.key, this.rows = 5});

  @override
  State<TableSkeleton> createState() => _TableSkeletonState();
}

class _TableSkeletonState extends State<TableSkeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat(reverse: true);
    _opacity = Tween<double>(begin: 0.4, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget bar(double? width) => Container(
          width: width,
          height: 16,
          decoration: BoxDecoration(
            color: const Color(0xFFEFE4D9),
            borderRadius: BorderRadius.circular(8),
          ),
        );

    return Semantics(
      label: 'Loading',
      child: FadeTransition(
        opacity: _opacity,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              for (var i = 0; i < widget.rows; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Expanded(flex: 3, child: bar(null)),
                      const SizedBox(width: 24),
                      Expanded(flex: 2, child: bar(null)),
                      const SizedBox(width: 24),
                      Expanded(flex: 2, child: bar(null)),
                      const SizedBox(width: 24),
                      Expanded(flex: 1, child: bar(null)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fades its child in once, the first time it appears.
class FadeIn extends StatelessWidget {
  final Widget child;

  const FadeIn({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      builder: (context, value, child) => Opacity(opacity: value, child: child),
      child: child,
    );
  }
}

/// Small spinner for buttons that are working.
class ButtonSpinner extends StatelessWidget {
  final Color color;

  const ButtonSpinner({super.key, this.color = Colors.white});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 20,
      width: 20,
      child: CircularProgressIndicator(strokeWidth: 2, color: color),
    );
  }
}

/// Floating message with an icon: green for success, red for errors.
void showAppSnack(BuildContext context, String message, {bool error = false}) {
  final width = MediaQuery.of(context).size.width;
  final wide = width > 452;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        width: wide ? 420 : null,
        margin: wide ? null : const EdgeInsets.all(16),
        backgroundColor: error ? AppColors.red : AppColors.greenDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        duration: Duration(seconds: error ? 5 : 3),
        content: Row(
          children: [
            Icon(
              error ? Icons.error_outline : Icons.check_circle_outline,
              color: Colors.white,
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
}
