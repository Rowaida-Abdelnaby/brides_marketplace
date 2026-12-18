import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../firebase_repo.dart';
import '../helpers.dart';
import '../main.dart' show firebaseReady;
import '../models.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'bride.dart';
import 'location.dart';
import 'provider_flow.dart';
import 'provider_shell.dart';

/// Strong-password rules shown under the password field on sign-up.
const _pwRules = <(String, String)>[
  ('At least 8 characters', r'^.{8,}$'),
  ('One uppercase letter (A-Z)', r'[A-Z]'),
  ('One lowercase letter (a-z)', r'[a-z]'),
  ('One number (0-9)', r'[0-9]'),
  ('One symbol (e.g. ! @ # \$ %)', r'[^A-Za-z0-9\s]'),
];

bool _ruleOk(String pattern, String v) => RegExp(pattern).hasMatch(v);

String? _strongPassword(String? v) {
  final p = v ?? '';
  if (p.contains(' ')) return 'Password must not contain spaces';
  final missing = [for (final r in _pwRules) if (!_ruleOk(r.$2, p)) r.$1];
  return missing.isEmpty ? null : 'Password needs: ${missing.join(', ')}';
}

String? _required(String? v) =>
    (v == null || v.trim().isEmpty) ? 'Required' : null;
String? _email(String? v) =>
    (v == null || !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim()))
        ? 'Enter a valid email'
        : null;

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginState();
}

