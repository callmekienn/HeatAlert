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
  final VoidCallback? onRefresh;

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

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 28, 32, 32),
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
          if (blocked) const _NoAccess() else widget.builder(context, profile),
        ],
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

class _Header extends StatelessWidget {
  final String title;
  final String subtitle;
  final AdminProfile profile;
  final VoidCallback? onRefresh;
  final VoidCallback onLogout;

  const _Header({
    required this.title,
    required this.subtitle,
    required this.profile,
    required this.onRefresh,
    required this.onLogout,
  });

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
          child: PageHeader(title: title, subtitle: subtitle),
        ),
        Wrap(
          spacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              profile.email,
              style: const TextStyle(fontSize: 15, color: AppColors.muted),
            ),
            AppPill(
              label: profile.role,
              background: AppColors.accentLight,
              foreground: AppColors.accent,
            ),
            if (onRefresh != null)
              IconButton(
                onPressed: onRefresh,
                tooltip: 'Refresh data',
                icon: const Icon(Icons.refresh, color: AppColors.ink),
              ),
            OutlinedButton(
              onPressed: onLogout,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.ink,
                side: const BorderSide(color: Color(0xFFE3D3C4)),
                shape: const StadiumBorder(),
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                textStyle:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              child: const Text('Logout'),
            ),
          ],
        ),
      ],
    );
  }
}
