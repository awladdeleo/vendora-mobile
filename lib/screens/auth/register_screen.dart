import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state/settings_provider.dart';

import '../../data/repository.dart';

import '../../core/utils.dart';
import '../../state/auth_provider.dart';
import '../../widgets/auth_layout.dart';
import '../../widgets/common.dart';
import '../pages/static_page_screen.dart';
import '../../widgets/app_header.dart';
import '../../widgets/social_buttons.dart';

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

  /// field -> the server's message for it (e.g. e-mail or phone already used)
  Map<String, String> _errors = {};

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _errors = {});
    if (!_form.currentState!.validate()) return;
    if (!_agree) {
      context.snack('Please accept the terms to continue', error: true);
      return;
    }
    try {
      await context.read<AuthProvider>().register(
        name: _name.text,
        email: _email.text,
        phone: _phone.text,
        password: _password.text,
      );
      if (!mounted) return;
      final store = context.read<SettingsProvider>().storeName;
      context.snack(
        'Welcome to $store! Check your e-mail to activate your account.',
      );
      context.pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      const fields = {'name', 'email', 'phone', 'password'};
      if (e.errors.keys.any(fields.contains)) {
        setState(
          () => _errors = {
            for (final f in fields)
              if (e.errors[f]?.isNotEmpty ?? false) f: e.errors[f]!.first,
          },
        );
        _form.currentState!.validate();
      } else {
        context.snack(e.message, error: true);
      }
    } catch (e) {
      if (mounted) context.snack(e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppHeader(),
      body: AuthLayout(
        icon: Icons.person_add_alt_1_rounded,
        title: 'Create account',
        subtitle:
            'Sign up to check out faster, track your orders and save your wishlist.',
        footer: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Already have an account?',
              style: TextStyle(color: context.cs.onSurfaceVariant),
            ),
            TextButton(
              onPressed: () => context.pop(),
              child: const Text('Sign in'),
            ),
          ],
        ),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Full name',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (v) =>
                    validateRequired(v, 'Name') ??
                    (v!.trim().length < 3 ? 'At least 3 characters' : null) ??
                    _errors['name'],
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.mail_outline),
                ),
                validator: (v) => validateEmail(v) ?? _errors['email'],
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Phone',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                validator: (v) => validatePhone(v) ?? _errors['phone'],
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _password,
                obscureText: _obscure,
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
                validator: (v) => validatePassword(v) ?? _errors['password'],
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _confirm,
                obscureText: _obscure,
                decoration: const InputDecoration(
                  labelText: 'Confirm password',
                  prefixIcon: Icon(Icons.lock_outline),
                ),
                validator: (v) =>
                    v != _password.text ? 'Passwords do not match' : null,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Checkbox(
                    value: _agree,
                    onChanged: (v) => setState(() => _agree = v!),
                  ),
                  Expanded(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text('I agree to the '),
                        InkWell(
                          onTap: () => context.push(
                            const StaticPageScreen(page: StaticPage.terms),
                          ),
                          child: Text(
                            'Terms',
                            style: TextStyle(
                              color: context.cs.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const Text(' and '),
                        InkWell(
                          onTap: () => context.push(
                            const StaticPageScreen(page: StaticPage.privacy),
                          ),
                          child: Text(
                            'Privacy Policy',
                            style: TextStyle(
                              color: context.cs.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              AsyncButton(label: 'Create account', onPressed: _submit),
              const SizedBox(height: 16),
              SocialSignInButtons(
                onSignedIn: () {
                  context.snack('Welcome to ${context.read<SettingsProvider>().storeName}!');
                  context.pop(true);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
