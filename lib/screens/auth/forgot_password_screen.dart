import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/utils.dart';
import '../../data/repository.dart';
import '../../widgets/common.dart';
import '../../widgets/app_header.dart';
import '../../core/theme.dart';

/// Three steps: email → 4-digit code → new password.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  int _step = 0;
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  ShopRepository get _repo => context.read<ShopRepository>();

  @override
  void dispose() {
    for (final c in [_email, _code, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _next() async {
    if (!_form.currentState!.validate()) return;
    try {
      switch (_step) {
        case 0:
          await _repo.sendPasswordResetCode(_email.text.trim());
          if (mounted) {
            context.snack(
              'We sent a 4-digit code to ${_email.text.trim()} (demo: 1234)',
            );
          }
        case 1:
          await _repo.verifyResetCode(_email.text.trim(), _code.text.trim());
        case 2:
          await _repo.resetPassword(
            _email.text.trim(),
            _code.text.trim(),
            _password.text,
          );
          if (!mounted) return;
          context.snack('Password updated. Please sign in.');
          context.pop();
          return;
      }
      if (mounted) setState(() => _step++);
    } catch (e) {
      if (mounted) context.snack(e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    const titles = [
      'Forgot password?',
      'Enter verification code',
      'Set a new password',
    ];
    final subtitles = [
      'Enter the email linked to your account and we will send you a reset code.',
      'We sent a 4-digit code to ${_email.text.trim()}.',
      'Choose a strong password you have not used before.',
    ];
    const icons = [
      Icons.lock_reset,
      Icons.mark_email_read_outlined,
      Icons.password,
    ];
    return Scaffold(
      appBar: AppHeader(
        leading: BackButton(
          color: AppColors.store.onHeader,
          onPressed: () => _step == 0 ? context.pop() : setState(() => _step--),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: List.generate(
                      3,
                      (i) => Expanded(
                        child: Container(
                          height: 4,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            color: i <= _step
                                ? context.cs.primary
                                : context.cs.outline,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: context.cs.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Icon(
                      icons[_step],
                      color: context.cs.primary,
                      size: 36,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(titles[_step], style: context.tt.headlineSmall),
                  const SizedBox(height: 8),
                  Text(
                    subtitles[_step],
                    style: TextStyle(
                      color: context.cs.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 28),
                  if (_step == 0)
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.mail_outline),
                      ),
                      validator: validateEmail,
                    ),
                  if (_step == 1) ...[
                    TextFormField(
                      controller: _code,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      maxLength: 4,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: const TextStyle(
                        fontSize: 28,
                        letterSpacing: 18,
                        fontWeight: FontWeight.w800,
                      ),
                      decoration: const InputDecoration(
                        counterText: '',
                        hintText: '••••',
                      ),
                      validator: (v) => (v ?? '').length != 4
                          ? 'Enter the 4-digit code'
                          : null,
                    ),
                    TextButton(
                      onPressed: () async {
                        await _repo.sendPasswordResetCode(_email.text.trim());
                        if (context.mounted) {
                          context.snack('A new code has been sent');
                        }
                      },
                      child: const Text('Resend code'),
                    ),
                  ],
                  if (_step == 2) ...[
                    TextFormField(
                      controller: _password,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'New password',
                        prefixIcon: Icon(Icons.lock_outline),
                      ),
                      validator: validatePassword,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _confirm,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Confirm password',
                        prefixIcon: Icon(Icons.lock_outline),
                      ),
                      validator: (v) =>
                          v != _password.text ? 'Passwords do not match' : null,
                    ),
                  ],
                  const SizedBox(height: 24),
                  AsyncButton(
                    label: _step == 2 ? 'Reset password' : 'Continue',
                    onPressed: _next,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
