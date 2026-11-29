import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../services/supabase_service.dart';
import '../utils/validators.dart';
import '../widgets/admin_shell.dart';
import '../widgets/app_ui.dart';
import '../widgets/sidebar.dart';

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  static const _pageSize = 8;

  final SupabaseService _service = SupabaseService();
  final _formKey = GlobalKey<FormState>();
  final _messageController = TextEditingController();
  final _scheduleController = TextEditingController();

  late Future<List<Map<String, dynamic>>> _alertsFuture;
  List<Map<String, dynamic>> _areas = [];

  int? _areaChoice; // 0 = all areas
  String? _groupChoice; // 'all' = all user groups
  String? _channel; // 'Push' or 'SMS'
  bool _scheduleMode = false;
  DateTime? _scheduledAt;
  bool _draftAction = false;
  bool _busy = false;
  String? _busyAction; // 'draft' or 'send' for the form buttons
  int? _busyRowId; // alert being sent or deleted from the table
  String? _busyRowKind; // 'send' or 'delete'
  int _page = 0;
  int _epoch = 0; // bumped to rebuild the dropdowns empty after a send

  @override
  void initState() {
    super.initState();
    _alertsFuture = _service.getAlerts();
    _loadAreas();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scheduleController.dispose();
    super.dispose();
  }

  Future<void> _loadAreas() async {
    try {
      final rows = await _service.getAreas();
      if (mounted) setState(() => _areas = rows);
    } catch (_) {
      // The dropdown still offers "All areas"; the history table shows its own error.
    }
  }

  Future<void> _reload() async {
    final next = _service.getAlerts();
    setState(() {
      _alertsFuture = next;
    });
    _loadAreas();
    try {
      await next;
    } catch (_) {
      // The history card shows the error.
    }
  }

  String _areaLabel(int? areaId) {
    if (areaId == null) return 'All areas';
    for (final a in _areas) {
      if ((a['area_id'] as num).toInt() == areaId) return a['name'].toString();
    }
    return 'the selected area';
  }

  // ---------- Form ----------

  Future<void> _pickSchedule() async {
    final now = DateTime.now();
    final initial = (_scheduledAt != null && _scheduledAt!.isAfter(now)) ? _scheduledAt! : now;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 1, now.month, now.day),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
        _scheduledAt ?? now.add(const Duration(hours: 1)),
      ),
    );
    if (time == null || !mounted) return;
    final picked = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    setState(() {
      _scheduledAt = picked;
      _scheduleController.text = formatDateTime(picked.toUtc().toIso8601String());
    });
  }

  void _resetForm() {
    _formKey.currentState?.reset();
    _messageController.clear();
    _scheduleController.clear();
    setState(() {
      _epoch++;
      _areaChoice = null;
      _groupChoice = null;
      _channel = null;
      _scheduleMode = false;
      _scheduledAt = null;
    });
  }

  Future<void> _submit({required bool draft}) async {
    _draftAction = draft;
    final valid = _formKey.currentState!.validate();
    _draftAction = false;
    if (!valid) return;

    final areaId = (_areaChoice == null || _areaChoice == 0) ? null : _areaChoice;
    final group = _groupChoice == 'all' ? null : _groupChoice;
    final areaLabel = _areaLabel(areaId);
    final message = _messageController.text.trim();
    final channel = _channel!;

    late final String status;
    DateTime? when;
    if (draft) {
      status = 'Draft';
      when = _scheduleMode ? _scheduledAt : null;
    } else if (_scheduleMode) {
      status = 'Scheduled';
      when = _scheduledAt;
    } else {
      status = 'Sent';
    }

    if (!draft) {
      final audience = '${channel == 'SMS' ? 'SMS' : 'Push'} alert for '
          '${group == null ? 'all user groups' : '${group}s'} in $areaLabel.';
      final ok = await showConfirmDialog(
        context,
        title: status == 'Scheduled' ? 'Schedule this alert?' : 'Send this alert now?',
        message: status == 'Scheduled'
            ? '$audience It will go out on ${formatDateTime(when!.toUtc().toIso8601String())}.'
            : '$audience Once sent, it can\'t be unsent.',
        confirmLabel: status == 'Scheduled' ? 'Schedule alert' : 'Send alert',
      );
      if (!ok || !mounted) return;
    }

    setState(() {
      _busy = true;
      _busyAction = draft ? 'draft' : 'send';
    });
    try {
      await _service.createManualAlert(
        areaId: areaId,
        targetUserType: group,
        channel: channel,
        message: message,
        status: status,
        scheduledAt: when,
      );
      await _service.logActivity(
        status == 'Draft'
            ? 'Saved alert draft'
            : status == 'Scheduled'
                ? 'Scheduled manual alert'
                : 'Sent manual alert',
        areaLabel,
      );
      if (!mounted) return;
      _snack(status == 'Draft'
          ? 'Draft saved.'
          : status == 'Scheduled'
              ? 'Alert scheduled.'
              : 'Alert sent.');
      _resetForm();
      _page = 0;
      _reload();
    } catch (e) {
      if (mounted) _snack(SupabaseService.errorMessage(e), error: true);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyAction = null;
        });
      }
    }
  }

  Future<void> _sendSaved(Map<String, dynamic> alert) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Send this alert now?',
      message: 'Once sent, it can\'t be unsent.',
      confirmLabel: 'Send alert',
    );
    if (!ok || !mounted) return;
    setState(() {
      _busy = true;
      _busyRowId = (alert['alert_id'] as num).toInt();
      _busyRowKind = 'send';
    });
    try {
      await _service.sendAlertNow((alert['alert_id'] as num).toInt());
      await _service.logActivity('Sent manual alert', _rowAreaLabel(alert));
      if (!mounted) return;
      _snack('Alert sent.');
      _reload();
    } catch (e) {
      if (mounted) _snack(SupabaseService.errorMessage(e), error: true);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyRowId = null;
          _busyRowKind = null;
        });
      }
    }
  }

  Future<void> _deleteSaved(Map<String, dynamic> alert) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete this ${alert['status'].toString().toLowerCase()} alert?',
      message: 'It will not be sent. This can\'t be undone.',
      confirmLabel: 'Delete alert',
      danger: true,
    );
    if (!ok || !mounted) return;
    setState(() {
      _busy = true;
      _busyRowId = (alert['alert_id'] as num).toInt();
      _busyRowKind = 'delete';
    });
    try {
      await _service.deleteUnsentAlert((alert['alert_id'] as num).toInt());
      await _service.logActivity('Deleted alert', _rowAreaLabel(alert));
      if (!mounted) return;
      _snack('Alert deleted.');
      _reload();
    } catch (e) {
      if (mounted) _snack(SupabaseService.errorMessage(e), error: true);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyRowId = null;
          _busyRowKind = null;
        });
      }
    }
  }

  void _snack(String message, {bool error = false}) =>
      showAppSnack(context, message, error: error);

  String _rowAreaLabel(Map<String, dynamic> alert) =>
      alert['areas'] == null ? 'All areas' : SupabaseService.areaName(alert);

  void _viewAlert(Map<String, dynamic> alert) {
    final when = alert['sent_at'] ?? alert['scheduled_at'];
    final group = alert['target_user_type']?.toString().trim();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(' Alert Details'),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Area: '),
              const SizedBox(height: 6),
              Text('User group: '),
              const SizedBox(height: 6),
              Text('Channel:   ·  Status: '),
              const SizedBox(height: 6),
              Text('Timestamp: '),
              const Divider(height: 24),
              const Text('Message', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(alert['message']?.toString() ?? ''),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  // ---------- Build ----------

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      current: AdminPage.alerts,
      title: 'Alert Management',
      subtitle: 'Compose an alert, pick who gets it, then send now or schedule it.',
      onRefresh: _reload,
      builder: (context, profile) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildFormCard(),
            const SizedBox(height: 24),
            _buildHistoryCard(),
          ],
        );
      },
    );
  }

  Widget _buildFormCard() {
    final left = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<int>(
          key: ValueKey('area$_epoch'),
          initialValue: _areaChoice,
          isExpanded: true,
          decoration: appInputDecoration(label: 'Send to area'),
          hint: const Text('Choose an area'),
          items: [
            const DropdownMenuItem<int>(value: 0, child: Text('All areas')),
            for (final a in _areas)
              DropdownMenuItem<int>(
                value: (a['area_id'] as num).toInt(),
                child: Text(a['name'].toString()),
              ),
          ],
          onChanged: (v) => setState(() => _areaChoice = v),
          validator: (v) => v == null ? 'Choose an area.' : null,
        ),
        const SizedBox(height: 14),
        DropdownButtonFormField<String>(
          key: ValueKey('group$_epoch'),
          initialValue: _groupChoice,
          isExpanded: true,
          decoration: appInputDecoration(label: 'User group'),
          hint: const Text('Choose a user group'),
          items: [
            const DropdownMenuItem<String>(value: 'all', child: Text('All user groups')),
            for (final t in SupabaseService.userTypes)
              DropdownMenuItem<String>(value: t, child: Text(t)),
          ],
          onChanged: (v) => setState(() => _groupChoice = v),
          validator: (v) => v == null ? 'Choose a user group.' : null,
        ),
        const SizedBox(height: 14),
        const Text('Channel', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
        FormField<String>(
          validator: (_) => _channel == null ? 'Choose a channel.' : null,
          builder: (state) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                children: [
                  RadioOption(
                    label: 'Push notification',
                    selected: _channel == 'Push',
                    onTap: () {
                      setState(() => _channel = 'Push');
                      state.didChange('Push');
                    },
                  ),
                  RadioOption(
                    label: 'SMS',
                    selected: _channel == 'SMS',
                    onTap: () {
                      setState(() => _channel = 'SMS');
                      state.didChange('SMS');
                    },
                  ),
                ],
              ),
              if (state.hasError)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                    state.errorText!,
                    style: const TextStyle(color: AppColors.red, fontSize: 12.5),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        TextFormField(
          controller: _messageController,
          minLines: 3,
          maxLines: 5,
          onChanged: (_) => setState(() {}),
          decoration: appInputDecoration(
            label: 'Message',
            hint: 'Write the alert people will receive',
          ),
          validator: (v) => validateAlertMessage(v, _channel),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.only(top: 4, right: 4),
            child: Text(
              '${_messageController.text.trim().length}/${alertMessageLimit(_channel)}',
              style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
            ),
          ),
        ),
        const SizedBox(height: 6),
        const Text('When to send', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
        Wrap(
          children: [
            RadioOption(
              label: 'Send now',
              selected: !_scheduleMode,
              onTap: () => setState(() => _scheduleMode = false),
            ),
            RadioOption(
              label: 'Schedule',
              selected: _scheduleMode,
              onTap: () => setState(() => _scheduleMode = true),
            ),
          ],
        ),
      ],
    );

    final right = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: _scheduleController,
          readOnly: true,
          enabled: _scheduleMode,
          onTap: _pickSchedule,
          decoration: appInputDecoration(
            label: 'Schedule date and time',
            hint: _scheduleMode ? 'Pick a date and time' : 'Choose "Schedule" first',
            suffixIcon: const Icon(Icons.schedule),
          ),
          validator: (_) =>
              (_scheduleMode && !_draftAction) ? validateScheduledAt(_scheduledAt) : null,
        ),
        const SizedBox(height: 20),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          runSpacing: 12,
          children: [
            OutlinedButton(
              onPressed: _busy ? null : () => _submit(draft: true),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.ink,
                side: const BorderSide(color: Color(0xFFE3D3C4)),
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
              ),
              child: _busy && _busyAction == 'draft'
                  ? const ButtonSpinner(color: AppColors.ink)
                  : const Text('Save draft'),
            ),
            FilledButton(
              onPressed: _busy ? null : () => _submit(draft: false),
              child: _busy && _busyAction == 'send'
                  ? const ButtonSpinner()
                  : const Text('Send alert'),
            ),
          ],
        ),
      ],
    );

    return AppCard(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Create manual alert',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth >= 900) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: left),
                      const SizedBox(width: 32),
                      Expanded(child: right),
                    ],
                  );
                }
                return Column(children: [left, const SizedBox(height: 20), right]);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryCard() {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Text(
              'Alert history and delivery status',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
            ),
          ),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _alertsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const TableSkeleton();
              }
              if (snapshot.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Error loading alerts: ${SupabaseService.errorMessage(snapshot.error!)}'),
                      const SizedBox(height: 12),
                      OutlinedButton(onPressed: _reload, child: const Text('Try again')),
                    ],
                  ),
                );
              }
              final alerts = snapshot.data ?? [];
              if (alerts.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('No alerts yet.'),
                );
              }
              final lastPage = (alerts.length - 1) ~/ _pageSize;
              final page = math.min(_page, lastPage);
              final start = page * _pageSize;
              final shown = alerts.sublist(start, math.min(alerts.length, start + _pageSize));
              return FadeIn(
                child: Column(
                  children: [
                    _buildTable(shown),
                    PagerBar(
                      page: page,
                      pageSize: _pageSize,
                      total: alerts.length,
                      onPage: (p) => setState(() => _page = p),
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

  Widget _buildTable(List<Map<String, dynamic>> alerts) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.max(constraints.maxWidth, 860.0);
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            child: Table(
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              border: const TableBorder(horizontalInside: BorderSide(color: AppColors.border)),
              columnWidths: const {
                0: FlexColumnWidth(2.2),
                1: FlexColumnWidth(1.2),
                2: FlexColumnWidth(1),
                3: FlexColumnWidth(1.6),
                4: FlexColumnWidth(1.7),
                5: FlexColumnWidth(1.4),
                6: FlexColumnWidth(2),
              },
              children: [
                TableRow(
                  decoration: const BoxDecoration(color: AppColors.tableHeader),
                  children: [
                    for (final t in const [
                      'Date and time',
                      'Type',
                      'Channel',
                      'Area',
                      'Risk level',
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
                for (final a in alerts) _alertRow(a),
              ],
            ),
          ),
        );
      },
    );
  }

  TableRow _alertRow(Map<String, dynamic> alert) {
    Widget cell(Widget child) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: child,
        );
    const style = TextStyle(fontSize: 15, color: AppColors.ink);
    final status = alert['status'].toString();
    final when = alert['sent_at'] ?? alert['scheduled_at'];
    final unsentManual = alert['alert_type'] == 'Manual' && (status == 'Draft' || status == 'Scheduled');

    return TableRow(
      children: [
        cell(Tooltip(
          message: alert['message']?.toString() ?? '',
          child: Text(formatDateTime(when), style: style),
        )),
        cell(Text(alert['alert_type'].toString(), style: style)),
        cell(Text(alert['channel'].toString(), style: style)),
        cell(Text(_rowAreaLabel(alert), style: style)),
        cell(alert['risk_level'] == null
            ? const Text('-', style: style)
            : RiskPill(level: alert['risk_level'].toString())),
        cell(DeliveryPill(status: status)),
        cell(unsentManual
            ? Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SmallActionButton(
                    label: _busyRowId == alert['alert_id'] && _busyRowKind == 'send'
                        ? 'Sending...'
                        : 'Send now',
                    onPressed: _busy ? null : () => _sendSaved(alert),
                  ),
                  SmallActionButton(
                    label: _busyRowId == alert['alert_id'] && _busyRowKind == 'delete'
                        ? 'Deleting...'
                        : 'Delete',
                    danger: true,
                    onPressed: _busy ? null : () => _deleteSaved(alert),
                  ),
                ],
              )
            : SmallActionButton(
                label: 'View',
                onPressed: () => _viewAlert(alert),
              )),
      ],
    );
  }
}
