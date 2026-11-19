import 'package:flutter/material.dart';
import '../screens/alerts.dart';
import '../screens/areas.dart';
import '../screens/dashboard.dart';
import '../screens/reports.dart';
import '../screens/rules.dart';
import '../screens/settings.dart';
import '../screens/thresholds.dart';
import '../screens/users.dart';
import '../screens/weather_api.dart';
import 'app_ui.dart';

enum AdminPage {
  dashboard,
  users,
  areas,
  thresholds,
  alerts,
  rules,
  weather,
  logs,
  settings,
}

class _NavItem {
  final AdminPage page;
  final String label;
  final IconData icon;

  /// Pages only an Admin can manage (matches the admin-only write policies in RLS).
  final bool adminOnly;

  const _NavItem(this.page, this.label, this.icon, {this.adminOnly = false});
}

const _navItems = [
  _NavItem(AdminPage.dashboard, 'Dashboard', Icons.grid_view_rounded),
  _NavItem(AdminPage.users, 'Users', Icons.people_outline),
  _NavItem(AdminPage.areas, 'Areas', Icons.map_outlined, adminOnly: true),
  _NavItem(AdminPage.thresholds, 'Heat Thresholds', Icons.thermostat, adminOnly: true),
  _NavItem(AdminPage.alerts, 'Alerts', Icons.notifications_none),
  _NavItem(AdminPage.rules, 'Recommendation rules', Icons.lightbulb_outline, adminOnly: true),
  _NavItem(AdminPage.weather, 'Weather API status', Icons.cloud_outlined),
  _NavItem(AdminPage.logs, 'Reports and logs', Icons.description_outlined),
  _NavItem(AdminPage.settings, 'Settings', Icons.tune),
];

Widget screenFor(AdminPage page) {
  switch (page) {
    case AdminPage.dashboard:
      return const Dashboard();
    case AdminPage.users:
      return const UsersScreen();
    case AdminPage.areas:
      return const AreasScreen();
    case AdminPage.thresholds:
      return const ThresholdsScreen();
    case AdminPage.alerts:
      return const AlertsScreen();
    case AdminPage.rules:
      return const RulesScreen();
    case AdminPage.weather:
      return const WeatherApiScreen();
    case AdminPage.logs:
      return const ReportsScreen();
    case AdminPage.settings:
      return const SettingsScreen();
  }
}

/// Replaces the current page (zero-duration, so it feels like a web app).
void openAdminPage(BuildContext context, AdminPage page) {
  Navigator.of(context).pushReplacement(
    PageRouteBuilder(
      pageBuilder: (context, animation1, animation2) => screenFor(page),
      transitionDuration: Duration.zero,
    ),
  );
}

/// Below this window width the sidebar shrinks to an icon-only rail so the
/// page content keeps enough room.
const double sidebarCompactBreakpoint = 1100;

/// Whether a window of [width] pixels uses the compact (icon-only) sidebar.
bool isCompactWidth(double width) => width < sidebarCompactBreakpoint;

class Sidebar extends StatelessWidget {
  final AdminPage current;

  /// 'Admin' or 'Moderator'. Moderators don't see admin-only pages.
  /// null (still loading) shows every page.
  final String? role;

  const Sidebar({super.key, required this.current, this.role});

  @override
  Widget build(BuildContext context) {
    final items = role == 'Moderator'
        ? _navItems.where((i) => !i.adminOnly).toList()
        : _navItems;

    final compact = isCompactWidth(MediaQuery.sizeOf(context).width);

    return Container(
      width: compact ? 76 : 260,
      color: AppColors.sidebar,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: compact
                ? const EdgeInsets.fromLTRB(16, 28, 16, 24)
                : const EdgeInsets.fromLTRB(20, 28, 20, 24),
            child: _Brand(compact: compact),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 14),
              children: [
                for (final item in items)
                  _NavTile(
                    item: item,
                    compact: compact,
                    selected: item.page == current,
                    onTap: () {
                      if (item.page != current) {
                        openAdminPage(context, item.page);
                      }
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  final bool compact;
  const _Brand({this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.accent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.wb_sunny_outlined, color: Colors.white),
        ),
        if (!compact) const SizedBox(width: 12),
        if (!compact)
          const Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'HeatAlert',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
                Text(
                  'ADMIN',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Color(0xFFFFB27A),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _NavTile extends StatelessWidget {
  final _NavItem item;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  const _NavTile({
    required this.item,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      item.icon,
      size: 22,
      color: selected ? Colors.white : const Color(0xFFE9D8C8),
    );
    final tile = Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected ? AppColors.accent : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          hoverColor: Colors.white10,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: compact
                ? Center(child: icon)
                : Row(
                    children: [
                      icon,
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          item.label,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: selected ? Colors.white : const Color(0xFFF3E6DA),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
    // The rail has no text, so the label moves into a tooltip.
    return compact ? Tooltip(message: item.label, child: tile) : tile;
  }
}
