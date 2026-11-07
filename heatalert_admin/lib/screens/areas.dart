import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/supabase_service.dart';
import '../utils/validators.dart';
import '../widgets/admin_shell.dart';
import '../widgets/app_ui.dart';
import '../widgets/sidebar.dart';

class AreasScreen extends StatefulWidget {
  const AreasScreen({super.key});

  @override
  State<AreasScreen> createState() => _AreasScreenState();
}

class _AreasScreenState extends State<AreasScreen> {
  final SupabaseService _service = SupabaseService();
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _latController = TextEditingController();
  final _lngController = TextEditingController();
  final _radiusController = TextEditingController();

  late Future<List<Map<String, dynamic>>> _areasFuture;
  List<Map<String, dynamic>> _areas = [];
  Map<String, dynamic>? _editing;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _areasFuture = _loadAreas();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _latController.dispose();
    _lngController.dispose();
    _radiusController.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _loadAreas() async {
    final rows = await _service.getAreas();
    _areas = rows;
    return rows;
  }

  void _reload() {
  final next = _loadAreas();
  setState(() {
    _areasFuture = next;
  });
}

  // ---------- Form ----------

  void _startEdit(Map<String, dynamic> area) {
    setState(() {
      _editing = area;
      _nameController.text = area['name'].toString();
      _latController.text = formatCoord(area['latitude']);
      _lngController.text = formatCoord(area['longitude']);
      _radiusController.text = numText(area['radius_km']);
    });
    _formKey.currentState?.reset();
    _nameController.text = area['name'].toString();
    _latController.text = formatCoord(area['latitude']);
    _lngController.text = formatCoord(area['longitude']);
    _radiusController.text = numText(area['radius_km']);
  }

  void _clearForm() {
    setState(() => _editing = null);
    _formKey.currentState?.reset();
    _nameController.clear();
    _latController.clear();
    _lngController.clear();
    _radiusController.clear();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final editingId = _editing == null ? null : (_editing!['area_id'] as num).toInt();
    final name = _nameController.text.trim();

    setState(() => _busy = true);
    try {
      await _service.saveArea(
        areaId: editingId,
        name: name,
        latitude: parseDecimal(_latController.text)!,
        longitude: parseDecimal(_lngController.text)!,
        radiusKm: parseDecimal(_radiusController.text)!,
      );
      await _service.logActivity(editingId == null ? 'Added area' : 'Edited area', name);
      if (!mounted) return;
      _snack(editingId == null ? 'Area added.' : 'Area updated.');
      _clearForm();
      _reload();
    } catch (e) {
      if (mounted) _snack(SupabaseService.errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(Map<String, dynamic> area) async {
    final name = area['name'].toString();
    final ok = await showConfirmDialog(
      context,
      title: 'Remove $name?',
      message: 'This also deletes the cached weather and heat logs for this area. '
          'Users and alerts linked to it will be left without an area. This can\'t be undone.',
      confirmLabel: 'Remove area',
      danger: true,
    );
    if (!ok || !mounted) return;

    setState(() => _busy = true);
    try {
      await _service.deleteArea((area['area_id'] as num).toInt());
      await _service.logActivity('Removed area', name);
      if (!mounted) return;
      _snack('Area removed.');
      if (_editing != null && _editing!['area_id'] == area['area_id']) _clearForm();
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
      current: AdminPage.areas,
      title: 'Area Management',
      subtitle: 'Changes here update which areas the weather cache covers.',
      adminOnly: true,
      onRefresh: _reload,
      builder: (context, profile) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 1000;
            if (wide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _buildTableCard()),
                  const SizedBox(width: 24),
                  SizedBox(width: 380, child: _buildFormCard()),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildTableCard(),
                const SizedBox(height: 24),
                _buildFormCard(),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildTableCard() {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Text(
              'Covered areas (used for weather caching)',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
            ),
          ),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _areasFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Error loading areas: ${SupabaseService.errorMessage(snapshot.error!)}'),
                      const SizedBox(height: 12),
                      OutlinedButton(onPressed: _reload, child: const Text('Try again')),
                    ],
                  ),
                );
              }
              final areas = snapshot.data ?? [];
              if (areas.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('No covered areas yet. Add one using the form.'),
                );
              }
              return _buildTable(areas);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTable(List<Map<String, dynamic>> areas) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.max(constraints.maxWidth, 640.0);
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
                0: FlexColumnWidth(2.2),
                1: FlexColumnWidth(1.4),
                2: FlexColumnWidth(1.4),
                3: FlexColumnWidth(1.8),
                4: FlexColumnWidth(2.2),
              },
              children: [
                _headerRow(['Area', 'Latitude', 'Longitude', 'Last weather update', 'Actions']),
                for (final a in areas) _areaRow(a),
              ],
            ),
          ),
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
    );
  }

  TableRow _areaRow(Map<String, dynamic> area) {
    Widget cell(Widget child) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: child,
        );
    final selected = _editing != null && _editing!['area_id'] == area['area_id'];

    return TableRow(
      decoration: BoxDecoration(color: selected ? const Color(0xFFFFF7EF) : null),
      children: [
        cell(Row(
          children: [
            const Icon(Icons.location_on_outlined, size: 20, color: AppColors.accent),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                area['name'].toString(),
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.ink),
              ),
            ),
          ],
        )),
        cell(Text(formatCoord(area['latitude']), style: const TextStyle(fontSize: 15))),
        cell(Text(formatCoord(area['longitude']), style: const TextStyle(fontSize: 15))),
        cell(Text(
          formatUpdated(SupabaseService.lastWeatherUpdate(area)),
          style: const TextStyle(fontSize: 15, color: AppColors.muted),
        )),
        cell(Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            SmallActionButton(
              label: 'Edit',
              onPressed: _busy ? null : () => _startEdit(area),
            ),
            SmallActionButton(
              label: 'Remove',
              danger: true,
              onPressed: _busy ? null : () => _remove(area),
            ),
          ],
        )),
      ],
    );
  }

  Widget _buildFormCard() {
    final editing = _editing != null;
    final coordFormatter = FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\-]'));

    return AppCard(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Add or edit area',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nameController,
              textInputAction: TextInputAction.next,
              decoration: appInputDecoration(label: 'Area name', hint: 'Enter area name'),
              validator: (v) => validateAreaName(
                v,
                existingNames: _areas
                    .where((a) => !editing || a['area_id'] != _editing!['area_id'])
                    .map((a) => a['name'].toString()),
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _latController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              inputFormatters: [coordFormatter],
              textInputAction: TextInputAction.next,
              decoration: appInputDecoration(label: 'Latitude', hint: '14.0000'),
              validator: validateLatitude,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _lngController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              inputFormatters: [coordFormatter],
              textInputAction: TextInputAction.next,
              decoration: appInputDecoration(label: 'Longitude', hint: '121.0000'),
              validator: validateLongitude,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _radiusController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
              onFieldSubmitted: (_) => _busy ? null : _save(),
              decoration: appInputDecoration(label: 'Coverage radius (km)', hint: '5'),
              validator: validateRadius,
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy ? null : _clearForm,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.ink,
                      side: const BorderSide(color: Color(0xFFE3D3C4)),
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(vertical: 18),
                    ),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _busy ? null : _save,
                    child: _busy
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Text('Save area'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
