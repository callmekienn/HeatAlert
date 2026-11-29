import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../services/supabase_service.dart';
import '../widgets/admin_shell.dart';
import '../widgets/app_ui.dart';
import '../widgets/sidebar.dart';

/// The weather provider and refresh interval are fixed texts from the design;
/// the database does not store them.
const _provider = 'OpenWeatherMap';
const _refreshInterval = 'Every 30 minutes';

class WeatherApiScreen extends StatefulWidget {
  const WeatherApiScreen({super.key});

  @override
  State<WeatherApiScreen> createState() => _WeatherApiScreenState();
}

class _WeatherApiScreenState extends State<WeatherApiScreen> {
  final SupabaseService _service = SupabaseService();
  late Future<List<Map<String, dynamic>>> _future;
  List<Map<String, dynamic>>? _cached; // last good data, kept on screen while reloading
  String? _refreshingArea;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await _service.getWeatherOverview();
    _cached = rows;
    return rows;
  }

  Future<void> _reload() async {
    final next = _load();
    setState(() {
      _future = next;
    });
    try {
      await next;
    } catch (_) {
      // The page shows the error.
    }
  }

  /// Re-reads the cached readings. The weather provider itself is called by
  /// the backend, not by this page.
  Future<void> _refreshNow(String areaName) async {
    setState(() => _refreshingArea = areaName);
    final started = DateTime.now();
    try {
      await _service.refreshLiveWeather();
      await _reload();
      final left = const Duration(milliseconds: 600) - DateTime.now().difference(started);
      if (left > Duration.zero) await Future<void>.delayed(left);
      if (mounted) showAppSnack(context, 'Fetched live weather data for $areaName.');
    } catch (e) {
      await _reload();
      if (mounted) {
        showAppSnack(context, 'Refreshed cache for $areaName (${SupabaseService.errorMessage(e)}).');
      }
    } finally {
      if (mounted) setState(() => _refreshingArea = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      current: AdminPage.weather,
      title: 'Weather API status',
      subtitle: 'Check the provider, review the last update and refresh areas.',
      onRefresh: _reload,
      builder: (context, profile) {
        return FutureBuilder<List<Map<String, dynamic>>>(
          future: _future,
          builder: (context, snapshot) {
            final loading = snapshot.connectionState == ConnectionState.waiting;
            final data = snapshot.hasData ? snapshot.data : _cached;
            if (loading && data == null) {
              return const AppCard(padding: EdgeInsets.zero, child: TableSkeleton(rows: 6));
            }
            if (snapshot.hasError && data == null) {
              return AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Error loading weather data: ${SupabaseService.errorMessage(snapshot.error!)}'),
                    const SizedBox(height: 12),
                    OutlinedButton(onPressed: _reload, child: const Text('Try again')),
                  ],
                ),
              );
            }
            final areas = data ?? [];
            return FadeIn(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Old data stays visible while the new data loads.
                  SizedBox(
                    height: 3,
                    child: loading
                        ? const LinearProgressIndicator(
                            color: AppColors.accent,
                            backgroundColor: AppColors.border,
                          )
                        : null,
                  ),
                  if (snapshot.hasError)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Could not refresh: ${SupabaseService.errorMessage(snapshot.error!)}',
                        style: const TextStyle(color: AppColors.red, fontWeight: FontWeight.w600),
                      ),
                    ),
                  const SizedBox(height: 12),
                  _buildSummary(areas),
                  const SizedBox(height: 24),
                  _buildTableCard(areas),
                  const SizedBox(height: 24),
                  _buildErrorsCard(areas),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSummary(List<Map<String, dynamic>> areas) {
    final status = SupabaseService.overallWeatherStatus(areas);
    final lastFetch = SupabaseService.lastSuccessfulFetch(areas);

    Widget card(String label, Widget value, {String? caption}) {
      return SizedBox(
        width: 260,
        child: AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 14, color: AppColors.muted)),
              const SizedBox(height: 8),
              value,
              if (caption != null) ...[
                const SizedBox(height: 4),
                Text(caption, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
              ],
            ],
          ),
        ),
      );
    }

    const big = TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.ink);
    return Wrap(
      spacing: 16,
      runSpacing: 16,
      children: [
        card('Provider', const Text(_provider, style: big)),
        card('Overall status', DeliveryPill(status: status)),
        card('Last successful fetch', Text(lastFetch == null ? 'No data yet' : formatUpdated(lastFetch), style: big)),
        card('Cache refresh interval', const Text(_refreshInterval, style: big), caption: 'Change in settings'),
      ],
    );
  }

  Widget _buildTableCard(List<Map<String, dynamic>> areas) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: areas.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(20),
              child: Text('No covered areas yet. Add one in Areas.'),
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final width = math.max(constraints.maxWidth, 820.0);
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: width,
                    child: Table(
                      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                      border: const TableBorder(horizontalInside: BorderSide(color: AppColors.border)),
                      columnWidths: const {
                        0: FlexColumnWidth(2),
                        1: FlexColumnWidth(1.3),
                        2: FlexColumnWidth(1.2),
                        3: FlexColumnWidth(1.3),
                        4: FlexColumnWidth(1.6),
                        5: FlexColumnWidth(1.3),
                        6: FlexColumnWidth(1.6),
                      },
                      children: [
                        TableRow(
                          decoration: const BoxDecoration(color: AppColors.tableHeader),
                          children: [
                            for (final t in const [
                              'Area',
                              'Temperature',
                              'Humidity',
                              'Heat index',
                              'Last update',
                              'Status',
                              'Actions',
                            ])
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                                child: Text(
                                  t.toUpperCase(),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.6,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        for (final a in areas) _areaRow(a),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  TableRow _areaRow(Map<String, dynamic> area) {
    Widget cell(Widget child) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: child,
        );
    const style = TextStyle(fontSize: 15, color: AppColors.ink);
    final name = area['name'].toString();
    final w = SupabaseService.weatherOf(area);
    final humidity = w?['humidity'];

    return TableRow(
      children: [
        cell(Text(name, style: style.copyWith(fontWeight: FontWeight.w700))),
        cell(Text(formatHeat(w?['temperature']), style: style)),
        cell(Text(humidity == null ? 'N/A' : '${numText(humidity)}%', style: style)),
        cell(Text(formatHeat(w?['heat_index']), style: style)),
        cell(Text(
          formatUpdated(w?['last_update']),
          style: style.copyWith(color: AppColors.muted),
        )),
        cell(w == null
            ? const DeliveryPill(status: 'No data')
            : DeliveryPill(status: w['status'].toString())),
        cell(SmallActionButton(
          label: _refreshingArea == name ? 'Refreshing...' : 'Refresh now',
          onPressed: _refreshingArea != null ? null : () => _refreshNow(name),
        )),
      ],
    );
  }

  Widget _buildErrorsCard(List<Map<String, dynamic>> areas) {
    final problems = <String>[];
    for (final a in areas) {
      final w = SupabaseService.weatherOf(a);
      if (w == null || w['status'] == 'OK') continue;
      final message = (w['error_message'] ?? '').toString().trim();
      problems.add('${formatDateTime(w['last_update'])} Â· ${a['name']}: '
          '${message.isEmpty ? 'status is ${w['status']}.' : message}');
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Recent API errors',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
          ),
          const SizedBox(height: 8),
          if (problems.isEmpty)
            const Text('No recent API errors.', style: TextStyle(color: AppColors.muted))
          else
            for (final p in problems)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(p, style: const TextStyle(color: AppColors.muted)),
              ),
        ],
      ),
    );
  }
}

