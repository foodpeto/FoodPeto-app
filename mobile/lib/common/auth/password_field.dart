import 'package:flutter/material.dart';

import '../../core/theme.dart';
import 'password_rules.dart';

/// Password input with Show/Hide and an optional strength meter (auth-ui.js pw()).
class PasswordField extends StatefulWidget {
  const PasswordField({super.key, required this.controller, required this.label, this.meter = false, this.isNew = false, this.onSubmitted});
  final TextEditingController controller;
  final String label;
  final bool meter, isNew;
  final ValueChanged<String>? onSubmitted;
  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _show = false;

  @override
  void initState() {
    super.initState();
    if (widget.meter) widget.controller.addListener(_redraw);
  }

  void _redraw() => setState(() {});

  @override
  void dispose() {
    widget.controller.removeListener(_redraw);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const colors = [FP.danger, FP.danger, FP.mustard, FP.pineSoft, FP.pine];
    final n = passwordStrength(widget.controller.text);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TextField(
          controller: widget.controller,
          obscureText: !_show,
          autofillHints: [widget.isNew ? AutofillHints.newPassword : AutofillHints.password],
          onSubmitted: widget.onSubmitted,
          decoration: InputDecoration(
            labelText: widget.label,
            suffixIcon: TextButton(onPressed: () => setState(() => _show = !_show), child: Text(_show ? 'Hide' : 'Show')),
          ),
        ),
        if (widget.meter) ...[
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: LinearProgressIndicator(value: n / 4, minHeight: 4, backgroundColor: FP.line, color: colors[n]),
          ),
          const SizedBox(height: 4),
          const Text('At least 8 characters, with a letter and a number', style: FP.tiny),
        ],
      ]),
    );
  }
}
