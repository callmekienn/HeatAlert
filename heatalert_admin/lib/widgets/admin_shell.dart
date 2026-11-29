import 'dart:async';

import 'package:flutter/material.dart';
import '../screens/admin_login.dart';
import '../services/supabase_service.dart';
import 'app_ui.dart';
import 'sidebar.dart';

/// Sidebar + page header (title, account email, role, logout) shared by admin pages.
/// Also keeps non-staff accounts out, and keeps Moderators out of admin-only pages.
class AdminShell extends StatefulWidget {
  final AdminPage current;
  final String title;
  final String subtitle;
  /// May return a Future; the refresh button spins until it finishes.
  final FutureOr<void> Function()? onRefresh;

  /// When true, Moderators see an "no access" message instead of the page.
  final bool adminOnly;
  final Widget Function(BuildContext context, AdminProfile profile) builder;

  const AdminShell({
    super.key,
    required this.current,
    required this.title,
    required this.subtitle,
    required this.builder,
    this.onRefresh,
    this.adminOnly = false,
  });

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  final SupabaseService _service = SupabaseService();
  late Future<AdminProfile?> _profileFuture;

  @override
  void initState() {
    super.initState();
    _profileFuture = _loadProfile();
  }

  Future<AdminProfile?> _loadProfile() async {
    final profile = await _service.getMyProfile();
    if (profile == null || !profile.isStaff) {
      await _service.signOut();
      if (mounted) {
        _goToLogin(
          message: 'This account is not allowed to use the admin site.',
        );
      }
      return null;
    }
    return profile;
  }

  void _goToLogin({String? message}) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => AdminLogin(message: message)),
      (route) => false,
    );
  }

  Future<void> _logout() async {
    await _service.signOut();
    if (mounted) _goToLogin();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AdminProfile?>(
      future: _profileFuture,
      builder: (context, snapshot) {
        final role = snapshot.data?.role ?? SupabaseService.cachedProfile?.role;
        return Scaffold(
          backgroundColor: AppColors.background,
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Sidebar(current: widget.current, role: role),
              Expanded(child: _buildContent(snapshot)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildContent(AsyncSnapshot<AdminProfile?> snapshot) {
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const Center(child: CircularProgressIndicator());
    }
    if (snapshot.hasError) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Could not load your account: ${snapshot.error}'),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => setState(() => _profileFuture = _loadProfile()),
              child: const Text('Try again'),
            ),
          ],
        ),
      );
    }
    final profile = snapshot.data;
    if (profile == null) return const SizedBox.shrink();

    final blocked = widget.adminOnly && !profile.isAdmin;

    final compact = isCompactWidth(MediaQuery.sizeOf(context).width);
    final side = compact ? 20.0 : 32.0;

    return Align(
      alignment: Alignment.topLeft,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(side, 28, side, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Header(
            title: widget.title,
            subtitle: widget.subtitle,
            profile: profile,
            onRefresh: blocked ? null : widget.onRefresh,
            onLogout: _logout,
          ),
          const SizedBox(height: 24),
          if (blocked) const _NoAccess() else FadeIn(child: widget.builder(context, profile)),
        ],
      ),
      ),
    );
  }
}

class _NoAccess extends StatelessWidget {
  const _NoAccess();

  @override
  Widget build(BuildContext context) {
    return const AppCard(
      padding: EdgeInsets.all(32),
      child: Row(
        children: [
          Icon(Icons.lock_outline, size: 32, color: AppColors.muted),
          SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'You don\'t have access to this page',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Only admins can manage this section. Ask an admin if something needs to change.',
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

class _Header extends StatefulWidget {
  final String title;
  final String subtitle;
  final AdminProfile profile;
  final FutureOr<void> Function()? onRefresh;
  final Future<void> Function() onLogout;

  const _Header({
    required this.title,
    required this.subtitle,
    required this.profile,
    required this.onRefresh,
    required this.onLogout,
  });

  @override
  State<_Header> createState() => _HeaderState();
}

class _HeaderState extends State<_Header> {
  bool _refreshing = false;
  bool _loggingOut = false;

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    final started = DateTime.now();
    try {
      await widget.onRefresh!();
    } catch (_) {
      // The page shows its own error.
    }
    // Keep the spinner visible long enough to notice.
    final left = const Duration(milliseconds: 600) - DateTime.now().difference(started);
    if (left > Duration.zero) await Future<void>.delayed(left);
    if (mounted) setState(() => _refreshing = false);
  }

  Future<void> _logout() async {
    setState(() => _loggingOut = true);
    try {
      await widget.onLogout();
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 16,
      spacing: 24,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: PageHeader(title: widget.title, subtitle: widget.subtitle),
        ),
        Wrap(
          spacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              widget.profile.email,
              style: const TextStyle(fontSize: 15, color: AppColors.muted),
            ),
            AppPill(
              label: widget.profile.role,
              background: AppColors.accentLight,
              foreground: AppColors.accent,
            ),
            if (widget.onRefresh != null)
              IconButton(
                onPressed: _refreshing ? null : _refresh,
                tooltip: _refreshing ? 'Refreshing...' : 'Refresh data',
                icon: _refreshing
                    ? const ButtonSpinner(color: AppColors.accent)
                    : const Icon(Icons.refresh, color: AppColors.ink),
              ),
            OutlinedButton(
              onPressed: _loggingOut ? null : _logout,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.ink,
                side: const BorderSide(color: Color(0xFFE3D3C4)),
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              child: _loggingOut
                  ? const ButtonSpinner(color: AppColors.ink)
                  : const Text('Logout'),
            ),
          ],
        ),
      ],
    );
  }
}
