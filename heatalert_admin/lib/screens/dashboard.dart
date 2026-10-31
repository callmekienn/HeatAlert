import 'package:flutter/material.dart';
import '../services/supabase_service.dart';
import '../widgets/admin_shell.dart';
import '../widgets/app_ui.dart';
import '../widgets/sidebar.dart';

class Dashboard extends StatefulWidget {
  const Dashboard({super.key});

  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  final SupabaseService _supabaseService = SupabaseService();

  // Future variables para sa mga counts at tables
  late Future<int> _activeUsersFuture;
  late Future<int> _alertsCountFuture;
  late Future<int> _dangerAreasFuture;
  late Future<String> _weatherStatusFuture;
  late Future<List<Map<String, dynamic>>> _heatIndexFuture;
  late Future<Map<String, dynamic>?> _highRiskFuture;
  late Future<List<int>> _alertsWeekFuture;
  late DateTime _lastUpdated;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  void _loadData() {
    _activeUsersFuture = _supabaseService.getActiveUsersCount();
    _alertsCountFuture = _supabaseService.getAlertsSentTodayCount();
    _dangerAreasFuture = _supabaseService.getDangerAreasCount();
    _weatherStatusFuture = _supabaseService.getWeatherApiStatus();
    _heatIndexFuture = _supabaseService.getHeatIndexByArea();
    _highRiskFuture = _supabaseService.getRecentHighRiskEvent();
    _alertsWeekFuture = _supabaseService.getAlertsLast7Days();
    _lastUpdated = DateTime.now();
  }