class _LoginState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email0 = TextEditingController();
  final _pass = TextEditingController();
  bool _remember = false;

  @override
  void dispose() {
    _email0.dispose();
    _pass.dispose();
    super.dispose();
  }

  String? _error;

  bool _busy = false;

  Future<void> _forgotPassword() async {
    if (!firebaseReady) {
      toast(context, 'Password reset needs Firebase (demo mode).');
      return;
    }
    final c = TextEditingController(text: _email0.text.trim());
    final email = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset your password'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Enter your email and we will send you a link to choose a new password.'),
          const SizedBox(height: 12),
          TextField(
            controller: c,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(hintText: 'Email'),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Send link')),
        ],
      ),
    );
    c.dispose();
    if (email == null || !mounted) return;
    if (_email(email) != null) {
      toast(context, 'Enter a valid email');
      return;
    }
    final err = await FirebaseRepo.sendPasswordReset(email);
    if (!mounted) return;
    toast(
      context,
      err ?? 'If an account exists for $email, a reset link was sent. Check your Spam folder too.',
    );
  }

  Future<void> _login() async {
    if (_busy || !_form.currentState!.validate()) return;
    if (firebaseReady) {
      setState(() {
        _busy = true;
        _error = null;
      });
      final err = await FirebaseRepo.logIn(_email0.text, _pass.text);
      if (!mounted) return;
      setState(() => _busy = false);
      if (err != null) {
        setState(() => _error = err);
        return;
      }
      if (!FirebaseRepo.emailVerified) {
        // Not verified yet: send a fresh link and wait on the verify screen.
        final sendErr = await FirebaseRepo.sendVerificationEmail();
        if (!mounted) return;
        if (sendErr != null) toast(context, sendErr);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => VerifyEmailScreen(
              email: _email0.text.trim(),
              onVerified: (ctx, r) async {
                await saveRemember(_remember);
                if (ctx.mounted) await enterAfterFirebaseLogin(ctx, r);
              },
            ),
          ),
        );
        return;
      }
      setState(() => _busy = true);
      await saveRemember(_remember);
      if (!mounted) return;
      await enterAfterFirebaseLogin(context, ref);
      if (mounted) setState(() => _busy = false);
      return;
    }
    final profile =
        ref.read(accountsProvider.notifier).login(_email0.text, _pass.text);
    if (profile == null) {
      setState(
        () => _error = 'Wrong email or password. New here? Sign up first.',
      );
      return;
    }
    openHome(context, ref, profile);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: SvgPicture.asset(
                    'assets/images/login.svg',
                    height: 170,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Hello!',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
                ),
                const Text('Welcome back.', style: TextStyle(fontSize: 18)),
                const SizedBox(height: 20),
                AppField(
                  label: 'Email',
                  hint: 'Enter your email',
                  controller: _email0,
                  keyboard: TextInputType.emailAddress,
                  validator: _email,
                ),
                AppField(
                  label: 'Password',
                  hint: 'Enter your password',
                  controller: _pass,
                  obscure: true,
                  validator: _required,
                ),
                Row(
                  children: [
                    Checkbox(
                      value: _remember,
                      onChanged: (v) => setState(() => _remember = v ?? false),
                    ),
                    const Text('Remember me'),
                    const Spacer(),
                    TextButton(
                      onPressed: _forgotPassword,
                      child: const Text(
                        'Forgot password?',
                        style: TextStyle(
                          color: C.plum,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                PrimaryButton(label: 'Log in', onPressed: _busy ? null : _login),
                const SizedBox(height: 14),
                const Center(
                  child: Text(
                    'or sign in with',
                    style: TextStyle(color: C.mauve),
                  ),
                ),
                const SizedBox(height: 10),
                _social('Continue with Google', Icons.g_mobiledata),
                const SizedBox(height: 20),
                const Divider(color: C.mauve),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text("Don't have an account?"),
                    TextButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const SignUpScreen()),
                      ),
                      child: const Text(
                        'Sign up',
                        style: TextStyle(
                          color: C.plum,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _google() async {
    if (_busy) return;
    if (!firebaseReady) {
      toast(context, 'Google sign-in needs Firebase (the app is in demo mode).');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final (err, isNew) = await FirebaseRepo.signInWithGoogle();
    if (!mounted) return;
    if (err != null) {
      setState(() => _busy = false);
      toast(context, err);
      return;
    }
    await saveRemember(_remember);
    if (!mounted) return;
    if (isNew) {
      // First time with Google: take the name and email from Google, then
      // continue the normal sign-up (role, location / provider details).
      final (name, email) = FirebaseRepo.currentNameEmail;
      // Google gives no phone number; the other side needs it after a
      // booking is accepted (Call / WhatsApp).
      final phone = await askPhone(context);
      if (!mounted) return;
      if (phone == null) {
        await FirebaseRepo.signOut();
        setState(() => _busy = false);
        return;
      }
      ref.read(sessionProvider.notifier).update(
            (u) => u.copyWith(name: name.isEmpty ? email.split('@').first : name, email: email, phone: phone),
          );
      setState(() => _busy = false);
      Navigator.push(context, MaterialPageRoute(builder: (_) => const RoleScreen()));
      return;
    }
    await enterAfterFirebaseLogin(context, ref);
    if (mounted) setState(() => _busy = false);
  }

  Widget _social(String label, IconData icon) => OutlinedButton.icon(
        onPressed: _busy ? null : _google,
        icon: Icon(icon, color: C.navy, size: 24),
        label: Text(label, style: const TextStyle(color: C.navy)),
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          side: BorderSide.none,
          minimumSize: const Size.fromHeight(46),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
}

class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});
  @override
  ConsumerState<SignUpScreen> createState() => _SignUpState();
}

class _SignUpState extends ConsumerState<SignUpScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email0 = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  final _phone = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Redraw the password checklist while typing.
    _pass.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    for (final c in [_name, _email0, _pass, _pass2, _phone]) {
      c.dispose();
    }
    super.dispose();
  }

  bool _busy = false;

  Future<void> _next() async {
    if (_busy || !_form.currentState!.validate()) return;
    if (firebaseReady) {
      // Creates the Firebase Auth account now, so a used email is reported
      // here. users/{uid} is written when sign-up is finished.
      setState(() => _busy = true);
      final err = await FirebaseRepo.createAuthAccount(_email0.text, _pass.text);
      if (!mounted) return;
      setState(() => _busy = false);
      if (err != null) {
        toast(context, err);
        return;
      }
    } else if (ref.read(accountsProvider.notifier).exists(_email0.text)) {
      toast(context, 'This email is already registered. Please log in.');
      return;
    }
    ref.read(draftPasswordProvider.notifier).set(_pass.text);
    ref.read(sessionProvider.notifier).update(
          (u) => u.copyWith(
            name: _name.text.trim(),
            email: _email0.text.trim(),
            phone: _phone.text.trim(),
          ),
        );
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => firebaseReady
            ? VerifyEmailScreen(
                email: _email0.text.trim(),
                onVerified: (ctx, _) async {
                  await Navigator.push(
                    ctx,
                    MaterialPageRoute(builder: (_) => const RoleScreen()),
                  );
                },
              )
            : const OtpScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: backBar(title: 'Create account'),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: SvgPicture.asset(
                    'assets/images/welcome_cats.svg',
                    height: 110,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Welcome!',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 16),
                AppField(
                  label: 'Name',
                  hint: 'Enter your name',
                  controller: _name,
                  validator: _required,
                ),
                AppField(
                  label: 'Email',
                  hint: 'Enter your email',
                  controller: _email0,
                  keyboard: TextInputType.emailAddress,
                  validator: _email,
                ),
                AppField(
                  label: 'Password',
                  hint: 'Enter your password',
                  controller: _pass,
                  obscure: true,
                  validator: _strongPassword,
                ),
                _PasswordChecklist(password: _pass.text),
                AppField(
                  label: 'Confirm password',
                  hint: 'Re-enter your password',
                  controller: _pass2,
                  obscure: true,
                  validator: (v) => (v == null || v.isEmpty)
                      ? 'Please confirm your password'
                      : (v != _pass.text ? 'Passwords do not match' : null),
                ),
                AppField(
                  label: 'Phone number',
                  hint: 'e.g. 01012345678',
                  controller: _phone,
                  keyboard: TextInputType.phone,
                  maxLength: 11,
                  formatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) => (v == null ||
                          !RegExp(r'^01[0125]\d{8}$').hasMatch(v))
                      ? 'Enter an 11-digit mobile number starting with 010, 011, 012 or 015'
                      : null,
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: PrimaryButton(
                    label: 'Next',
                    icon: Icons.arrow_forward,
                    onPressed: _busy ? null : _next,
                    compact: true,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Live list of the password rules, each ticked when met.
class _PasswordChecklist extends StatelessWidget {
  const _PasswordChecklist({required this.password});
  final String password;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14, left: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final r in _pwRules)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(children: [
                Icon(
                  _ruleOk(r.$2, password) ? Icons.check_circle : Icons.radio_button_unchecked,
                  size: 16,
                  color: _ruleOk(r.$2, password) ? Colors.green : C.grey,
                ),
                const SizedBox(width: 6),
                Text(
                  r.$1,
                  style: TextStyle(
                    fontSize: 12,
                    color: _ruleOk(r.$2, password) ? Colors.green.shade700 : C.mauve,
                  ),
                ),
              ]),
            ),
        ],
      ),
    );
  }
}

