import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/providers.dart';
import '../services/firebase_services.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Shown for a split second while Firebase restores the session.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.bg,
        body: Center(child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1), duration: const Duration(milliseconds: 700), curve: Curves.easeOutBack,
          builder: (_, v, c) => Opacity(opacity: v.clamp(0.0, 1.0), child: Transform.scale(scale: .85 + .15 * v, child: c)),
          child: Image.asset('assets/images/brand/gadedly.png', width: 210),
        )),
      );
}

/// Mockup 1 — welcome screen with warm interior photo, brand and Get Started / Log In.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});
  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _zoom = AnimationController(vsync: this, duration: const Duration(seconds: 20))..repeat(reverse: true);
  @override
  void dispose() { _zoom.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Stack(children: [
        // slowly drifting photo
        Positioned(top: 0, left: 0, right: 0, height: h * .62, child: ClipRect(child: AnimatedBuilder(
          animation: _zoom,
          builder: (_, c) => Transform.scale(scale: 1.05 + .1 * Curves.easeInOut.transform(_zoom.value), alignment: Alignment.topCenter, child: c),
          child: Image.asset('assets/images/brand/hero-sofa.jpg', fit: BoxFit.cover),
        ))),
        Positioned(top: 0, left: 0, right: 0, height: h * .62, child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, .45, 1],
          colors: [fade(const Color(0xFFE9D9C2), .25), fade(const Color(0xFFF1E5D4), .55), AppColors.bg],
        )))),
        SafeArea(child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 0, 28, 20),
          child: Column(children: [
            const Spacer(flex: 5),
            FadeSlideIn(child: Image.asset('assets/images/brand/gadedly.png', width: 230)),
            const SizedBox(height: 10),
            FadeSlideIn(index: 1, child: Text('Renew. Reimagine. Relax.', style: ui(15, weight: FontWeight.w600, color: AppColors.ink2))),
            const SizedBox(height: 18),
            FadeSlideIn(index: 2, child: Text('Your all-in-one platform for furniture renovation,\nrepair, customization and restoration.', textAlign: TextAlign.center, style: ui(13.5, color: AppColors.muted, height: 1.5))),
            const Spacer(flex: 2),
            FadeSlideIn(index: 3, child: SizedBox(width: double.infinity, child: FilledButton(
              onPressed: () => Navigator.push(context, fadeRoute(const RegisterScreen())), child: const Text('Get Started'),
            ))),
            const SizedBox(height: 6),
            TextButton(onPressed: () => Navigator.push(context, fadeRoute(const LoginScreen())), child: Text('Log In', style: ui(14, weight: FontWeight.w700, color: AppColors.forest).copyWith(decoration: TextDecoration.underline))),
            TextButton.icon(
              onPressed: () => showModalBottomSheet(context: context, backgroundColor: AppColors.bg, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
                  builder: (_) => const SafeArea(child: Padding(padding: EdgeInsets.fromLTRB(20, 20, 20, 12), child: DemoAccountsPanel()))),
              icon: const Icon(Icons.play_circle_outline_rounded, size: 18), label: Text('Try a demo account', style: ui(13, weight: FontWeight.w700, color: AppColors.muted)),
            ),
          ]),
        )),
      ]),
    );
  }
}

class _AuthScaffold extends StatelessWidget {
  final String title, subtitle;
  final Widget child;
  const _AuthScaffold({required this.title, required this.subtitle, required this.child});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(leading: IconButton(icon: const Icon(Icons.arrow_back_rounded), tooltip: 'Back', onPressed: () => Navigator.maybePop(context))),
        body: SafeArea(
          top: false,
          child: ListView(padding: const EdgeInsets.fromLTRB(24, 0, 24, 24), children: [
            Image.asset('assets/images/brand/mark.png', height: 54, alignment: Alignment.centerLeft),
            const SizedBox(height: 18),
            FadeSlideIn(child: Text(title, style: display(30))),
            const SizedBox(height: 6),
            Text(subtitle, style: ui(14, color: AppColors.muted)),
            const SizedBox(height: 26),
            FadeSlideIn(index: 1, child: child),
          ]),
        ),
      );
}

