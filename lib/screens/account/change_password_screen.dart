import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils.dart';
import '../../state/auth_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/app_header.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});
  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    try {
      await context.read<AuthProvider>().changePassword(
        _current.text,
        _next.text,
      );
      if (!mounted) return;
      context.snack('Password changed');
      context.pop();
    } catch (e) {
      if (mounted) context.snack(e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    InputDecoration deco(String label) => InputDecoration(
      labelText: label,
      prefixIcon: const Icon(Icons.lock_outline),
      suffixIcon: IconButton(
        icon: Icon(
          _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        ),
        onPressed: () => setState(() => _obscure = !_obscure),
      ),
    );
    return Scaffold(
      appBar: AppHeader(title: const Text('Change password')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  'Use at least 6 characters. A mix of letters, numbers and symbols is stronger.',
                  style: context.tt.bodySmall,
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _current,
                  obscureText: _obscure,
                  decoration: deco('Current password'),
                  validator: validatePassword,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _next,
                  obscureText: _obscure,
                  decoration: deco('New password'),
                  validator: (v) =>
                      validatePassword(v) ??
                      (v == _current.text
                          ? 'Choose a different password'
                          : null),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _confirm,
                  obscureText: _obscure,
                  decoration: deco('Confirm new password'),
                  validator: (v) =>
                      v != _next.text ? 'Passwords do not match' : null,
                ),
                const SizedBox(height: 28),
                AsyncButton(label: 'Update password', onPressed: _save),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