/// Signs the profile in and opens the bride or provider home screen.
void openHome(BuildContext context, WidgetRef ref, UserProfile p) {
  ref.read(sessionProvider.notifier).signIn(p);
  Navigator.pushAndRemoveUntil(
    context,
    MaterialPageRoute(
      builder: (_) =>
          p.role == Role.provider ? const ProviderShell() : const BrideShell(),
    ),
    (_) => false,
  );
}

/// Asks for an Egyptian mobile number (null when cancelled).
Future<String?> askPhone(BuildContext context) {
  final c = TextEditingController();
  final key = GlobalKey<FormState>();
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      title: const Text('Your phone number'),
      content: Form(
        key: key,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('It is shared only after a booking is accepted, so you can call or WhatsApp each other.',
              style: TextStyle(color: C.mauve, fontSize: 13)),
          const SizedBox(height: 10),
          TextFormField(
            controller: c,
            keyboardType: TextInputType.phone,
            maxLength: 11,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(hintText: 'e.g. 01012345678'),
            validator: (v) => (v == null || !RegExp(r'^01[0125]\d{8}$').hasMatch(v))
                ? 'Enter an 11-digit number starting with 010, 011, 012 or 015'
                : null,
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        TextButton(
          onPressed: () {
            if (key.currentState!.validate()) Navigator.pop(ctx, c.text);
          },
          child: const Text('Continue'),
        ),
      ],
    ),
  );
}

/// "Remember me": keep the user signed in the next time the app opens.
Future<void> saveRemember(bool v) async {
  try {
    await (await SharedPreferences.getInstance()).setBool('remember', v);
  } catch (_) {}
}

