import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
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
  final _email = TextEditingController(text: AppConfig.demoEmail);
  final _password = TextEditingController(text: AppConfig.demoPassword);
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
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline)),
                  validator: validateEmail,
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
                  validator: validatePassword,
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
                Row(children: [
                  const Expanded(child: Divider()),
                  Flexible(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('or continue with', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall))),
                  const Expanded(child: Divider()),
                ]),
                const SizedBox(height: 18),
                const SocialLoginRow(),
                const SizedBox(height: 28),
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
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: context.cs.primary.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(2)),
                  child: Text('Demo: ${AppConfig.demoEmail} / ${AppConfig.demoPassword}',
                      textAlign: TextAlign.center, style: TextStyle(color: context.cs.primary, fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class SocialLoginRow extends StatelessWidget {
  const SocialLoginRow({super.key});

  Future<void> _go(BuildContext context, String provider) async {
    try {
      await context.read<AuthProvider>().socialLogin(provider);
      if (!context.mounted) return;
      context.snack('Signed in with ${provider[0].toUpperCase()}${provider.substring(1)}');
      Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (context.mounted) context.snack(e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget b(String p, IconData icon, Color color) => Expanded(
          child: AsyncButton(label: '', outlined: true, icon: icon, color: color, onPressed: () => _go(context, p)),
        );
    return Row(children: [
      b('google', Icons.g_mobiledata_rounded, const Color(0xFFDB4437)),
      const SizedBox(width: 12),
      b('facebook', Icons.facebook, const Color(0xFF1877F2)),
      const SizedBox(width: 12),
      b('apple', Icons.apple, context.cs.onSurface),
    ]);
  }
}
