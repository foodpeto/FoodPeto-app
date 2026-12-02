import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../routing/app_scope.dart';
import '../../services/api_client.dart';
import '../widgets.dart';
import 'password_field.dart';
import 'password_rules.dart';

/// Forced change after signing in with a temporary password (auth-ui.js "forced" mode).
class ForcedPasswordScreen extends StatefulWidget {
  const ForcedPasswordScreen({super.key});
  @override
  State<ForcedPasswordScreen> createState() => _ForcedPasswordScreenState();
}

class _ForcedPasswordScreenState extends State<ForcedPasswordScreen> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final p = passwordProblem(_next.text);
    if (p != null) return toast(context, p);
    if (_next.text != _confirm.text) return toast(context, "The new passwords don't match");
    setState(() => _busy = true);
    try {
      await AppScope.read(context).changePassword(_current.text, _next.text);
      if (mounted) toast(context, 'Password saved ✓');
    } on ApiException catch (e) {
      _current.clear();
      if (mounted) toast(context, e.message, ms: 3600);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(22), children: [
            const Align(alignment: Alignment.centerLeft, child: Logo()),
            const SizedBox(height: 26),
            Text('Choose a new password', style: FP.display(26)),
            const SizedBox(height: 6),
            const Text('You signed in with a temporary password. Set your own to continue.', style: FP.small),
            const SizedBox(height: 18),
            PasswordField(controller: _current, label: 'Temporary password'),
            PasswordField(controller: _next, label: 'New password', meter: true, isNew: true),
            PasswordField(controller: _confirm, label: 'Confirm new password', isNew: true),
            FilledButton(onPressed: _busy ? null : _save, style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)), child: Text(_busy ? 'Please wait…' : 'Save password')),
            TextButton(onPressed: () => AppScope.read(context).logout(), child: const Text('Sign out')),
          ]),
        ),
      );
}

/// "Change password" sheet from the account / profile screens.
Future<void> showChangePasswordSheet(BuildContext context, {bool note = true}) {
  final current = TextEditingController(), next = TextEditingController(), confirm = TextEditingController();
  var busy = false;
  return showFpSheet(context, (ctx, setSheet) {
    Future<void> save() async {
      final p = passwordProblem(next.text);
      if (p != null) return toast(ctx, p);
      if (next.text != confirm.text) return toast(ctx, "The new passwords don't match");
      setSheet(() => busy = true);
      try {
        await AppScope.read(ctx).changePassword(current.text, next.text);
        if (ctx.mounted) Navigator.pop(ctx);
        if (context.mounted) toast(context, 'Password updated ✓');
      } on ApiException catch (e) {
        if (ctx.mounted) toast(ctx, e.message, ms: 3200);
      } finally {
        if (ctx.mounted) setSheet(() => busy = false);
      }
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Change password', style: FP.display(20)),
      if (note) ...[const SizedBox(height: 4), const Text("You'll stay logged in here; other devices will be signed out.", style: FP.small)],
      const SizedBox(height: 14),
      PasswordField(controller: current, label: 'Current password'),
      PasswordField(controller: next, label: 'New password', meter: true, isNew: true),
      PasswordField(controller: confirm, label: 'Confirm new password', isNew: true),
      FilledButton(onPressed: busy ? null : save, style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)), child: const Text('Update password')),
    ]);
  });
}