/// After a verified Firebase log in: loads users/{uid} and opens the app.
/// Returns false (and signs out) when the profile could not be loaded.
Future<bool> enterAfterFirebaseLogin(BuildContext context, WidgetRef ref) async {
  try {
    final p = await FirebaseRepo.loadProfile();
    if (context.mounted) openHome(context, ref, p);
    return true;
  } catch (e) {
    await FirebaseRepo.signOut();
    if (context.mounted) toast(context, 'Could not load your profile: $e');
    return false;
  }
}

/// Shown at start-up when "Remember me" kept the user signed in.
class ResumeSessionScreen extends ConsumerStatefulWidget {
  const ResumeSessionScreen({super.key});
  @override
  ConsumerState<ResumeSessionScreen> createState() => _ResumeSessionState();
}

class _ResumeSessionState extends ConsumerState<ResumeSessionScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final ok = await enterAfterFirebaseLogin(context, ref);
      if (!ok && mounted) {
        Navigator.pushReplacement(
            context, MaterialPageRoute(builder: (_) => const LoginScreen()));
      }
    });
  }

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

/// Real email verification (Firebase): the user opens the link sent to their
/// email. The screen checks every few seconds and continues by itself.
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key, required this.email, required this.onVerified});
  final String email;
  final Future<void> Function(BuildContext context, WidgetRef ref) onVerified;
  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailState();
}

class _VerifyEmailState extends ConsumerState<VerifyEmailScreen> {
  Timer? _poll;
  Timer? _cooldown;
  int _left = 60;
  bool _checking = false;
  bool _done = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _startCooldown();
    _poll = Timer.periodic(const Duration(seconds: 4), (_) => _check(silent: true));
  }

  @override
  void dispose() {
    _poll?.cancel();
    _cooldown?.cancel();
    super.dispose();
  }

  void _startCooldown() {
    _cooldown?.cancel();
    setState(() => _left = 60);
    _cooldown = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_left <= 1) t.cancel();
      if (mounted) setState(() => _left = _left > 0 ? _left - 1 : 0);
    });
  }

  Future<void> _check({bool silent = false}) async {
    if (_checking || _done) return;
    _checking = true;
    if (!silent) setState(() => _error = null);
    try {
      final ok = await FirebaseRepo.checkEmailVerified();
      if (!mounted) return;
      if (ok) {
        _done = true;
        _poll?.cancel();
        await widget.onVerified(context, ref);
        _done = false; // allow again if the user comes back to this screen
      } else if (!silent) {
        setState(() => _error = 'Your email is not verified yet. Open the link in the email first.');
      }
    } catch (e) {
      if (!silent && mounted) setState(() => _error = 'Could not check: $e');
    } finally {
      _checking = false;
    }
  }

  Future<void> _resend() async {
    final err = await FirebaseRepo.sendVerificationEmail();
    if (!mounted) return;
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    _startCooldown();
    toast(context, 'A new link was sent to ${widget.email}');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: backBar(),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Center(
                child: Icon(Icons.mark_email_unread_outlined, size: 72, color: C.plum),
              ),
              const SizedBox(height: 16),
              const Text(
                'Verify your email',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                'We sent a verification link to ${widget.email}. '
                'Open the email and tap the link, then come back here.',
                style: const TextStyle(color: C.mauve, fontSize: 15),
              ),
              const SizedBox(height: 4),
              const Text(
                "Can't find it? Check your Spam or Junk folder.",
                style: TextStyle(color: C.grey, fontSize: 12),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_error!, style: const TextStyle(color: Colors.red)),
                ),
              const SizedBox(height: 24),
              PrimaryButton(label: "I've verified, continue", onPressed: () => _check()),
              const SizedBox(height: 8),
              Center(
                child: _left > 0
                    ? Text('Resend email in ${_left}s', style: const TextStyle(color: C.mauve))
                    : TextButton(
                        onPressed: _resend,
                        child: const Text(
                          'Resend email',
                          style: TextStyle(color: C.plum, fontWeight: FontWeight.w700),
                        ),
                      ),
              ),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Change email', style: TextStyle(color: C.mauve)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Demo mode only (Firebase not connected): fake code 1234.
class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({super.key});
  @override
  ConsumerState<OtpScreen> createState() => _OtpState();
}

