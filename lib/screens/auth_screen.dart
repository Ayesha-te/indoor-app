import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../widgets/brand.dart';
import 'watch_screen.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool register = false;
  bool busy = false;
  String? error;
  final name = TextEditingController();
  final email = TextEditingController();
  final pass = TextEditingController();

  Future<void> submit() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (register) {
        await Api.i.register(name.text, email.text, pass.text);
      } else {
        await Api.i.login(email.text, pass.text);
      }
    } on ApiException catch (e) {
      setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> watchByCode() async {
    final code = await askCode(context, title: 'Watch a match', hint: 'Match code from the organiser');
    if (code == null || !mounted) return;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => WatchScreen(code: code)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 12),
                    const Center(child: BrandMark(size: 76)),
                    const SizedBox(height: 22),
                    Text(
                      'Indoor Cricket\nOnline',
                      textAlign: TextAlign.center,
                      style: T.display(38, w: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Real cricket, ball by ball, from your phone.\nNo running required.',
                      textAlign: TextAlign.center,
                      style: T.body(15, color: C.muted),
                    ),
                    const SizedBox(height: 30),
                    Panel(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _Segment(
                            register: register,
                            onChange: (v) => setState(() {
                              register = v;
                              error = null;
                            }),
                          ),
                          const SizedBox(height: 18),
                          AnimatedSize(
                            duration: const Duration(milliseconds: 220),
                            child: register
                                ? Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: TextField(
                                      controller: name,
                                      textCapitalization: TextCapitalization.words,
                                      decoration: const InputDecoration(labelText: 'Your name', prefixIcon: Icon(Icons.person_outline_rounded)),
                                    ),
                                  )
                                : const SizedBox(width: double.infinity),
                          ),
                          TextField(
                            controller: email,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.alternate_email_rounded)),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: pass,
                            obscureText: true,
                            onSubmitted: (_) => submit(),
                            decoration: InputDecoration(
                              labelText: 'Password',
                              helperText: register ? 'At least 6 characters' : null,
                              prefixIcon: const Icon(Icons.lock_outline_rounded),
                            ),
                          ),
                          if (error != null) ...[
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                const Icon(Icons.error_outline_rounded, color: C.red, size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(error!, style: T.body(13, color: C.red)),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 18),
                          PrimaryButton(label: register ? 'Create account' : 'Sign in', busy: busy, onTap: submit),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Center(
                      child: TextButton.icon(
                        onPressed: watchByCode,
                        icon: const Icon(Icons.live_tv_rounded, size: 18, color: C.muted),
                        label: Text(
                          'Just watching? Enter a match code',
                          style: T.body(14, color: C.muted, w: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({required this.register, required this.onChange});
  final bool register;
  final ValueChanged<bool> onChange;
  @override
  Widget build(BuildContext context) {
    Widget tab(String label, bool v) => Expanded(
      child: GestureDetector(
        onTap: () => onChange(v),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: register == v ? C.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: register == v ? C.line : Colors.transparent),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: T.body(14, color: register == v ? C.text : C.muted, w: FontWeight.w700),
          ),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(4)),
      child: Row(children: [tab('Sign in', false), tab('Create account', true)]),
    );
  }
}

/// Bottom sheet that asks for a 6-letter match code.
Future<String?> askCode(BuildContext context, {required String title, String hint = 'Match code'}) {
  final c = TextEditingController();
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: C.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(6))),
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(22, 22, 22, 22 + MediaQuery.of(ctx).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: T.display(22)),
          const SizedBox(height: 14),
          TextField(
            controller: c,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            textAlign: TextAlign.center,
            maxLength: 6,
            style: T.display(30, w: FontWeight.w800).copyWith(letterSpacing: 8),
            decoration: InputDecoration(hintText: 'ABC123', counterText: '', helperText: hint),
            onSubmitted: (v) => Navigator.pop(ctx, v.trim().toUpperCase()),
          ),
          const SizedBox(height: 16),
          PrimaryButton(label: 'Continue', onTap: () => Navigator.pop(ctx, c.text.trim().toUpperCase())),
        ],
      ),
    ),
  ).then((v) => (v == null || v.isEmpty) ? null : v);
}
