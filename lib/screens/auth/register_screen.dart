import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils.dart';
import '../../state/auth_provider.dart';
import '../../widgets/common.dart';
import '../pages/static_page_screen.dart';
import 'login_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _agree = false;

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (!_agree) {
      context.snack('Please accept the terms to continue', error: true);
      return;
    }
    try {
      await context.read<AuthProvider>().register(name: _name.text, email: _email.text, phone: _phone.text, password: _password.text);
      if (!mounted) return;
      context.snack('Account created. Welcome to Vendora!');
      context.pop(true);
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
                Text('Create account', style: context.tt.headlineMedium),
                const SizedBox(height: 8),
                Text('Join millions of shoppers and get 10% off your first order.', style: TextStyle(color: context.cs.onSurfaceVariant)),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Full name', prefixIcon: Icon(Icons.person_outline)),
                  validator: (v) => validateRequired(v, 'Name'),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline)),
                  validator: validateEmail,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone', prefixIcon: Icon(Icons.phone_outlined)),
                  validator: validatePhone,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _password,
                  obscureText: _obscure,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  validator: validatePassword,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _confirm,
                  obscureText: _obscure,
                  decoration: const InputDecoration(labelText: 'Confirm password', prefixIcon: Icon(Icons.lock_outline)),
                  validator: (v) => v != _password.text ? 'Passwords do not match' : null,
                ),
                const SizedBox(height: 10),
                Row(children: [
                  Checkbox(value: _agree, onChanged: (v) => setState(() => _agree = v!)),
                  Expanded(
                    child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
                      const Text('I agree to the '),
                      InkWell(
                        onTap: () => context.push(const StaticPageScreen(page: StaticPage.terms)),
                        child: Text('Terms', style: TextStyle(color: context.cs.primary, fontWeight: FontWeight.w600)),
                      ),
                      const Text(' and '),
                      InkWell(
                        onTap: () => context.push(const StaticPageScreen(page: StaticPage.privacy)),
                        child: Text('Privacy Policy', style: TextStyle(color: context.cs.primary, fontWeight: FontWeight.w600)),
                      ),
                    ]),
                  ),
                ]),
                const SizedBox(height: 16),
                AsyncButton(label: 'Create account', onPressed: _submit),
                const SizedBox(height: 22),
                const SocialLoginRow(),
                const SizedBox(height: 16),
                Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text('Already have an account?', style: TextStyle(color: context.cs.onSurfaceVariant)),
                  TextButton(onPressed: () => context.pop(), child: const Text('Sign in')),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
