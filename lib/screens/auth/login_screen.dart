import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/utils.dart';
import '../../data/repository.dart';
import '../../state/auth_provider.dart';
import '../../state/settings_provider.dart';
import '../../widgets/app_header.dart';
import '../../widgets/auth_layout.dart';
import '../../widgets/common.dart';
import '../../widgets/social_buttons.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';

/// Sign in with a password (e-mail or username) or, for a phone number, with a code
/// sent to the phone by SMS. The server's messages show under the fields.
class LoginScreen extends StatefulWidget {
  final String? reason;
  final bool popOnSuccess;
  const LoginScreen({super.key, this.reason, this.popOnSuccess = true});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

enum _Mode { password, code }

class _LoginScreenState extends State<LoginScreen> {
  _Mode _mode = _Mode.password;

  // password
  final _pwForm = GlobalKey<FormState>();
  final _login = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;

  // phone code
  final _otpForm = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _code = TextEditingController();
  String? _dial;
  bool _codeSent = false;
  int _resendIn = 0;
  Timer? _timer;
  bool _verifying =
      false; // typing the 6th digit and tapping the button must not check twice

  /// field -> the server's message for it (shown by the field's validator)
  Map<String, String> _errors = {};

  @override
  void dispose() {
    for (final c in [_login, _password, _phone, _code]) {
      c.dispose();
    }
    _timer?.cancel();
    super.dispose();
  }

  String? _server(String field) => _errors[field];

  /// Puts the server's field messages under the fields; anything else as a message.
  void _showError(Object e, GlobalKey<FormState> form, Set<String> fields) {
    if (e is ApiException && e.errors.keys.any(fields.contains)) {
      setState(
        () => _errors = {
          for (final f in fields)
            if (e.errors[f]?.isNotEmpty ?? false) f: e.errors[f]!.first,
        },
      );
      form.currentState!.validate();
    } else {
      context.snack(e.toString(), error: true);
    }
  }

  void _done() {
    final user = context.read<AuthProvider>().user;
    context.snack(
      'Welcome${user == null || user.firstName.isEmpty ? '' : ', ${user.firstName}'}!',
    );
    if (widget.popOnSuccess) context.pop();
  }

  Future<void> _signIn() async {
    setState(() => _errors = {});
    if (!_pwForm.currentState!.validate()) return;
    try {
      await context.read<AuthProvider>().login(_login.text, _password.text);
      if (mounted) _done();
    } catch (e) {
      if (mounted) _showError(e, _pwForm, {'login', 'email', 'password'});
    }
  }

