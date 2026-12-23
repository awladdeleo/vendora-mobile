import 'package:flutter/material.dart';

import 'package:provider/provider.dart';

import '../core/utils.dart';
import '../state/auth_provider.dart';
import '../state/settings_provider.dart';
import 'common.dart';

/// "or continue with" and the Google / Facebook buttons on the sign-in and sign-up
/// pages. Each works when it is on in the admin (Settings > Social login).
class SocialSignInButtons extends StatefulWidget {
  /// The customer is signed in.
  final VoidCallback onSignedIn;
  const SocialSignInButtons({super.key, required this.onSignedIn});
  @override
  State<SocialSignInButtons> createState() => _SocialSignInButtonsState();
}

class _SocialSignInButtonsState extends State<SocialSignInButtons> {
  String? _busy; // the provider being signed in with

  Future<void> _signIn(String provider, String name) async {
    if (_busy != null) return;
    if (!(context.read<SettingsProvider>().store?.socialLogins.contains(provider) ?? false)) return _soon(context, name);
    setState(() => _busy = provider);
    try {
      final ok = await context.read<AuthProvider>().socialLogin(provider);
      if (ok && mounted) widget.onSignedIn();
    } catch (e) {
      if (mounted) context.snack(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  void _soon(BuildContext context, String name) => context.snack('Sign in with $name is coming soon. Please use another way for now.');

  @override
  Widget build(BuildContext context) {
    final muted = context.cs.onSurfaceVariant;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text('or continue with', style: context.tt.bodySmall?.copyWith(color: muted)),
        ),
        const Expanded(child: Divider()),
      ]),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(child: _SocialButton(label: 'Google', logo: _busy == 'google' ? const ButtonSpinner() : const _GoogleLogo(), onPressed: () => _signIn('google', 'Google'))),
        const SizedBox(width: 12),
        Expanded(child: _SocialButton(label: 'Facebook', logo: _busy == 'facebook' ? const ButtonSpinner() : const _FacebookLogo(), onPressed: () => _signIn('facebook', 'Facebook'))),
      ]),
    ]);
  }
}

class _SocialButton extends StatelessWidget {
  final String label;
  final Widget logo;
  final VoidCallback onPressed;
  const _SocialButton({required this.label, required this.logo, required this.onPressed});

  @override
  Widget build(BuildContext context) => OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 42),
          foregroundColor: context.cs.onSurface,
          padding: const EdgeInsets.symmetric(horizontal: 12),
        ),
        onPressed: onPressed,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          logo,
          const SizedBox(width: 10),
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))),
        ]),
      );
}

/// Google's "G" in its four colours.
class _GoogleLogo extends StatelessWidget {
  const _GoogleLogo();
  @override
  Widget build(BuildContext context) => const SizedBox(width: 20, height: 20, child: CustomPaint(painter: _GooglePainter()));
}

class _GooglePainter extends CustomPainter {
  const _GooglePainter();

  static const _blue = Color(0xFF4285F4), _green = Color(0xFF34A853), _yellow = Color(0xFFFBBC05), _red = Color(0xFFEA4335);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final stroke = s * 0.2;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, s - stroke, s - stroke);
    Paint arc(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    const deg = 3.14159265 / 180;
    // the ring, clockwise from the bar on the right
    canvas.drawArc(rect, -10 * deg, 55 * deg, false, arc(_blue));
    canvas.drawArc(rect, 45 * deg, 90 * deg, false, arc(_green));
    canvas.drawArc(rect, 135 * deg, 90 * deg, false, arc(_yellow));
    canvas.drawArc(rect, 225 * deg, 95 * deg, false, arc(_red));
    // the bar of the G
    canvas.drawRect(Rect.fromLTWH(s * 0.5, s * 0.5 - stroke / 2, s * 0.5 - stroke * 0.05, stroke), Paint()..color = _blue);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Facebook's white "f" on its blue.
class _FacebookLogo extends StatelessWidget {
  const _FacebookLogo();
  @override
  Widget build(BuildContext context) => const Icon(Icons.facebook, size: 22, color: Color(0xFF1877F2));
}
