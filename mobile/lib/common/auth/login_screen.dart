import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/config.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../repositories/app_repository.dart';
import '../../routing/app_scope.dart';
import '../../services/api_client.dart';
import '../widgets.dart';
import 'password_field.dart';
import 'password_rules.dart';

enum _Mode { login, signup, forgot, reset }

/// One login page for the whole app. Logging in needs only email + password: the server works out whether it is a
/// pet parent (customer), delivery partner (rider) or staff (admin) account and the app opens that section.
/// Accounts stay separate per role, so sign-up and password reset still ask which account it is.
/// Forms, validation and messages follow web/shared/auth-ui.js and the sign-up configs in the customer / rider web apps.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  AppRole _role = AppRole.customer;
  _Mode _mode = _Mode.login;
  bool _busy = false;
  bool _terms = false;
  late final _termsTap = TapGestureRecognizer()..onTap = () => _openLegal(AppConfig.termsUrl);
  late final _privacyTap = TapGestureRecognizer()..onTap = () => _openLegal(AppConfig.privacyUrl);

  Future<void> _openLegal(String url) async {
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not open $url')));
    }
  }
  String? _devCode;
  String _area = kAreas.first.name;

  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _line = TextEditingController();
  final _ref = TextEditingController();
  final _vehicle = TextEditingController();
  final _licence = TextEditingController();

  bool get _isRider => _role == AppRole.rider;
  /// Which account type the hero/colours reflect: on the login form it's always the neutral (pet parent) look.
  AppRole get _shown => _mode == _Mode.login ? AppRole.customer : _role;

  /// Several accounts share this email + password → ask which one to open.
  Future<AppRole?> _pickRole(List<AppRole> roles) => showDialog<AppRole>(
        context: context,
        builder: (c) => SimpleDialog(
          title: Text('Continue as', style: FP.display(22)),
          children: [
            for (final r in roles)
              SimpleDialogOption(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                onPressed: () => Navigator.pop(c, r),
                child: Text(_roleLabel(r), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              ),
          ],
        ),
      );

  @override
  void dispose() {
    for (final c in [_email, _password, _code, _name, _phone, _line, _ref, _vehicle, _licence]) {
      c.dispose();
    }
    _termsTap.dispose();
    _privacyTap.dispose();
    super.dispose();
  }

  void _go(_Mode m, {AppRole? role}) => setState(() {
        _mode = m;
        // "Create an account" → pet parent, "Apply to join" → partner. Staff accounts are created by the owner.
        if (role != null) {
          _role = role;
        } else if (m == _Mode.signup) {
          _role = AppRole.customer;
        }
      });

  static String _roleLabel(AppRole r) => switch (r) {
        AppRole.customer => '🐶  Pet parent',
        AppRole.rider => '🛵  Delivery partner',
        AppRole.admin => '🧑‍🍳  FoodPeto staff (admin)',
      };

  String _need(TextEditingController c, String msg) {
    final v = c.text.trim();
    if (v.isEmpty) throw ApiException(msg);
    return v;
  }

  Future<void> _submit() async {
    final repo = AppScope.read(context);
    // Client-side checks first (auth-ui.js submit()) — no request is sent when these fail.
    Map<String, Object?>? signupFields;
    try {
      switch (_mode) {
        case _Mode.login:
          _need(_email, 'Enter your email');
          _need(_password, 'Enter your password');
        case _Mode.signup:
          final f = <String, Object?>{};
          f['name'] = _need(_name, _isRider ? 'Enter your full name' : 'Enter your name');
          final phone = _phone.text.replaceAll(RegExp(r'\D'), '');
          if (!RegExp(r'^[6-9]\d{9}$').hasMatch(phone)) throw ApiException('Enter a valid 10-digit mobile number');
          f['phone'] = phone;
          if (_isRider) {
            f['vehicle'] = _need(_vehicle, 'Enter your vehicle and number');
            f['licence'] = _need(_licence, 'Enter your driving licence number');
            f['area'] = _area;
          } else {
            f['area'] = _area;
            f['line'] = _need(_line, 'Enter your street address');
            f['ref'] = _ref.text;
          }
          f['email'] = _need(_email, 'Enter your email');
          final p = passwordProblem(_password.text);
          if (p != null) throw ApiException(p);
          if (!_terms) throw ApiException('Please accept the Terms to continue');
          f['password'] = _password.text;
          signupFields = f;
        case _Mode.forgot:
          _need(_email, 'Enter your email');
        case _Mode.reset:
          if (!RegExp(r'^\d{6}$').hasMatch(_code.text.trim())) throw ApiException('Enter the 6-digit code');
          final p = passwordProblem(_password.text);
          if (p != null) throw ApiException(p);
      }
    } on ApiException catch (e) {
      toast(context, e.message, ms: 3200);
      return;
    }

    setState(() => _busy = true);
    try {
      switch (_mode) {
        case _Mode.login:
          var res = await repo.login(_email.text.trim(), _password.text);
          if (res.choose.isNotEmpty) {
            final pick = mounted ? await _pickRole(res.choose) : null;
            if (pick == null) return;
            res = await repo.login(_email.text.trim(), _password.text, role: pick);
          }
          _password.clear();
          if (mounted && !res.mustChange) toast(context, 'Welcome back! 🐾');
        case _Mode.signup:
          await repo.signup(_role, signupFields!);
          if (mounted) toast(context, 'Account created 🎉');
        case _Mode.forgot:
          final code = await repo.forgot(_role, _email.text.trim());
          setState(() {
            _devCode = code;
            _mode = _Mode.reset;
            _code.clear();
            _password.clear();
          });
        case _Mode.reset:
          await repo.reset(_role, _email.text.trim(), _code.text.trim(), _password.text);
          setState(() {
            _devCode = null;
            _mode = _Mode.login;
            _password.clear();
          });
          if (mounted) toast(context, 'Password updated — log in with your new password');
      }
    } on ApiException catch (e) {
      if (_mode == _Mode.login) _password.clear();
      if (mounted) toast(context, e.message, ms: 3600);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final city = AppScope.of(context).db.settings.city;
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          _Hero(role: _shown, city: city),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 36),
            child: AutofillGroup(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _form())),
          ),
        ],
      ),
    );
  }

  List<Widget> _form() {
    final title = switch (_mode) {
      _Mode.login => 'Log in',
      _Mode.signup => _isRider ? 'Apply to become a partner' : 'Create your account',
      _Mode.forgot => 'Forgot your password?',
      _Mode.reset => 'Reset your password',
    };
    final intro = switch (_mode) {
      _Mode.signup => _isRider
          ? 'Our team reviews applications within 24–48 hours. You can log in to check your status.'
          : 'Fresh, vet-balanced meals for your dog or cat, delivered in ${AppScope.read(context).db.settings.city}.',
      _Mode.forgot => "Enter your account email and we'll send you a 6-digit code to reset it.",
      _Mode.reset => 'If ${_email.text.trim()} has an account, a code is on its way. It expires in 15 minutes.',
      _Mode.login => null,
    };
    return [
      // Account type — not needed to log in (the server detects it). Sign-up: pet parent or partner;
      // password reset: which account's password. Locked while a reset is in progress so the code matches the account.
      if (_mode == _Mode.signup || _mode == _Mode.forgot || _mode == _Mode.reset) ...[
        FpSeg<AppRole>(
          options: _mode == _Mode.signup
              ? const [(AppRole.customer, '🐶  Pet parent'), (AppRole.rider, '🛵  Delivery partner')]
              : const [(AppRole.customer, '🐶 Pet parent'), (AppRole.rider, '🛵 Partner'), (AppRole.admin, '🧑‍🍳 Staff')],
          value: _role,
          onChanged: (r) {
            if (_mode == _Mode.reset || _busy) return;
            setState(() => _role = r);
          },
        ),
        const SizedBox(height: 22),
      ],
      Text(title, style: FP.display(26)),
      if (intro != null) ...[const SizedBox(height: 6), Text(intro, style: FP.small)],
      const SizedBox(height: 18),
      ..._fields(),
      const SizedBox(height: 8),
      FilledButton(
        onPressed: _busy ? null : _submit,
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), backgroundColor: _shown == AppRole.customer ? FP.pine : FP.pineDeep),
        child: Text(_busy ? 'Please wait…' : _submitLabel()),
      ),
      const SizedBox(height: 10),
      ..._links(),
    ];
  }

  String _submitLabel() => switch (_mode) {
        _Mode.login => 'Log in',
        _Mode.signup => _isRider ? 'Submit application' : 'Create account',
        _Mode.forgot => 'Send reset code',
        _Mode.reset => 'Set new password',
      };

  Widget _gap(Widget w) => Padding(padding: const EdgeInsets.only(bottom: 12), child: w);

  Widget _text(TextEditingController c, String label,
          {String? hint, TextInputType? type, Iterable<String>? autofill, TextCapitalization caps = TextCapitalization.none, int? maxLength, String? prefix}) =>
      _gap(TextField(
        controller: c,
        keyboardType: type,
        autofillHints: autofill,
        textCapitalization: caps,
        maxLength: maxLength,
        decoration: InputDecoration(labelText: label, hintText: hint, counterText: '', prefixText: prefix),
      ));

  Widget get _emailField => _text(_email, 'Email', hint: 'you@example.com', type: TextInputType.emailAddress, autofill: const [AutofillHints.email]);

  List<Widget> _fields() {
    switch (_mode) {
      case _Mode.login:
        return [
          _emailField,
          PasswordField(controller: _password, label: 'Password', onSubmitted: (_) => _submit()),
          Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => _go(_Mode.forgot), child: const Text('Forgot password?'))),
        ];
      case _Mode.forgot:
        return [_emailField];
      case _Mode.reset:
        return [
          if (_devCode != null)
            _gap(Align(
              alignment: Alignment.centerLeft,
              child: ActionChip(
                backgroundColor: FP.mustardSoft,
                side: BorderSide.none,
                label: Text('Test mode · code $_devCode — tap to fill', style: const TextStyle(color: FP.mustardDeep, fontWeight: FontWeight.w800)),
                onPressed: () => setState(() => _code.text = _devCode!),
              ),
            )),
          _text(_code, '6-digit code', type: TextInputType.number, maxLength: 6, autofill: const [AutofillHints.oneTimeCode]),
          PasswordField(controller: _password, label: 'New password', meter: true, isNew: true),
        ];
      case _Mode.signup:
        final areaField = _gap(DropdownButtonFormField<String>(
          initialValue: _area,
          isExpanded: true,
          decoration: InputDecoration(labelText: _isRider ? 'Preferred area' : 'Area'),
          items: [for (final a in kAreas) DropdownMenuItem(value: a.name, child: Text(a.name))],
          onChanged: (v) => setState(() => _area = v ?? _area),
        ));
        return [
          _text(_name, _isRider ? 'Full name (as on licence)' : 'Your name', hint: _isRider ? null : 'Name of paw parent', autofill: const [AutofillHints.name], caps: TextCapitalization.words),
          _text(_phone, 'Mobile number', prefix: '+91 ', hint: _isRider ? null : 'For delivery updates', type: TextInputType.phone, maxLength: 10, autofill: const [AutofillHints.telephoneNumberNational]),
          if (_isRider) ...[
            _text(_vehicle, 'Vehicle & number', hint: 'e.g. Honda Activa · RJ14 AB 1234'),
            _text(_licence, 'Driving licence no.', caps: TextCapitalization.characters),
            areaField,
          ] else ...[
            areaField,
            _text(_line, 'House / flat, street', hint: 'e.g. B-42, Shivalik Apts', autofill: const [AutofillHints.streetAddressLine1]),
            _text(_ref, 'Referral code (optional)', hint: 'Got a code from a friend?', caps: TextCapitalization.characters),
          ],
          _emailField,
          PasswordField(controller: _password, label: 'Create a password', meter: true, isNew: true),
          CheckboxListTile(
            value: _terms,
            onChanged: (v) => setState(() => _terms = v ?? false),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text.rich(
              TextSpan(style: const TextStyle(fontSize: 13), children: [
                const TextSpan(text: "I agree to FoodPeto's "),
                TextSpan(text: 'Terms of Service', style: _linkStyle, recognizer: _termsTap),
                const TextSpan(text: ' and '),
                TextSpan(text: 'Privacy Policy', style: _linkStyle, recognizer: _privacyTap),
              ]),
            ),
          ),
        ];
    }
  }

  static const _linkStyle = TextStyle(color: FP.pine, fontWeight: FontWeight.w700, decoration: TextDecoration.underline);

  List<Widget> _links() {
    Widget row(String lead, List<(String, _Mode)> links) => Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (lead.isNotEmpty) Text(lead, style: FP.small),
            for (final (t, m) in links) TextButton(onPressed: () => _go(m), child: Text(t)),
          ],
        );
    return switch (_mode) {
      _Mode.login => [
          row('New to FoodPeto?', [('Create an account', _Mode.signup)]),
          Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
            const Text('Want to deliver with FoodPeto?', style: FP.small),
            TextButton(onPressed: () => _go(_Mode.signup, role: AppRole.rider), child: const Text('Apply to join')),
          ]),
          const SizedBox(height: 6),
          const Text('One login for pet parents, delivery partners and FoodPeto staff.', textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: FP.inkFaint)),
        ],
      _Mode.signup => [row('Already have an account?', [('Log in', _Mode.login)])],
      _Mode.forgot => [row('', [('← Back to log in', _Mode.login)])],
      _Mode.reset => [row('', [('Resend code', _Mode.forgot), ('Back to log in', _Mode.login)])],
    };
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.role, required this.city});
  final AppRole role;
  final String city;
  @override
  Widget build(BuildContext context) {
    final (l1, l2, sub, suffix) = switch (role) {
      AppRole.rider => ('Deliver fresh.', 'Earn more.', 'Flexible hours · Weekly payouts · Short trips within $city', 'Partner'),
      AppRole.admin => ('Kitchen console.', 'On the go.', 'Live orders · Delivery partners · Weekly menu', 'Admin'),
      AppRole.customer => ('Fresh food for pets.', 'Happy paws.', 'Cooked fresh daily in $city. Zero preservatives.', null),
    };
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: EdgeInsets.fromLTRB(22, MediaQuery.paddingOf(context).top + 22, 22, 36),
      decoration: BoxDecoration(
        color: role == AppRole.customer ? FP.pine : FP.pineDeep,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Logo(light: true, suffix: suffix),
        const SizedBox(height: 30),
        Text(l1, style: FP.display(32, color: FP.creamSoft)),
        Text(l2, style: FP.display(32, color: FP.gold, style: FontStyle.italic)),
        const SizedBox(height: 8),
        Text(sub, style: TextStyle(color: FP.creamSoft.withValues(alpha: .85), fontWeight: FontWeight.w700)),
      ]),
    );
  }
}