  void _countdown(int seconds) {
    _timer?.cancel();
    setState(() => _resendIn = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _resendIn = (_resendIn - 1).clamp(0, 9999));
      if (_resendIn == 0) t.cancel();
    });
  }

  Future<void> _sendCode() async {
    setState(() => _errors = {});
    if (!_otpForm.currentState!.validate()) return;
    try {
      final wait = await context.read<AuthProvider>().sendOtp(
        _dial!,
        _phone.text,
      );
      if (!mounted) return;
      setState(() {
        _codeSent = true;
        _code.clear();
      });
      _countdown(wait);
      context.snack(
        'We sent a 6-digit code to ${_dial!} ${_phone.text.trim()}',
      );
    } catch (e) {
      if (mounted) {
        _showError(e, _otpForm, {'phone', 'country_code', 'otp_code'});
      }
    }
  }

  Future<void> _verify() async {
    if (_verifying) return;
    setState(() => _errors = {});
    if (!_otpForm.currentState!.validate()) return;
    _verifying = true;
    try {
      await context.read<AuthProvider>().loginWithOtp(
        _dial!,
        _phone.text,
        _code.text,
      );
      if (mounted) _done();
    } catch (e) {
      if (mounted) _showError(e, _otpForm, {'phone', 'otp_code'});
    } finally {
      _verifying = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final countries = context.select<SettingsProvider, List<PhoneCountry>>(
      (s) => s.store?.phoneCountries ?? PhoneCountry.fallback,
    );
    _dial ??= countries.first.dialCode;

    return Scaffold(
      appBar: const AppHeader(),
      body: AuthLayout(
        icon: Icons.lock_open_rounded,
        title: 'Welcome back',
        subtitle:
            widget.reason ??
            'Sign in to track orders, save your wishlist and check out faster.',
        footer: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              "Don't have an account?",
              style: TextStyle(color: context.cs.onSurfaceVariant),
            ),
            TextButton(
              onPressed: () async {
                final ok = await context.push<bool>(const RegisterScreen());
                if (ok == true && context.mounted && widget.popOnSuccess) {
                  context.pop();
                }
              },
              child: const Text('Create one'),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AuthTabs(
              labels: const ['Password', 'Phone code'],
              index: _mode.index,
              onChanged: (i) => setState(() {
                _mode = _Mode.values[i];
                _errors = {};
              }),
            ),
            const SizedBox(height: 18),
            if (_mode == _Mode.password)
              _passwordForm()
            else
              _codeForm(countries),
            const SizedBox(height: 20),
            SocialSignInButtons(onSignedIn: _done),
          ],
        ),
      ),
    );
  }

  Widget _passwordForm() => Form(
    key: _pwForm,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: _login,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const [
            AutofillHints.email,
            AutofillHints.username,
          ],
          decoration: const InputDecoration(
            labelText: 'Email or username',
            prefixIcon: Icon(Icons.person_outline),
          ),
          onChanged: (_) =>
              _errors.isEmpty ? null : setState(() => _errors = {}),
          validator: (v) =>
              validateRequired(v, 'Email or username') ??
              _server('login') ??
              _server('email'),
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: _password,
          obscureText: _obscure,
          autofillHints: const [AutofillHints.password],
          decoration: InputDecoration(
            labelText: 'Password',
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: IconButton(
              icon: Icon(
                _obscure
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
          validator: (v) =>
              validateRequired(v, 'Password') ?? _server('password'),
          onFieldSubmitted: (_) => _signIn(),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => context.push(const ForgotPasswordScreen()),
            child: const Text('Forgot password?'),
          ),
        ),
        const SizedBox(height: 6),
        AsyncButton(label: 'Sign in', onPressed: _signIn),
      ],
    ),
  );

  Widget _codeForm(List<PhoneCountry> countries) => Form(
    key: _otpForm,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 118,
              child: DropdownButtonFormField<String>(
                initialValue: _dial,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Code',
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 14,
                  ),
                ),
                items: [
                  for (final c in countries)
                    DropdownMenuItem(
                      value: c.dialCode,
                      child: Text(
                        '${c.flag} ${c.dialCode}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _codeSent ? null : (v) => setState(() => _dial = v),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextFormField(
                controller: _phone,
                enabled: !_codeSent,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumberNational],
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]')),
                ],
                decoration: InputDecoration(
                  labelText: 'Phone number',
                  hintText: _dial == '+880' ? '1712 345678' : null,
                  prefixIcon: const Icon(Icons.phone_outlined),
                ),
                validator: (v) =>
                    validatePhone(v) ??
                    _server('phone') ??
                    _server('country_code'),
                onFieldSubmitted: (_) => _codeSent ? null : _sendCode(),
              ),
            ),
          ],
        ),
        if (!_codeSent) ...[
          const SizedBox(height: 10),
          Text(
            'We will text you a 6-digit code. New here? Your account is opened when you sign in.',
            style: context.tt.bodySmall,
          ),
          const SizedBox(height: 16),
          AsyncButton(
            label: 'Send code',
            icon: Icons.sms_outlined,
            onPressed: _sendCode,
          ),
        ] else ...[
          const SizedBox(height: 14),
          TextFormField(
            controller: _code,
            autofocus: true,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            maxLength: 6,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: 8,
            ),
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: '6-digit code',
              counterText: '',
            ),
            validator: (v) => (v ?? '').length != 6
                ? 'Enter the 6-digit code'
                : _server('otp_code'),
            onChanged: (v) {
              if (_errors.isNotEmpty) setState(() => _errors = {});
              if (v.length == 6) _verify();
            },
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                onPressed: () {
                  _timer?.cancel();
                  setState(() {
                    _codeSent = false;
                    _resendIn = 0;
                    _errors = {};
                  });
                },
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('Change number'),
              ),
              TextButton(
                onPressed: _resendIn > 0 ? null : _sendCode,
                child: Text(
                  _resendIn > 0 ? 'Resend in ${_resendIn}s' : 'Resend code',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          AsyncButton(
            label: 'Verify & sign in',
            icon: Icons.verified_outlined,
            onPressed: _verify,
          ),
        ],
      ],
    ),
  );
}