String? _emailV(String? v) {
  if (v == null || v.trim().isEmpty) return 'Email is required.';
  if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(v.trim())) return 'Please enter a valid email address.';
  return null;
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController(), _pass = TextEditingController();
  bool _busy = false, _hide = true;
  String? _error;
  @override
  void dispose() { _email.dispose(); _pass.dispose(); super.dispose(); }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await context.read<SessionProvider>().auth.login(_email.text, _pass.text);
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      setState(() => _error = AuthService.message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgot() async {
    if (_emailV(_email.text) != null) { setState(() => _error = 'Enter your email above first, then tap “Forgot password?”.'); return; }
    try {
      await context.read<SessionProvider>().auth.resetPassword(_email.text);
      if (mounted) showSnack(context, 'Password reset email sent to ${_email.text.trim()}');
    } catch (e) {
      if (mounted) showSnack(context, AuthService.message(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) => _AuthScaffold(
        title: 'Welcome back',
        subtitle: 'Log in to continue renovating.',
        child: Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextFormField(controller: _email, keyboardType: TextInputType.emailAddress, autofillHints: const [AutofillHints.email], textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline_rounded)), validator: _emailV),
            const SizedBox(height: 14),
            TextFormField(controller: _pass, obscureText: _hide, autofillHints: const [AutofillHints.password], onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(labelText: 'Password', prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined), onPressed: () => setState(() => _hide = !_hide), tooltip: _hide ? 'Show password' : 'Hide password')),
                validator: (v) => (v == null || v.isEmpty) ? 'Password is required.' : null),
            Align(alignment: Alignment.centerRight, child: TextButton(onPressed: _forgot, child: const Text('Forgot password?'))),
            AnimatedSize(duration: const Duration(milliseconds: 250), child: _error == null ? const SizedBox(width: double.infinity) : _ErrorBox(_error!)),
            const SizedBox(height: 6),
            FilledButton(onPressed: _busy ? null : _submit, child: _busy ? const _Spinner() : const Text('Log In')),
            const SizedBox(height: 14),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('New to Gadedly?', style: ui(14, color: AppColors.muted)),
              TextButton(onPressed: () => Navigator.pushReplacement(context, fadeRoute(const RegisterScreen())), child: const Text('Create account')),
            ]),
            const SizedBox(height: 10),
            const DemoAccountsPanel(),
          ]),
        ),
      );
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(), _email = TextEditingController(), _pass = TextEditingController(), _confirm = TextEditingController();
  bool _busy = false, _hide = true;
  String? _error;
  double _strength = 0;
  @override
  void dispose() { for (final c in [_name, _email, _pass, _confirm]) { c.dispose(); } super.dispose(); }

  void _measure(String v) {
    var s = 0;
    if (v.length >= 8) s++;
    if (RegExp(r'[A-Z]').hasMatch(v) && RegExp(r'[a-z]').hasMatch(v)) s++;
    if (RegExp(r'\d').hasMatch(v)) s++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(v) || v.length >= 12) s++;
    setState(() => _strength = s / 4);
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await context.read<SessionProvider>().auth.register(name: _name.text, email: _email.text, password: _pass.text);
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      setState(() => _error = AuthService.message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _AuthScaffold(
        title: 'Create account',
        subtitle: 'It takes 30 seconds — no address needed until you order.',
        child: Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextFormField(controller: _name, textCapitalization: TextCapitalization.words, textInputAction: TextInputAction.next, autofillHints: const [AutofillHints.name],
                decoration: const InputDecoration(labelText: 'Full name', prefixIcon: Icon(Icons.person_outline_rounded)),
                validator: (v) => (v == null || v.trim().length < 2) ? 'Please enter your full name.' : null),
            const SizedBox(height: 14),
            TextFormField(controller: _email, keyboardType: TextInputType.emailAddress, textInputAction: TextInputAction.next, autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline_rounded)), validator: _emailV),
            const SizedBox(height: 14),
            TextFormField(controller: _pass, obscureText: _hide, onChanged: _measure, textInputAction: TextInputAction.next, autofillHints: const [AutofillHints.newPassword],
                decoration: InputDecoration(labelText: 'Password', helperText: '8+ characters with letters and numbers', prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined), onPressed: () => setState(() => _hide = !_hide))),
                validator: (v) {
                  if (v == null || v.length < 8) return 'Password must be at least 8 characters.';
                  if (!RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'\d').hasMatch(v)) return 'Use both letters and numbers.';
                  return null;
                }),
            const SizedBox(height: 8),
            ClipRRect(borderRadius: BorderRadius.circular(4), child: TweenAnimationBuilder<double>(
              tween: Tween(end: _strength), duration: const Duration(milliseconds: 300),
              builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: 4, backgroundColor: AppColors.border, color: Color.lerp(AppColors.error, AppColors.success, v)),
            )),
            const SizedBox(height: 14),
            TextFormField(controller: _confirm, obscureText: _hide, onFieldSubmitted: (_) => _submit(),
                decoration: const InputDecoration(labelText: 'Confirm password', prefixIcon: Icon(Icons.lock_reset_rounded)),
                validator: (v) => v != _pass.text ? 'Passwords do not match.' : null),
            const SizedBox(height: 18),
            AnimatedSize(duration: const Duration(milliseconds: 250), child: _error == null ? const SizedBox(width: double.infinity) : _ErrorBox(_error!)),
            FilledButton(onPressed: _busy ? null : _submit, child: _busy ? const _Spinner() : const Text('Create account')),
            const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('Already have an account?', style: ui(14, color: AppColors.muted)),
              TextButton(onPressed: () => Navigator.pushReplacement(context, fadeRoute(const LoginScreen())), child: const Text('Log in')),
            ]),
          ]),
        ),
      );
}

