import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../services/supabase_service.dart';
import '../widgets/admin_shell.dart';
import '../widgets/app_ui.dart';
import '../widgets/sidebar.dart';

class UsersScreen extends StatefulWidget {
  const UsersScreen({super.key});

  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  static const int _pageSize = 9;

  final SupabaseService _service = SupabaseService();
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;

  String? _userType;
  String? _status;
  int _page = 0;
  bool _busy = false;
  late Future<UsersPage> _usersFuture;

  @override
  void initState() {
    super.initState();
    _usersFuture = _fetchUsers();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<UsersPage> _fetchUsers() async {
    Future<UsersPage> load() => _service.getUsers(
          search: _searchController.text,
          userType: _userType,
          status: _status,
          page: _page,
          pageSize: _pageSize,
        );

    var result = await load();
    // The last user of the last page may have just been removed.
    if (result.rows.isEmpty && _page > 0 && result.total > 0) {
      _page = (result.total - 1) ~/ _pageSize;
      result = await load();
    }
    return result;
  }

  void _reload({bool resetPage = false}) {
    setState(() {
      if (resetPage) _page = 0;
      _usersFuture = _fetchUsers();
    });
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) _reload(resetPage: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      current: AdminPage.users,
      title: 'User Management',
      subtitle: 'Search, review and manage accounts.',
      onRefresh: _reload,
      builder: (context, profile) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildFilters(),
            const SizedBox(height: 16),
            AppCard(
              padding: EdgeInsets.zero,
              child: FutureBuilder<UsersPage>(
                future: _usersFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(48),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError) {
                    return Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Error loading users: ${snapshot.error}'),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed: _reload,
                            child: const Text('Try again'),
                          ),
                        ],
                      ),
                    );
                  }
                  final page = snapshot.data!;
                  if (page.rows.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(48),
                      child: Center(child: Text('No users found.')),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildTable(page.rows, profile.isAdmin),
                      _buildPagination(page),
                    ],
                  );
                },
              ),
            ),
            if (!profile.isAdmin)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                  'Only admins can edit, deactivate or delete accounts.',
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
          ],
        );
      },
    );
  }

  // ---------- Search + filters ----------

  Widget _buildFilters() {
    return Wrap(
      spacing: 16,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 420,
          child: TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            decoration: _filterDecoration().copyWith(
              hintText: 'Search name or email',
              prefixIcon: const Icon(Icons.search, color: AppColors.muted),
            ),
          ),
        ),
        SizedBox(
          width: 220,
          child: DropdownButtonFormField<String?>(
            initialValue: _userType,
            isExpanded: true,
            decoration: _filterDecoration(),
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('All user types')),
              for (final t in SupabaseService.userTypes)
                DropdownMenuItem<String?>(value: t, child: Text(t)),
            ],
            onChanged: (v) {
              _userType = v;
              _reload(resetPage: true);
            },
          ),
        ),
        SizedBox(
          width: 180,
          child: DropdownButtonFormField<String?>(
            initialValue: _status,
            isExpanded: true,
            decoration: _filterDecoration(),
            items: const [
              DropdownMenuItem<String?>(value: null, child: Text('All status')),
              DropdownMenuItem<String?>(value: 'Active', child: Text('Active')),
              DropdownMenuItem<String?>(value: 'Inactive', child: Text('Inactive')),
            ],
            onChanged: (v) {
              _status = v;
              _reload(resetPage: true);
            },
          ),
        ),
      ],
    );
  }

  InputDecoration _filterDecoration() {
    OutlineInputBorder border(Color c) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: c),
        );
    return InputDecoration(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      enabledBorder: border(AppColors.border),
      focusedBorder: border(AppColors.accent),
    );
  }

  // ---------- Table ----------

  Widget _buildTable(List<Map<String, dynamic>> users, bool canManage) {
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
                bottom: BorderSide(color: AppColors.border),
              ),
              columnWidths: const {
                0: FlexColumnWidth(3.2),
                1: FlexColumnWidth(2.4),
                2: FlexColumnWidth(1.6),
                3: FlexColumnWidth(1.7),
                4: FlexColumnWidth(2.5),
                5: FlexColumnWidth(3.7),
              },
              children: [
                _buildTableHeader(['Name', 'Email', 'User type', 'Status', 'Registered', 'Actions']),
                ...users.map((u) => _buildUserRow(u, canManage)),
              ],
            ),
          ),
        );
      },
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

  TableRow _buildUserRow(Map<String, dynamic> user, bool canManage) {
    final name = (user['name'] ?? 'N/A').toString();
    final email = (user['email'] ?? 'N/A').toString();
    final type = user['user_type']?.toString() ?? '—';
    final status = (user['status'] ?? 'Inactive').toString();
    final active = status == 'Active';
    final enabled = canManage && !_busy;

    Widget cell(Widget child) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: child,
        );

    return TableRow(
      children: [
        cell(Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.accentLight,
              child: Text(
                name.isEmpty ? '?' : name[0].toUpperCase(),
                style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.accent),
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.ink),
              ),
            ),
          ],
        )),
        cell(Text(email, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15))),
        cell(Text(type, style: const TextStyle(fontSize: 15))),
        cell(Align(alignment: Alignment.centerLeft, child: StatusPill(status: status))),
        cell(Text(formatDate(user['created_at']), style: const TextStyle(fontSize: 15))),
        cell(Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            SmallActionButton(
              label: 'Edit type',
              onPressed: enabled ? () => _editType(user) : null,
            ),
            SmallActionButton(
              label: active ? 'Deactivate' : 'Activate',
              onPressed: enabled ? () => _toggleStatus(user) : null,
            ),
            SmallActionButton(
              label: 'Delete',
              danger: true,
              onPressed: enabled ? () => _delete(user) : null,
            ),
          ],
        )),
      ],
    );
  }

  // ---------- Pagination ----------

  Widget _buildPagination(UsersPage page) {
    final totalPages = math.max(1, (page.total / _pageSize).ceil());
    final from = page.total == 0 ? 0 : _page * _pageSize + 1;
    final to = _page * _pageSize + page.rows.length;
    final windowStart = math.max(0, math.min(_page - 2, totalPages - 5));
    final windowEnd = math.min(totalPages, windowStart + 5);

    Widget pageButton(String label, VoidCallback? onTap, {bool selected = false}) {
      return TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          minimumSize: const Size(40, 40),
          foregroundColor: selected ? Colors.white : AppColors.ink,
          backgroundColor: selected ? AppColors.accent : Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
        child: Text(label),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 8,
        children: [
          Text(
            'Showing $from–$to of ${formatCount(page.total)} users',
            style: const TextStyle(color: AppColors.muted),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              pageButton('Prev', _page > 0 ? () => _goToPage(_page - 1) : null),
              for (var p = windowStart; p < windowEnd; p++)
                pageButton('${p + 1}', p == _page ? null : () => _goToPage(p), selected: p == _page),
              pageButton('Next', _page < totalPages - 1 ? () => _goToPage(_page + 1) : null),
            ],
          ),
        ],
      ),
    );
  }

  void _goToPage(int p) {
    setState(() {
      _page = p;
      _usersFuture = _fetchUsers();
    });
  }

  // ---------- Actions ----------

  Future<void> _editType(Map<String, dynamic> user) async {
    final current = user['user_type']?.toString();
    final selected = await showDialog<String>(
      context: context,
      builder: (_) => _EditTypeDialog(name: user['name'].toString(), current: current),
    );
    if (selected == null || selected == current) return;

    await _run(
      () async {
        await _service.updateUserType(user['user_id'].toString(), selected);
        await _service.logActivity('Edited user type', '${user['email']} / $selected');
      },
      'User type updated.',
    );
  }

  Future<void> _toggleStatus(Map<String, dynamic> user) async {
    final deactivate = user['status'] == 'Active';
    final name = user['name'].toString();
    final ok = await _confirm(
      title: deactivate ? 'Deactivate $name\'s account?' : 'Activate $name\'s account?',
      message: deactivate
          ? 'The account will be marked Inactive. Their records are kept and you can activate it again.'
          : 'The account will be marked Active again.',
      confirmLabel: deactivate ? 'Deactivate account' : 'Activate account',
      danger: false,
    );
    if (!ok) return;

    await _run(
      () async {
        await _service.setUserStatus(user['user_id'].toString(), deactivate ? 'Inactive' : 'Active');
        await _service.logActivity(
          deactivate ? 'Deactivated user' : 'Activated user',
          user['email']?.toString(),
        );
      },
      deactivate ? 'Account deactivated.' : 'Account activated.',
    );
  }

  Future<void> _delete(Map<String, dynamic> user) async {
    final name = user['name'].toString();
    final ok = await _confirm(
      title: 'Delete $name\'s account?',
      message: 'This can\'t be undone. You can deactivate the account instead to keep their records.',
      confirmLabel: 'Delete account',
      danger: true,
    );
    if (!ok) return;

    await _run(
      () async {
        await _service.deleteUser(user['user_id'].toString());
        await _service.logActivity('Deleted user', user['email']?.toString());
      },
      'Account deleted.',
    );
  }

  Future<void> _run(Future<void> Function() action, String successMessage) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      _snack(successMessage);
      _reload();
    } catch (e) {
      if (mounted) _snack('Something went wrong: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
    required bool danger,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => _ConfirmDialog(
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        danger: danger,
      ),
    );
    return result ?? false;
  }
}

class _ConfirmDialog extends StatelessWidget {
  final String title;
  final String message;
  final String confirmLabel;
  final bool danger;

  const _ConfirmDialog({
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

class _EditTypeDialog extends StatefulWidget {
  final String name;
  final String? current;

  const _EditTypeDialog({required this.name, required this.current});

  @override
  State<_EditTypeDialog> createState() => _EditTypeDialogState();
}

class _EditTypeDialogState extends State<_EditTypeDialog> {
  String? _selected;

  @override
  void initState() {
    super.initState();
    _selected = SupabaseService.userTypes.contains(widget.current) ? widget.current : null;
  }

  @override
  Widget build(BuildContext context) {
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
              Text(
                'Edit ${widget.name}\'s user type',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.ink),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _selected,
                isExpanded: true,
                hint: const Text('Select user type'),
                decoration: InputDecoration(
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
                items: [
                  for (final t in SupabaseService.userTypes)
                    DropdownMenuItem(value: t, child: Text(t)),
                ],
                onChanged: (v) => setState(() => _selected = v),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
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
                      onPressed: _selected == null ? null : () => Navigator.of(context).pop(_selected),
                      style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: const Text('Save'),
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
