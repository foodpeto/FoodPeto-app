import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../routing/app_scope.dart';
import '../../services/api_client.dart';
import '../widgets.dart';
import 'password_field.dart';

/// "Delete account" sheet from the customer account / partner profile screens.
/// The user re-enters email + password, confirms, and the account is removed (see /api/auth/delete).
Future<void> showDeleteAccountSheet(BuildContext context, {required String warning, VoidCallback? onDeleted}) {
  final email = TextEditingController(), password = TextEditingController();
  var busy = false;
  return showFpSheet(context, (ctx, setSheet) {
    Future<void> submit() async {
      if (email.text.trim().isEmpty || password.text.isEmpty) return toast(ctx, 'Enter your email and password');
      final sure = await showDialog<bool>(
        context: ctx,
        builder: (d) => AlertDialog(
          title: const Text('Delete account?'),
          content: const Text("This can't be undone."),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(d, true), style: TextButton.styleFrom(foregroundColor: FP.danger), child: const Text('Delete')),
          ],
        ),
      );
      if (sure != true || !ctx.mounted) return;
      setSheet(() => busy = true);
      try {
        await AppScope.read(ctx).deleteAccount(email.text.trim(), password.text);
        onDeleted?.call();
        if (ctx.mounted) Navigator.pop(ctx);
        if (context.mounted) toast(context, 'Your account has been deleted');
      } on ApiException catch (e) {
        if (ctx.mounted) toast(ctx, e.message, ms: 3200);
      } finally {
        if (ctx.mounted) setSheet(() => busy = false);
      }
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Delete account', style: FP.display(20).copyWith(color: FP.danger)),
      const SizedBox(height: 4),
      Text(warning, style: FP.small),
      const SizedBox(height: 14),
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: email,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          decoration: const InputDecoration(labelText: 'Email'),
        ),
      ),
      PasswordField(controller: password, label: 'Password', onSubmitted: (_) => submit()),
      FilledButton(
        onPressed: busy ? null : submit,
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), backgroundColor: FP.danger),
        child: Text(busy ? 'Please wait…' : 'Delete my account'),
      ),
    ]);
  });
}