class _ErrorBox extends StatelessWidget {
  final String text;
  const _ErrorBox(this.text);
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppColors.errorBg, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [const Icon(Icons.error_outline, color: AppColors.error, size: 20), const SizedBox(width: 10), Expanded(child: Text(text, style: ui(13, color: AppColors.error, weight: FontWeight.w600)))]),
      );
}

class _Spinner extends StatelessWidget {
  const _Spinner();
  @override
  Widget build(BuildContext context) => const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white));
}

/// One-tap demo logins — one account per app type. Accounts are created automatically on first use.
class DemoAccountsPanel extends StatefulWidget {
  const DemoAccountsPanel({super.key});
  @override
  State<DemoAccountsPanel> createState() => _DemoAccountsPanelState();
}

class _DemoAccountsPanelState extends State<DemoAccountsPanel> {
  String? _busy;
  static const _icons = [Icons.person_outline_rounded, Icons.storefront_outlined, Icons.handyman_outlined, Icons.design_services_outlined];

  Future<void> _go(DemoAccount a) async {
    setState(() => _busy = a.email);
    try {
      await context.read<SessionProvider>().auth.loginDemo(a);
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) showSnack(context, AuthService.message(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppColors.linen, borderRadius: BorderRadius.circular(AppRadius.lg)),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Demo accounts', style: ui(14, weight: FontWeight.w800)),
          Text('Tap to sign in — each opens a different app.', style: ui(12, color: AppColors.muted)),
          const SizedBox(height: 8),
          for (final (i, a) in AuthService.demoAccounts.indexed)
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _busy == null ? () => _go(a) : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                  child: Row(children: [
                    Container(width: 36, height: 36, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)), child: Icon(_icons[i], size: 19, color: AppColors.forest)),
                    const SizedBox(width: 10),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(a.label, style: ui(13, weight: FontWeight.w800)),
                      Text('${a.email} · ${a.password}', style: ui(11, color: AppColors.muted)),
                    ])),
                    if (_busy == a.email) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) else const Icon(Icons.login_rounded, size: 18, color: AppColors.muted),
                  ]),
                ),
              ),
            ),
        ]),
      );
}