class _OtpState extends ConsumerState<OtpScreen> {
  final _ctrls = List.generate(4, (_) => TextEditingController());
  final _nodes = List.generate(4, (_) => FocusNode());
  Timer? _timer;
  int _left = 20;
  String? _error;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _left = 20);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_left <= 1) {
        t.cancel();
      }
      if (mounted) setState(() => _left = _left > 0 ? _left - 1 : 0);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in _ctrls) {
      c.dispose();
    }
    for (final n in _nodes) {
      n.dispose();
    }
    super.dispose();
  }

  void _confirm() {
    final code = _ctrls.map((c) => c.text).join();
    if (code == demoOtp) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const RoleScreen()),
      );
    } else {
      setState(() => _error = 'Wrong code. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = ref.watch(sessionProvider).phone;
    return Scaffold(
      appBar: backBar(),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Enter the code',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                'We sent a code to $phone',
                style: const TextStyle(color: C.mauve, fontSize: 15),
              ),
              const SizedBox(height: 4),
              const Text(
                'Demo mode: use 1234',
                style: TextStyle(color: C.grey, fontSize: 12),
              ),
              const SizedBox(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(4, (i) {
                  return SizedBox(
                    width: 64,
                    height: 64,
                    child: TextField(
                      controller: _ctrls[i],
                      focusNode: _nodes[i],
                      autofocus: i == 0,
                      textAlign: TextAlign.center,
                      keyboardType: TextInputType.number,
                      maxLength: 1,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        counterText: '',
                        filled: true,
                        fillColor: Colors.white,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: C.navy),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: C.plum, width: 2),
                        ),
                      ),
                      onChanged: (v) {
                        setState(() => _error = null);
                        if (v.isNotEmpty && i < 3) _nodes[i + 1].requestFocus();
                        if (v.isEmpty && i > 0) _nodes[i - 1].requestFocus();
                      },
                    ),
                  );
                }),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              const SizedBox(height: 16),
              Center(
                child: _left > 0
                    ? Text(
                        'Resend code in ${_left}s',
                        style: const TextStyle(color: C.mauve),
                      )
                    : TextButton(
                        onPressed: _startTimer,
                        child: const Text(
                          'Resend code',
                          style: TextStyle(
                            color: C.plum,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 16),
              PrimaryButton(label: 'Confirm', onPressed: _confirm),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    'Change phone number',
                    style: TextStyle(color: C.mauve),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RoleScreen extends ConsumerStatefulWidget {
  const RoleScreen({super.key});
  @override
  ConsumerState<RoleScreen> createState() => _RoleState();
}

class _RoleState extends ConsumerState<RoleScreen> {
  Role _role = Role.bride;

  void _continue() {
    ref.read(sessionProvider.notifier).update((u) => u.copyWith(role: _role));
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _role == Role.bride
            ? const LocationIntroScreen()
            : const ProviderInfoScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: backBar(),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Let's get started!",
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              const Text('Create your account', style: TextStyle(fontSize: 18)),
              const SizedBox(height: 6),
              const Text(
                'Are you a bride or a service provider?',
                style: TextStyle(color: C.mauve),
              ),
              const SizedBox(height: 20),
              _card(
                Role.bride,
                Icons.person_outline,
                'Bride',
                'I want to book a service',
              ),
              const SizedBox(height: 14),
              _card(
                Role.provider,
                Icons.camera_alt_outlined,
                'Service provider',
                "I'm a photographer or makeup artist",
              ),
              const Spacer(),
              PrimaryButton(label: 'Continue', onPressed: _continue),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card(Role r, IconData icon, String title, String sub) {
    final sel = _role == r;
    return GestureDetector(
      onTap: () => setState(() => _role = r),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: sel ? Colors.white : const Color(0xFFD9D4DC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: sel ? C.navy : Colors.transparent),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: C.navy,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: Colors.white),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  Text(
                    sub,
                    style: const TextStyle(color: C.mauve, fontSize: 13),
                  ),
                ],
              ),
            ),
            Icon(
              sel ? Icons.check_circle : Icons.radio_button_unchecked,
              color: C.navy,
            ),
          ],
        ),
      ),
    );
  }
}