  void _refreshData() => setState(_loadData);

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      current: AdminPage.dashboard,
      title: 'Dashboard',
      subtitle: 'Monitor current risk, users, alerts and high-risk events.'
          ' Last updated ${formatTime(_lastUpdated.toIso8601String())}.',
      onRefresh: _refreshData,
      builder: (context, profile) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 1000;
            final metrics = [
              MetricCard(
                icon: Icons.people_outline,
                iconBackground: AppColors.accentLight,
                iconColor: AppColors.accent,
                label: 'Active users',
                value: _CountText(future: _activeUsersFuture),
              ),
              MetricCard(
                icon: Icons.notifications_none,
                iconBackground: AppColors.accentLight,
                iconColor: AppColors.accent,
                label: 'Alerts sent today',
                value: _CountText(future: _alertsCountFuture),
              ),
              MetricCard(
                icon: Icons.warning_amber_rounded,
                iconBackground: AppColors.redLight,
                iconColor: AppColors.red,
                label: 'Areas at danger level',
                value: _CountText(future: _dangerAreasFuture),
              ),
              MetricCard(
                icon: Icons.cloud_outlined,
                iconBackground: AppColors.greenLight,
                iconColor: AppColors.green,
                label: 'Weather API',
                value: _WeatherApiStatus(future: _weatherStatusFuture),
              ),
            ];

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 4 Summary Metric Cards with Real Data
                if (wide)
                  Row(
                    children: [
                      for (var i = 0; i < metrics.length; i++) ...[
                        if (i > 0) const SizedBox(width: 16),
                        Expanded(child: metrics[i]),
                      ],
                    ],
                  )
                else
                  Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      for (final m in metrics)
                        SizedBox(
                          width: (constraints.maxWidth - 16) / 2,
                          child: m,
                        ),
                    ],
                  ),
                const SizedBox(height: 24),

                // Middle Section: Heat index table and recent high-risk event
                if (wide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 2, child: _buildHeatIndexCard()),
                      const SizedBox(width: 24),
                      Expanded(flex: 1, child: _buildHighRiskCard()),
                    ],
                  )
                else ...[
                  _buildHeatIndexCard(),
                  const SizedBox(height: 24),
                  _buildHighRiskCard(),
                ],
                const SizedBox(height: 24),

                // Bottom Section: Alerts sent (last 7 days)
                _buildAlertsChartCard(),
              ],
            );
          },
        );
      },
    );
  }

  // ---------- Current heat index by area ----------

  Widget _buildHeatIndexCard() {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Text(
              'Current heat index by area',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
          ),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _heatIndexFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text('Error loading data: ${snapshot.error}'),
                );
              }
              final data = snapshot.data ?? [];
              if (data.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('No data in weather_cache.'),
                );
              }

              return Table(
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                border: const TableBorder(
                  horizontalInside: BorderSide(color: AppColors.border),
                ),
                columnWidths: const {
                  0: FlexColumnWidth(2),
                  1: FlexColumnWidth(1.4),
                  2: FlexColumnWidth(2),
                  3: FlexColumnWidth(1.4),
                },
                children: [
                  _buildTableHeader(['Area', 'Heat index', 'Risk level', 'Updated']),
                  ...data.map((row) => _buildTableRow(
                        SupabaseService.areaName(row),
                        formatHeat(row['heat_index']),
                        row['risk_level']?.toString(),
                        formatTime(row['last_update']),
                      )),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  TableRow _buildTableHeader(List<String> titles) {
    return TableRow(
      decoration: const BoxDecoration(color: AppColors.tableHeader),
      children: titles
          .map((title) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                child: Text(
                  title.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: AppColors.muted,
                  ),
                ),
              ))
          .toList(),
    );
  }

  TableRow _buildTableRow(String area, String heatIndex, String? riskLevel, String updated) {
    Widget cell(Widget child) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: child,
        );

    return TableRow(
      children: [
        cell(Text(
          area,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.ink),
        )),
        cell(Text(
          heatIndex,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.ink),
        )),
        cell(Align(alignment: Alignment.centerLeft, child: RiskPill(level: riskLevel))),
        cell(Text(
          updated,
          style: const TextStyle(fontSize: 15, color: AppColors.muted),
        )),
      ],
    );
  }

  // ---------- Recent high-risk event ----------

  Widget _buildHighRiskCard() {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Recent high-risk event',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
          ),
          const SizedBox(height: 16),
          FutureBuilder<Map<String, dynamic>?>(
            future: _highRiskFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError) {
                return Text('Error loading event: ${snapshot.error}');
              }
              final event = snapshot.data;
              if (event == null) {
                return const Text(
                  'No high-risk events recorded yet.',
                  style: TextStyle(color: AppColors.muted),
                );
              }
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.redLight,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded, color: AppColors.red),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${event['risk_level']} level detected • ${formatTime(event['recorded_at'])}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.red,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${SupabaseService.areaName(event)} • ${formatHeat(event['heat_index'])}',
                            style: const TextStyle(color: AppColors.red),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () => openAdminPage(context, AdminPage.alerts),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.accent,
                side: const BorderSide(color: AppColors.accent, width: 1.5),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                padding: const EdgeInsets.symmetric(vertical: 18),
                textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              child: const Text('View alert history'),
            ),
          ),
        ],
      ),
    );
  }

  // ---------- Alerts sent (last 7 days) ----------

  Widget _buildAlertsChartCard() {
    const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final now = DateTime.now();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Alerts sent (last 7 days)',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
          ),
          const SizedBox(height: 16),
          FutureBuilder<List<int>>(
            future: _alertsWeekFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SizedBox(
                  height: 160,
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError) {
                return Text('Error loading alerts: ${snapshot.error}');
              }
              final counts = snapshot.data ?? List.filled(7, 0);
              final maxCount = counts.fold<int>(0, (a, b) => a > b ? a : b);

              return SizedBox(
                height: 170,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < counts.length; i++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text(
                                formatCount(counts[i]),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                height: maxCount == 0 ? 6 : 6 + 94 * counts[i] / maxCount,
                                decoration: BoxDecoration(
                                  color: i == counts.length - 1
                                      ? AppColors.accent
                                      : const Color(0xFFF2B896),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                dayNames[now
                                    .subtract(Duration(days: counts.length - 1 - i))
                                    .weekday - 1],
                                style: const TextStyle(fontSize: 13, color: AppColors.muted),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CountText extends StatelessWidget {
  final Future<int> future;

  const _CountText({required this.future});

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: AppColors.ink);
    return FutureBuilder<int>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(
            height: 28,
            width: 28,
            child: Padding(
              padding: EdgeInsets.all(4),
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        if (snapshot.hasError) {
          return Tooltip(
            message: '${snapshot.error}',
            child: const Text('—', style: style),
          );
        }
        return Text(formatCount(snapshot.data ?? 0), style: style);
      },
    );
  }
}

class _WeatherApiStatus extends StatelessWidget {
  final Future<String> future;

  const _WeatherApiStatus({required this.future});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(
            height: 28,
            width: 28,
            child: Padding(
              padding: EdgeInsets.all(4),
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        final status = snapshot.hasError ? 'Unknown' : (snapshot.data ?? 'Unknown');
        final color = switch (status) {
          'Online' => AppColors.green,
          'Degraded' => const Color(0xFFF59E0B),
          'Offline' => AppColors.red,
          _ => AppColors.muted,
        };
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                status,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
