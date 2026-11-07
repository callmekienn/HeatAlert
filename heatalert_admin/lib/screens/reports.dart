import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../services/supabase_service.dart';
import '../utils/csv.dart';
import '../utils/file_download.dart';
import '../utils/validators.dart';
import '../widgets/admin_shell.dart';
import '../widgets/app_ui.dart';
import '../widgets/sidebar.dart';

const _maxLogRows = 5000;

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  static const _logPageSize = 10;
  static const _activityPageSize = 8;

  final SupabaseService _service = SupabaseService();
  final _fromController = TextEditingController();
  final _toController = TextEditingController();

  // What the person is typing in the filter boxes.
  DateTime? _from;
  DateTime? _to;
  int? _areaId;

  // What the table is currently showing.
  DateTime? _appliedFrom;
  DateTime? _appliedTo;
  int? _appliedAreaId;

  String? _rangeError;
  List<Map<String, dynamic>> _areas = [];
  List<Map<String, dynamic>> _lastLogs = [];
  late Future<List<Map<String, dynamic>>> _logsFuture;
  Future<LogsPage>? _activityFuture;
  int _logPage = 0;
  int _activityPage = 0;
  bool _exporting = false;
  bool _applying = false;

  @override
  void initState() {
    super.initState();
    _logsFuture = _loadLogs();
    _loadAreas();
  }

  @override
  void dispose() {
    _fromController.dispose();
    _toController.dispose();
    super.dispose();
  }

  Future<void> _loadAreas() async {
    try {
      final rows = await _service.getAreas();
      if (mounted) setState(() => _areas = rows);
    } catch (_) {
      // The area filter just stays on "All areas".
    }
  }

  Future<List<Map<String, dynamic>>> _loadLogs() async {
    final rows = await _service.getHeatLogs(
      from: _appliedFrom,
      to: _appliedTo,
      areaId: _appliedAreaId,
      maxRows: _maxLogRows,
    );
    _lastLogs = rows;
    return rows;
  }

  Future<void> _reload() async {
    final next = _loadLogs();
    setState(() {
      _logsFuture = next;
      _activityFuture = null;
    });
    _loadAreas();
    try {
      await next;
    } catch (_) {
      // The table shows the error.
    }
  }

  // ---------- Filters ----------

  Future<void> _pickDate({required bool from}) async {
    final now = DateTime.now();
    final current = from ? _from : _to;
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? now,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (from) {
        _from = picked;
        _fromController.text = formatDate(picked.toIso8601String());
      } else {
        _to = picked;
        _toController.text = formatDate(picked.toIso8601String());
      }
      _rangeError = validateDateRange(_from, _to);
    });
  }

  void _clearDate({required bool from}) {
    setState(() {
      if (from) {
        _from = null;
        _fromController.clear();
      } else {
        _to = null;
        _toController.clear();
      }
      _rangeError = validateDateRange(_from, _to);
    });
  }

  Future<void> _applyFilters() async {
    final error = validateDateRange(_from, _to);
    if (error != null) {
      setState(() => _rangeError = error);
      return;
    }
    _appliedFrom = _from;
    _appliedTo = _to;
    _appliedAreaId = _areaId;
    _logPage = 0;
    final next = _loadLogs();
    setState(() {
      _rangeError = null;
      _logsFuture = next;
      _applying = true;
    });
    try {
      await next;
    } catch (_) {
      // The table shows the error.
    }
    if (mounted) setState(() => _applying = false);
  }

  // ---------- Export ----------

  Future<void> _exportCsv() async {
    if (_lastLogs.isEmpty) {
      _snack('There are no heat logs to export for these filters.', error: true);
      return;
    }
    setState(() => _exporting = true);
    try {
      final csv = buildCsv(
        const ['Date and time', 'Area', 'Temperature (C)', 'Humidity (%)', 'Heat index (C)', 'Risk level'],
        [
          for (final r in _lastLogs)
            [
              csvTimestamp(r['recorded_at']),
              SupabaseService.areaName(r),
              numText(r['temperature']),
              numText(r['humidity']),
              numText(r['heat_index']),
              r['risk_level'] ?? '',
            ],
        ],
      );
      final now = DateTime.now();
      String two(int n) => n.toString().padLeft(2, '0');
      await downloadTextFile('heat_logs_${now.year}-${two(now.month)}-${two(now.day)}.csv', csv);
      if (mounted) _snack('Exported ${formatCount(_lastLogs.length)} heat log rows to CSV.');
    } catch (e) {
      if (mounted) _snack(SupabaseService.errorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _snack(String message, {bool error = false}) =>
      showAppSnack(context, message, error: error);

  // ---------- Build ----------

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      current: AdminPage.logs,
      title: 'Heat data logs, reports and activity logs',
      subtitle: 'Filter heat readings by date and area, then export them to CSV.',
      onRefresh: _reload,
      builder: (context, profile) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildFilters(),
            const SizedBox(height: 20),
            _buildHeatSection(),
            const SizedBox(height: 24),
            _buildActivitySection(profile),
          ],
        );
      },
    );
  }

  Widget _buildFilters() {
    Widget dateField(String label, TextEditingController c, DateTime? value, bool from) {
      return SizedBox(
        width: 210,
        child: TextField(
          controller: c,
          readOnly: true,
          onTap: () => _pickDate(from: from),
          decoration: appInputDecoration(
            label: label,
            hint: 'Any date',
            suffixIcon: value == null
                ? const Icon(Icons.calendar_today_outlined, size: 20)
                : IconButton(
                    tooltip: 'Clear',
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => _clearDate(from: from),
                  ),
          ),
        ),
      );
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 14,
            runSpacing: 14,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              dateField('From', _fromController, _from, true),
              dateField('To', _toController, _to, false),
              SizedBox(
                width: 230,
                child: DropdownButtonFormField<int?>(
                  initialValue: _areaId,
                  isExpanded: true,
                  decoration: appInputDecoration(label: 'Area'),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('All areas')),
                    for (final a in _areas)
                      DropdownMenuItem<int?>(
                        value: (a['area_id'] as num).toInt(),
                        child: Text(a['name'].toString()),
                      ),
                  ],
                  onChanged: (v) => setState(() => _areaId = v),
                ),
              ),
              FilledButton(
                onPressed: _applying ? null : _applyFilters,
                child: _applying ? const ButtonSpinner() : const Text('Apply filters'),
              ),
              OutlinedButton(
                onPressed: _exporting ? null : _exportCsv,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.ink,
                  side: const BorderSide(color: Color(0xFFE3D3C4)),
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
                  textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                child: _exporting
                    ? const ButtonSpinner(color: AppColors.ink)
                    : const Text('Export to CSV'),
              ),
            ],
          ),
          if (_rangeError != null) ...[
            const SizedBox(height: 10),
            Text(_rangeError!, style: const TextStyle(color: AppColors.red, fontWeight: FontWeight.w600)),
          ],
        ],
      ),
    );
  }

  Widget _buildHeatSection() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _logsFuture,
      builder: (context, snapshot) {
        Widget table;
        Widget chart;
        if (snapshot.connectionState == ConnectionState.waiting) {
          table = const TableSkeleton();
          chart = const TableSkeleton(rows: 3);
        } else if (snapshot.hasError) {
          table = Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Error loading heat logs: ${SupabaseService.errorMessage(snapshot.error!)}'),
                const SizedBox(height: 12),
                OutlinedButton(onPressed: _reload, child: const Text('Try again')),
              ],
            ),
          );
          chart = const Text('No chart available.', style: TextStyle(color: AppColors.muted));
        } else {
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) {
            table = const Padding(
              padding: EdgeInsets.all(20),
              child: Text('No heat readings match these filters.'),
            );
          } else {
            final lastPage = (rows.length - 1) ~/ _logPageSize;
            final page = math.min(_logPage, lastPage);
            final start = page * _logPageSize;
            final shown = rows.sublist(start, math.min(rows.length, start + _logPageSize));
            table = FadeIn(
              child: Column(
              children: [
                _buildHeatTable(shown),
                PagerBar(
                  page: page,
                  pageSize: _logPageSize,
                  total: rows.length,
                  onPage: (p) => setState(() => _logPage = p),
                ),
                if (rows.length >= _maxLogRows)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: Text(
                      'Showing the latest ${formatCount(_maxLogRows)} readings. Narrow the dates to see older ones.',
                      style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
                    ),
                  ),
              ],
            ),
            );
          }
          chart = FadeIn(child: _DailyAverageChart(rows: rows));
        }

        final tableCard = AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Text(
                  'Heat data logs',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
                ),
              ),
              table,
            ],
          ),
        );
        final chartCard = AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Average heat index per day',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
              ),
              const SizedBox(height: 4),
              const Text(
                'Last 7 days with readings, for the current filters.',
                style: TextStyle(fontSize: 13, color: AppColors.muted),
              ),
              const SizedBox(height: 16),
              chart,
            ],
          ),
        );

        return LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 1100) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: tableCard),
                  const SizedBox(width: 24),
                  SizedBox(width: 380, child: chartCard),
                ],
              );
            }
            return Column(children: [tableCard, const SizedBox(height: 24), chartCard]);
          },
        );
      },
    );
  }

  TableRow _headerRow(List<String> titles) {
    return TableRow(
      decoration: const BoxDecoration(color: AppColors.tableHeader),
      children: [
        for (final t in titles)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
    );
  }

  Widget _buildHeatTable(List<Map<String, dynamic>> rows) {
    Widget cell(Widget child) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: child,
        );
    const style = TextStyle(fontSize: 15, color: AppColors.ink);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.max(constraints.maxWidth, 720.0);
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            child: Table(
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              border: const TableBorder(horizontalInside: BorderSide(color: AppColors.border)),
              columnWidths: const {
                0: FlexColumnWidth(2.2),
                1: FlexColumnWidth(1.8),
                2: FlexColumnWidth(1.3),
                3: FlexColumnWidth(1.1),
                4: FlexColumnWidth(1.2),
                5: FlexColumnWidth(1.8),
              },
              children: [
                _headerRow(const [
                  'Date and time',
                  'Area',
                  'Temperature',
                  'Humidity',
                  'Heat index',
                  'Risk level',
                ]),
                for (final r in rows)
                  TableRow(
                    children: [
                      cell(Text(formatDateTime(r['recorded_at']), style: style)),
                      cell(Text(SupabaseService.areaName(r), style: style)),
                      cell(Text(formatHeat(r['temperature']), style: style)),
                      cell(Text(r['humidity'] == null ? 'N/A' : '${numText(r['humidity'])}%', style: style)),
                      cell(Text(formatHeat(r['heat_index']), style: style)),
                      cell(RiskPill(level: r['risk_level']?.toString())),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildActivitySection(AdminProfile profile) {
    const heading = Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 12),
      child: Text(
        'Activity logs',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
      ),
    );

    if (!profile.isAdmin) {
      return const AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            heading,
            Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Text(
                'Activity logs can only be viewed by admins.',
                style: TextStyle(color: AppColors.muted),
              ),
            ),
          ],
        ),
      );
    }

    _activityFuture ??= _service.getActivityLogs(page: _activityPage, pageSize: _activityPageSize);
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading,
          FutureBuilder<LogsPage>(
            future: _activityFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const TableSkeleton(rows: 3);
              }
              if (snapshot.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text('Error loading activity logs: ${SupabaseService.errorMessage(snapshot.error!)}'),
                );
              }
              final data = snapshot.data!;
              if (data.rows.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 20),
                  child: Text('No activity recorded yet.'),
                );
              }
              return Column(
                children: [
                  _buildActivityTable(data.rows),
                  PagerBar(
                    page: _activityPage,
                    pageSize: _activityPageSize,
                    total: data.total,
                    onPage: (p) => setState(() {
                      _activityPage = p;
                      _activityFuture =
                          _service.getActivityLogs(page: p, pageSize: _activityPageSize);
                    }),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 0, 20, 14),
                    child: Text(
                      'Old activity logs are cleaned automatically.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildActivityTable(List<Map<String, dynamic>> rows) {
    Widget cell(Widget child) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: child,
        );
    const style = TextStyle(fontSize: 15, color: AppColors.ink);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.max(constraints.maxWidth, 720.0);
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            child: Table(
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              border: const TableBorder(horizontalInside: BorderSide(color: AppColors.border)),
              columnWidths: const {
                0: FlexColumnWidth(2),
                1: FlexColumnWidth(2.4),
                2: FlexColumnWidth(2.2),
                3: FlexColumnWidth(2),
              },
              children: [
                _headerRow(const ['Time', 'Admin', 'Action', 'Target']),
                for (final r in rows)
                  TableRow(
                    children: [
                      cell(Text(formatDateTime(r['created_at']), style: style)),
                      cell(Text(SupabaseService.embeddedEmail(r) ?? 'Unknown', style: style)),
                      cell(Text(r['action'].toString(), style: style)),
                      cell(Text((r['target'] ?? '-').toString(), style: style)),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Bars of the average heat index for the last 7 days that have readings.
class _DailyAverageChart extends StatelessWidget {
  final List<Map<String, dynamic>> rows;

  const _DailyAverageChart({required this.rows});

  @override
  Widget build(BuildContext context) {
    final sums = <DateTime, double>{};
    final counts = <DateTime, int>{};
    for (final r in rows) {
      final t = DateTime.tryParse(r['recorded_at']?.toString() ?? '')?.toLocal();
      final v = num.tryParse(r['heat_index']?.toString() ?? '');
      if (t == null || v == null) continue;
      final day = DateTime(t.year, t.month, t.day);
      sums[day] = (sums[day] ?? 0) + v.toDouble();
      counts[day] = (counts[day] ?? 0) + 1;
    }
    if (sums.isEmpty) {
      return const Text('No data to chart.', style: TextStyle(color: AppColors.muted));
    }

    final days = sums.keys.toList()..sort();
    final shown = days.length > 7 ? days.sublist(days.length - 7) : days;
    final averages = [for (final d in shown) sums[d]! / counts[d]!];
    final top = averages.reduce(math.max);
    const barArea = 140.0;

    return SizedBox(
      height: barArea + 44,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < shown.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      averages[i].toStringAsFixed(1),
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      height: math.max(4.0, barArea * (top <= 0 ? 0 : averages[i] / top)),
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      formatShortDate(shown[i]),
                      style: const TextStyle(fontSize: 10.5, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
