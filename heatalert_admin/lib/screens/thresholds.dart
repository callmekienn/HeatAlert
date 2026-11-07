import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/supabase_service.dart';
import '../utils/validators.dart';
import '../widgets/admin_shell.dart';
import '../widgets/app_ui.dart';
import '../widgets/sidebar.dart';

class ThresholdsScreen extends StatefulWidget {
  const ThresholdsScreen({super.key});

  @override
  State<ThresholdsScreen> createState() => _ThresholdsScreenState();
}

class _ThresholdsScreenState extends State<ThresholdsScreen> {
  // Official PAGASA heat index categories (same as the seeded defaults).
  static const _defaultMin = {
    'Caution': '27',
    'Extreme Caution': '33',
    'Danger': '42',
    'Extreme Danger': '52',
  };
  static const _defaultMax = {
    'Caution': '32',
    'Extreme Caution': '41',
    'Danger': '51',
  };
  static final String _lastLevel = riskLevels.last;

  final SupabaseService _service = SupabaseService();
  final Map<String, TextEditingController> _minC = {
    for (final l in riskLevels) l: TextEditingController(),
  };
  final Map<String, TextEditingController> _maxC = {
    for (final l in riskLevels) l: TextEditingController(),
  };
  final Map<String, String> _description = {};
  final Map<String, String> _savedMin = {};
  final Map<String, String> _savedMax = {};

  bool _loading = true;
  bool _saving = false;
  String? _error;
  String? _updatedAt;
  String? _updatedBy;

  @override
  void initState() {
    super.initState();
    for (final c in [..._minC.values, ..._maxC.values]) {
      c.addListener(_onFieldChanged);
    }
    _load();
  }

  @override
  void dispose() {
    for (final c in [..._minC.values, ..._maxC.values]) {
      c.dispose();
    }
    super.dispose();
  }

