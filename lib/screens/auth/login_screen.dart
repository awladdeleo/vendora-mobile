import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils.dart';
import '../../state/auth_provider.dart';
import '../../widgets/brand.dart';
import '../../widgets/common.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  final String? reason;
  final bool popOnSuccess;
  const LoginScreen({super.key, this.reason, this.popOnSuccess = true});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _remember = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_form.currentState!.validate()) return;
    try {
      await context.read<AuthProvider>().login(_email.text, _password.text);
      if (!mounted) return;
      context.snack('Welcome back, ${context.read<AuthProvider>().user!.firstName}!');
      if (widget.popOnSuccess) context.pop();
    } catch (e) {
      if (mounted) context.snack(e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Form(
              key: _form,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Align(alignment: Alignment.centerLeft, child: VendoraLogo(size: 40)),
                const SizedBox(height: 28),
                Text('Welcome back 👋', style: context.tt.headlineMedium),
                const SizedBox(height: 8),
                Text(widget.reason ?? 'Sign in to track orders, save your wishlist and check out faster.',
                    style: TextStyle(color: context.cs.onSurfaceVariant, height: 1.4)),
                const SizedBox(height: 28),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email, AutofillHints.username],
                  decoration: const InputDecoration(labelText: 'Email or username', prefixIcon: Icon(Icons.mail_outline)),
                  validator: (v) => validateRequired(v, 'Email or username'),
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
                      icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  validator: (v) => validateRequired(v, 'Password'),
                  onFieldSubmitted: (_) => _login(),
                ),
                const SizedBox(height: 6),
                Row(children: [
                  Checkbox(value: _remember, onChanged: (v) => setState(() => _remember = v!)),
                  const Expanded(child: Text('Remember me', maxLines: 1, overflow: TextOverflow.ellipsis)),
                  Flexible(
                    child: TextButton(
                      onPressed: () => context.push(const ForgotPasswordScreen()),
                      child: const Text('Forgot password?', maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ]),
                const SizedBox(height: 14),
                AsyncButton(label: 'Sign in', onPressed: _login),
                const SizedBox(height: 24),
                Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text("Don't have an account?", style: TextStyle(color: context.cs.onSurfaceVariant)),
                  TextButton(
                    onPressed: () async {
                      final ok = await context.push<bool>(const RegisterScreen());
                      if (ok == true && context.mounted && widget.popOnSuccess) context.pop();
                    },
                    child: const Text('Create one'),
                  ),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
