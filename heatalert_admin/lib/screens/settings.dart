import 'package:flutter/material.dart';
import '../services/supabase_service.dart';
import '../utils/validators.dart';
import '../widgets/admin_shell.dart';
import '../widgets/app_ui.dart';
import '../widgets/sidebar.dart';

/// Weather data settings are fixed texts from the design; the database has no
/// table for them, so they are shown read-only.
const _cacheInterval = '30 minutes';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      current: AdminPage.settings,
      title: 'Settings',
      subtitle: 'Account and weather data settings.',
      builder: (context, profile) => _SettingsBody(profile: profile),
    );
  }
}

class _SettingsBody extends StatefulWidget {
  final AdminProfile profile;
  const _SettingsBody({required this.profile});

  @override
  State<_SettingsBody> createState() => _SettingsBodyState();
}

class _SettingsBodyState extends State<_SettingsBody> {
  final SupabaseService _service = SupabaseService();
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late String _savedName;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _savedName = widget.profile.name;
    _name = TextEditingController(text: _savedName);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _changed => _name.text.trim() != _savedName;

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_changed) {
      showAppSnack(context, 'No changes to save.');
      return;
    }
    final ok = await showConfirmDialog(
      context,
      title: 'Save changes?',
      message: 'Your name will be updated to "${_name.text.trim()}".',
      confirmLabel: 'Save changes',
    );
    if (!ok || !mounted) return;
    setState(() => _saving = true);
    try {
      final updated = await _service.updateMyName(_name.text);
      await _service.logActivity('Updated own account', updated.email);
      if (!mounted) return;
      setState(() {
        _savedName = updated.name;
        _name.text = updated.name;
      });
      showAppSnack(context, 'Settings saved.');
    } catch (e) {
      if (mounted) showAppSnack(context, SupabaseService.errorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _reset() {
    setState(() => _name.text = _savedName);
    _formKey.currentState?.reset();
    showAppSnack(context, 'Changes discarded.');
  }

  Future<void> _changePassword() async {
    final done = await showDialog<bool>(
      context: context,
      builder: (_) => _PasswordDialog(service: _service),
    );
    if (done == true && mounted) {
      await _service.logActivity('Changed own password', widget.profile.email);
      if (mounted) showAppSnack(context, 'Password updated.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        final account = _accountCard();
        final weather = _weatherCard();
        if (wide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: account),
              const SizedBox(width: 24),
              Expanded(child: weather),
            ],
          );
        }
        return Column(children: [account, const SizedBox(height: 24), weather]);
      },
    );
  }

  Widget _accountCard() {
    return AppCard(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Account',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              enabled: !_saving,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              validator: validateFullName,
              decoration: appInputDecoration(label: 'Full name'),
            ),
            const SizedBox(height: 16),
            TextFormField(
              initialValue: widget.profile.email,
              readOnly: true,
              decoration: appInputDecoration(label: 'Email'),
            ),
            const SizedBox(height: 16),
            TextFormField(
              initialValue: '${widget.profile.role} (read-only)',
              readOnly: true,
              decoration: appInputDecoration(label: 'Role'),
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: SmallActionButton(label: 'Change password', onPressed: _saving ? null : _changePassword),
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  ),
                  child: _saving ? const ButtonSpinner() : const Text('Save changes'),
                ),
                OutlinedButton(
                  onPressed: _saving ? null : _reset,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.ink,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  ),
                  child: const Text('Reset to defaults'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _weatherCard() {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Weather data',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
          ),
          const SizedBox(height: 16),
          TextFormField(
            initialValue: _cacheInterval,
            readOnly: true,
            decoration: appInputDecoration(label: 'Cache refresh interval'),
          ),
          const SizedBox(height: 8),
          const CheckboxListTile(
            value: true,
            onChanged: null,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text('Show cached data if API fails'),
          ),
          const SizedBox(height: 8),
          const Text(
            'These values are set by the backend and cannot be changed from the admin site yet.',
            style: TextStyle(fontSize: 13, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _PasswordDialog extends StatefulWidget {
  final SupabaseService service;
  const _PasswordDialog({required this.service});

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.service.changeMyPassword(_new.text);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = SupabaseService.errorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Change password'),
      content: SizedBox(
        width: 380,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _new,
                obscureText: _obscure,
                enabled: !_busy,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: validateNewPassword,
                decoration: appInputDecoration(
                  label: 'New password',
                  suffixIcon: IconButton(
                    tooltip: _obscure ? 'Show password' : 'Hide password',
                    icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _confirm,
                obscureText: _obscure,
                enabled: !_busy,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: (v) => validateConfirmPassword(v, _new.text),
                decoration: appInputDecoration(label: 'Confirm new password'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: AppColors.red, fontWeight: FontWeight.w600)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          style: FilledButton.styleFrom(backgroundColor: AppColors.accent),
          child: _busy ? const ButtonSpinner() : const Text('Update password'),
        ),
      ],
    );
  }
}