  void _onFieldChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await _service.getThresholds();
      String? latestAt;
      String? latestBy;
      for (final r in rows) {
        final level = r['risk_level'].toString();
        if (!riskLevels.contains(level)) continue;
        _savedMin[level] = numText(r['min_heat_index']);
        _savedMax[level] = numText(r['max_heat_index']);
        _minC[level]!.text = _savedMin[level]!;
        _maxC[level]!.text = _savedMax[level]!;
        _description[level] = (r['description'] ?? '').toString();

        final at = r['updated_at']?.toString();
        if (at != null && (latestAt == null || at.compareTo(latestAt) > 0)) {
          latestAt = at;
          latestBy = SupabaseService.embeddedEmail(r);
        }
      }
      if (!mounted) return;
      setState(() {
        _updatedAt = latestAt;
        _updatedBy = latestBy;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = SupabaseService.errorMessage(e);
      });
    }
  }

  // ---------- Validation / change tracking ----------

  List<ThresholdDraft> _drafts() => [
        for (final l in riskLevels)
          ThresholdDraft(l, _minC[l]!.text, l == _lastLevel ? null : _maxC[l]!.text),
      ];

  List<String> get _problems => validateThresholds(_drafts());

  bool _changed(String level) {
    final minChanged = parseDecimal(_minC[level]!.text) != parseDecimal(_savedMin[level]);
    if (level == _lastLevel) return minChanged;
    return minChanged || parseDecimal(_maxC[level]!.text) != parseDecimal(_savedMax[level]);
  }

  bool get _hasChanges => riskLevels.any(_changed);

  // ---------- Actions ----------

  Future<void> _resetToDefaults() async {
    final ok = await showConfirmDialog(
      context,
      title: 'Reset to defaults?',
      message: 'The fields will show the default PAGASA ranges. Nothing changes '
          'until you click Save changes.',
      confirmLabel: 'Reset',
    );
    if (!ok || !mounted) return;
    for (final l in riskLevels) {
      _minC[l]!.text = _defaultMin[l]!;
      _maxC[l]!.text = _defaultMax[l] ?? '';
    }
    _snack('Default ranges loaded. Click Save changes to apply them.');
  }

  Future<void> _save() async {
    if (_problems.isNotEmpty || !_hasChanges) return;

    final ok = await showConfirmDialog(
      context,
      title: 'Save new thresholds?',
      message: 'These ranges decide when alerts are triggered. The change applies '
          'to the heat check and automatic alerts.',
      confirmLabel: 'Save thresholds',
    );
    if (!ok || !mounted) return;

    final changedLevels = riskLevels.where(_changed).toList();
    setState(() => _saving = true);
    try {
      await _service.saveThresholds([
        for (final l in riskLevels)
          {
            'risk_level': l,
            'min_heat_index': parseDecimal(_minC[l]!.text)!,
            'max_heat_index': l == _lastLevel ? null : parseDecimal(_maxC[l]!.text)!,
            'description': _description[l] ?? '',
          },
      ]);
      for (final l in changedLevels) {
        await _service.logActivity('Updated threshold', '$l level');
      }
      if (!mounted) return;
      _snack('Thresholds saved.');
      await _load();
    } catch (e) {
      if (mounted) _snack(SupabaseService.errorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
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
      current: AdminPage.thresholds,
      title: 'Heat risk threshold management',
      subtitle: 'Heat index levels (in °C) based on the PAGASA heat index '
          'categories. Changes apply to the heat check and automatic alerts.',
      adminOnly: true,
      onRefresh: _load,
      builder: (context, profile) {
        if (_loading) {
          return const Padding(
            padding: EdgeInsets.all(48),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (_error != null) {
          return AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Error loading thresholds: $_error'),
                const SizedBox(height: 12),
                OutlinedButton(onPressed: _load, child: const Text('Try again')),
              ],
            ),
          );
        }
        return _buildBody();
      },
    );
  }

  Widget _buildBody() {
    final problems = _problems;
    final valid = problems.isEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildScalePreview(),
        const SizedBox(height: 20),
        _buildTable(),
        const SizedBox(height: 20),
        _buildValidationBanner(problems),
        const SizedBox(height: 20),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton(
              onPressed: (!valid || !_hasChanges || _saving) ? null : _save,
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Save changes'),
            ),
            OutlinedButton(
              onPressed: _saving ? null : _resetToDefaults,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.ink,
                side: const BorderSide(color: Color(0xFFE3D3C4)),
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
                textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              child: const Text('Reset to defaults'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        _buildLastUpdated(),
      ],
    );
  }

  Widget _buildScalePreview() {
    const colors = [Color(0xFFFACC15), Color(0xFFFB923C), Color(0xFFDC2626), Color(0xFF6B1D3F)];
    const flexes = [26, 39, 43, 35];

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Risk scale preview',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < riskLevels.length; i++)
                Expanded(
                  flex: flexes[i],
                  child: Padding(
                    padding: EdgeInsets.only(right: i < riskLevels.length - 1 ? 8 : 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: 10,
                          decoration: BoxDecoration(
                            color: colors[i],
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _scaleLabel(i),
                          style: TextStyle(fontWeight: FontWeight.w800, color: colors[i] == colors[0] ? const Color(0xFFA16207) : colors[i]),
                        ),
                        Text(
                          riskLevels[i],
                          style: const TextStyle(fontSize: 13, color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _scaleLabel(int i) {
    final level = riskLevels[i];
    final text = _minC[level]!.text.trim();
    final shown = text.isEmpty ? '—' : '$text°C';
    return level == _lastLevel && text.isNotEmpty ? '$shown+' : shown;
  }

  Widget _buildTable() {
    return AppCard(
      padding: EdgeInsets.zero,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: constraints.maxWidth < 760 ? 760 : constraints.maxWidth,
              child: Table(
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                border: const TableBorder(
                  horizontalInside: BorderSide(color: AppColors.border),
                ),
                columnWidths: const {
                  0: FlexColumnWidth(2),
                  1: FlexColumnWidth(1.6),
                  2: FlexColumnWidth(1.6),
                  3: FlexColumnWidth(3.4),
                },
                children: [
                  TableRow(
                    decoration: const BoxDecoration(color: AppColors.tableHeader),
                    children: [
                      for (final t in [
                        'Risk level',
                        'Minimum heat index (°C)',
                        'Maximum heat index (°C)',
                        'Description',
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
                  for (final level in riskLevels) _levelRow(level),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  TableRow _levelRow(String level) {
    Widget cell(Widget child) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: child,
        );
    final isLast = level == _lastLevel;

    return TableRow(
      children: [
        cell(Align(alignment: Alignment.centerLeft, child: RiskPill(level: level))),
        cell(_heatField(_minC[level]!, 'Minimum for $level')),
        cell(isLast
            ? const Text('and above', style: TextStyle(fontSize: 15, color: AppColors.muted))
            : _heatField(_maxC[level]!, 'Maximum for $level')),
        cell(Text(
          _description[level] ?? '',
          style: const TextStyle(fontSize: 14, color: AppColors.muted, height: 1.35),
        )),
      ],
    );
  }

  Widget _heatField(TextEditingController controller, String semanticLabel) {
    return Align(
      alignment: Alignment.centerLeft,
      child: SizedBox(
        width: 120,
        child: Semantics(
          label: semanticLabel,
          child: TextField(
            controller: controller,
            enabled: !_saving,
            textAlign: TextAlign.center,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            decoration: appInputDecoration().copyWith(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildValidationBanner(List<String> problems) {
    final valid = problems.isEmpty;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: valid ? const Color(0xFFDCFCE7) : AppColors.redLight,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            valid ? Icons.check_circle_outline : Icons.error_outline,
            color: valid ? AppColors.greenDark : AppColors.red,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: valid
                ? const Text(
                    'Ranges are valid and do not overlap.',
                    style: TextStyle(color: AppColors.greenDark, fontWeight: FontWeight.w600),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final p in problems)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            p,
                            style: const TextStyle(color: AppColors.red, fontWeight: FontWeight.w600),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildLastUpdated() {
    final text = _updatedAt == null
        ? 'No changes recorded yet.'
        : '${formatDate(_updatedAt)}, ${formatTime(_updatedAt)}'
            '${_updatedBy != null ? ' by $_updatedBy' : ''}';

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Last updated',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
          ),
          const SizedBox(height: 6),
          Text(text, style: const TextStyle(fontSize: 15, color: AppColors.muted)),
        ],
      ),
    );
  }
}
