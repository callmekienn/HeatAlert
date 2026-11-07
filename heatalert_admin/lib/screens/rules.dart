import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/supabase_service.dart';
import '../utils/validators.dart';
import '../widgets/admin_shell.dart';
import '../widgets/app_ui.dart';
import '../widgets/sidebar.dart';

class RulesScreen extends StatefulWidget {
  const RulesScreen({super.key});

  @override
  State<RulesScreen> createState() => _RulesScreenState();
}

class _RulesScreenState extends State<RulesScreen> {
  final SupabaseService _service = SupabaseService();
  final _formKey = GlobalKey<FormState>();
  final _intervalController = TextEditingController();
  final _startController = TextEditingController();
  final _endController = TextEditingController();
  final _adviceController = TextEditingController();

  late Future<List<Map<String, dynamic>>> _rulesFuture;
  Map<String, dynamic>? _editing;
  TimeOfDay? _start;
  TimeOfDay? _end;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _rulesFuture = _service.getRecommendations();
  }

  @override
  void dispose() {
    _intervalController.dispose();
    _startController.dispose();
    _endController.dispose();
    _adviceController.dispose();
    super.dispose();
  }

  void _reload() {
  final next = _service.getRecommendations();
  setState(() {
    _rulesFuture = next;
  });
}

  // ---------- Form ----------

  void _startEdit(Map<String, dynamic> rule) {
    setState(() {
      _editing = rule;
      _start = parseSqlTime(rule['safe_start_time']);
      _end = parseSqlTime(rule['safe_end_time']);
    });
    _formKey.currentState?.reset();
    _intervalController.text = rule['hydration_interval_minutes'].toString();
    _startController.text = _start == null ? '' : formatTimeOfDay(_start!);
    _endController.text = _end == null ? '' : formatTimeOfDay(_end!);
    _adviceController.text = (rule['default_advice'] ?? '').toString();
  }

  void _cancelEdit() {
    setState(() {
      _editing = null;
      _start = null;
      _end = null;
    });
    _formKey.currentState?.reset();
    _intervalController.clear();
    _startController.clear();
    _endController.clear();
    _adviceController.clear();
  }

  Future<void> _pickTime({required bool start}) async {
    final current = start ? _start : _end;
    final picked = await showTimePicker(
      context: context,
      initialTime: current ?? const TimeOfDay(hour: 6, minute: 0),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (start) {
        _start = picked;
        _startController.text = formatTimeOfDay(picked);
      } else {
        _end = picked;
        _endController.text = formatTimeOfDay(picked);
      }
    });
    _formKey.currentState?.validate();
  }

  String? _validateStart(String? _) => _start == null ? 'Choose a start time.' : null;

  String? _validateEnd(String? _) {
    if (_end == null) return 'Choose an end time.';
    if (_start != null) {
      final s = _start!.hour * 60 + _start!.minute;
      final e = _end!.hour * 60 + _end!.minute;
      if (e <= s) return 'Must be after start.';
    }
    return null;
  }

  Future<void> _save() async {
    final rule = _editing;
    if (rule == null || !_formKey.currentState!.validate()) return;

    setState(() => _busy = true);
    try {
      await _service.updateRecommendation(
        id: (rule['recommend_id'] as num).toInt(),
        hydrationMinutes: int.parse(_intervalController.text.trim()),
        safeStart: toSqlTime(_start!),
        safeEnd: toSqlTime(_end!),
        advice: _adviceController.text.trim(),
      );
      await _service.logActivity(
        'Updated recommendation rule',
        '${rule['risk_level']} / ${rule['user_type']}',
      );
      if (!mounted) return;
      _snack('Rule saved.');
      _cancelEdit();
      _reload();
    } catch (e) {
      if (mounted) _snack(SupabaseService.errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // ---------- Build ----------

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      current: AdminPage.rules,
      title: 'Hydration and safe-hours recommendation rules',
      subtitle: 'The AI uses these guidelines when it writes water reminders '
          'and safer travel times for each user type.',
      adminOnly: true,
      onRefresh: _reload,
      builder: (context, profile) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTableCard(),
            const SizedBox(height: 24),
            _buildEditCard(),
          ],
        );
      },
    );
  }

  Widget _buildTableCard() {
    return AppCard(
      padding: EdgeInsets.zero,
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _rulesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Padding(
              padding: EdgeInsets.all(48),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Error loading rules: ${SupabaseService.errorMessage(snapshot.error!)}'),
                  const SizedBox(height: 12),
                  OutlinedButton(onPressed: _reload, child: const Text('Try again')),
                ],
              ),
            );
          }
          final rules = snapshot.data ?? [];
          if (rules.isEmpty) {
            return const Padding(
              padding: EdgeInsets.all(20),
              child: Text('No recommendation rules found.'),
            );
          }
          return LayoutBuilder(
            builder: (context, constraints) {
              final width = math.max(constraints.maxWidth, 1000.0);
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: width,
                  child: Table(
                    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                    border: const TableBorder(
                      horizontalInside: BorderSide(color: AppColors.border),
                    ),
                    columnWidths: const {
                      0: FlexColumnWidth(1.8),
                      1: FlexColumnWidth(1.8),
                      2: FlexColumnWidth(1.4),
                      3: FlexColumnWidth(1.3),
                      4: FlexColumnWidth(1.3),
                      5: FlexColumnWidth(3.6),
                      6: FlexColumnWidth(1.1),
                    },
                    children: [
                      _headerRow([
                        'Risk level',
                        'User type',
                        'Hydration interval (min)',
                        'Safe start time',
                        'Safe end time',
                        'Default advice',
                        'Actions',
                      ]),
                      for (final r in rules) _ruleRow(r),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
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
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
                color: AppColors.muted,
              ),
            ),
          ),
      ],
    );
  }

  TableRow _ruleRow(Map<String, dynamic> rule) {
    Widget cell(Widget child) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: child,
        );
    const body = TextStyle(fontSize: 15);
    final selected = _editing != null && _editing!['recommend_id'] == rule['recommend_id'];

    return TableRow(
      decoration: BoxDecoration(color: selected ? const Color(0xFFFFF7EF) : null),
      children: [
        cell(Align(
          alignment: Alignment.centerLeft,
          child: RiskPill(level: rule['risk_level']?.toString()),
        )),
        cell(Text(rule['user_type'].toString(), style: body)),
        cell(Text(rule['hydration_interval_minutes'].toString(), style: body)),
        cell(Text(formatSqlTime(rule['safe_start_time']), style: body)),
        cell(Text(formatSqlTime(rule['safe_end_time']), style: body)),
        cell(Text(
          (rule['default_advice'] ?? '').toString(),
          style: const TextStyle(fontSize: 14, color: AppColors.muted, height: 1.35),
        )),
        cell(Align(
          alignment: Alignment.centerLeft,
          child: SmallActionButton(
            label: 'Edit',
            onPressed: _busy ? null : () => _startEdit(rule),
          ),
        )),
      ],
    );
  }

  Widget _buildEditCard() {
    final rule = _editing;

    return AppCard(
      child: rule == null
          ? const Row(
              children: [
                Icon(Icons.edit_note, color: AppColors.muted),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Choose Edit on a rule above to change its hydration interval, '
                    'safe hours or default advice.',
                    style: TextStyle(color: AppColors.muted),
                  ),
                ),
              ],
            )
          : Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text(
                        'Edit rule',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
                      ),
                      RiskPill(level: rule['risk_level']?.toString()),
                      Text(
                        rule['user_type'].toString(),
                        style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      SizedBox(
                        width: 220,
                        child: TextFormField(
                          controller: _intervalController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          decoration: appInputDecoration(label: 'Hydration interval (minutes)', hint: '30'),
                          validator: validateHydrationInterval,
                        ),
                      ),
                      SizedBox(
                        width: 200,
                        child: TextFormField(
                          controller: _startController,
                          readOnly: true,
                          onTap: () => _pickTime(start: true),
                          decoration: appInputDecoration(
                            label: 'Safe start time',
                            suffixIcon: const Icon(Icons.access_time),
                          ),
                          validator: _validateStart,
                        ),
                      ),
                      SizedBox(
                        width: 200,
                        child: TextFormField(
                          controller: _endController,
                          readOnly: true,
                          onTap: () => _pickTime(start: false),
                          decoration: appInputDecoration(
                            label: 'Safe end time',
                            suffixIcon: const Icon(Icons.access_time),
                          ),
                          validator: _validateEnd,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _adviceController,
                    minLines: 2,
                    maxLines: 4,
                    maxLength: 300,
                    decoration: appInputDecoration(
                      label: 'Default advice (if AI fails)',
                      hint: 'e.g. Take shaded breaks',
                    ),
                    validator: validateAdvice,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      OutlinedButton(
                        onPressed: _busy ? null : _cancelEdit,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.ink,
                          side: const BorderSide(color: Color(0xFFE3D3C4)),
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
                          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        onPressed: _busy ? null : _save,
                        child: _busy
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Text('Save rule'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }
}
