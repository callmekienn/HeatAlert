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
                    Flexible(
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: foreground,
              ),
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
