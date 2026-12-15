import 'package:material_ui/material_ui.dart';
import '../config/float_config.dart';
import '../state/float_controller.dart';
import '../theme/float_theme.dart';
import '../widgets/float_avatar.dart';
import '../widgets/float_brand_logo.dart';

class LoginScreen extends StatefulWidget {
  final FloatController controller;

  const LoginScreen({super.key, required this.controller});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _isSignUp = false;
  bool _loading = false;
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();
  final _sandboxNameCtrl = TextEditingController();
  bool _acceptedTerms = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _confirmPassCtrl.dispose();
    _sandboxNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitCloudAuth() async {
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;
    if (!email.contains('@') || !email.contains('.')) {
      widget.controller.showToast('Enter a valid email address.');
      return;
    }
    if (pass.length < 8) {
      widget.controller.showToast('Use at least 8 characters for your password.');
      return;
    }
    if (_isSignUp && pass != _confirmPassCtrl.text) {
      widget.controller.showToast('Passwords do not match.');
      return;
    }
    if (_isSignUp && !_acceptedTerms) {
      widget.controller.showToast('Accept the Terms and Community Guidelines first.');
      return;
    }
    setState(() => _loading = true);
    try {
      if (_isSignUp) {
        final res = await widget.controller.cloud.signUpWithPassword(email, pass);
        if (res.session != null) {
          widget.controller.showToast('Account created! Complete your profile.');
          await widget.controller.syncCloudSession();
        } else {
          widget.controller.showToast('Check your email to confirm your account.');
        }
      } else {
        await widget.controller.cloud.signInWithPassword(email, pass);
        widget.controller.showToast('Signed in!');
        await widget.controller.syncCloudSession();
      }
    } catch (e) {
      widget.controller.showToast(e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _sendMagicLink() async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty) {
      widget.controller.showToast('Enter your email address first.');
      return;
    }
    setState(() => _loading = true);
    try {
      await widget.controller.cloud.signInWithMagicLink(email);
      widget.controller.showToast('Magic login link sent! Check your inbox.');
    } catch (e) {
      widget.controller.showToast(e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final seeded = widget.controller.sandbox.profiles;

    return Scaffold(
      body: Container(
        decoration: FloatTheme.appBackgroundDecoration,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: FloatColors.deepSurface,
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: FloatColors.champagne.withValues(alpha: 0.25)),
                          ),
                          child: const FloatBrandLogo(width: 28, height: 32),
                        ),
                        const SizedBox(width: 12),
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'FLOAT',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 4,
                              ),
                            ),
                            Text(
                              'MEET • CONNECT • BELONG',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 2.4,
                                color: FloatColors.mutedText,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Hero Copy
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: FloatColors.gold.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: FloatColors.gold.withValues(alpha: 0.28)),
                        ),
                        child: const Text(
                          '✨ Intentional Dating • 18+',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: FloatColors.gold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    RichText(
                      text: const TextSpan(
                        style: TextStyle(
                          fontSize: 34,
                          height: 1.1,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                        children: [
                          TextSpan(text: 'Ten balloons a day.\n'),
                          TextSpan(
                            text: 'Pop ',
                            style: TextStyle(color: FloatColors.crimsonPop),
                          ),
                          TextSpan(text: 'or let them float.'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Every evening at 8:00 PM, mutual floats connect. No infinite decks, no low-effort bios, and every rejection leaves a mark.',
                      style: TextStyle(
                        fontSize: 14.5,
                        height: 1.5,
                        color: FloatColors.mutedText,
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Cloud Supabase Auth Card
                    if (FloatConfig.isSupabaseConfigured) ...[
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: FloatTheme.cardDecoration(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.05),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    children: [
                                      _AuthTabChip(
                                        label: 'Sign In',
                                        selected: !_isSignUp,
                                        onTap: () => setState(() => _isSignUp = false),
                                      ),
                                      _AuthTabChip(
                                        label: 'Create Account',
                                        selected: _isSignUp,
                                        onTap: () => setState(() => _isSignUp = true),
                                      ),
                                    ],
                                  ),
                                ),
                                const Text(
                                  'LIVE SUPABASE',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: FloatColors.emeraldSoft,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _emailCtrl,
                              keyboardType: TextInputType.emailAddress,
                              decoration: const InputDecoration(
                                prefixIcon: Icon(Icons.mail_outline, size: 18),
                                hintText: 'Email address...',
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _passCtrl,
                              obscureText: true,
                              decoration: const InputDecoration(
                                prefixIcon: Icon(Icons.lock_outline, size: 18),
                                hintText: 'Password (min 8 characters)...',
                              ),
                            ),
                            if (_isSignUp) ...[
                              const SizedBox(height: 12),
                              TextField(
                                controller: _confirmPassCtrl,
                                obscureText: true,
                                decoration: const InputDecoration(
                                  prefixIcon: Icon(Icons.lock_outline, size: 18),
                                  hintText: 'Confirm password...',
                                ),
                              ),
                              CheckboxListTile(
                                contentPadding: EdgeInsets.zero,
                                controlAffinity: ListTileControlAffinity.leading,
                                value: _acceptedTerms,
                                onChanged: (value) => setState(() => _acceptedTerms = value ?? false),
                                title: const Text(
                                  'I am 18+ and agree to FLOAT Terms, Privacy Policy, and Community Guidelines.',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton(
                                  onPressed: () => showDialog<void>(
                                    context: context,
                                    builder: (dialogContext) => AlertDialog(
                                      title: const Text('Terms & Community Standards'),
                                      content: const SingleChildScrollView(
                                        child: Text(
                                          'Effective December 15, 2026.\n\n'
                                          'FLOAT is for adults 18+. By creating an account, you agree to follow our Terms, Privacy Policy, and Community Guidelines.\n\n'
                                          'Eligibility: provide accurate information, maintain one account, and keep credentials secure.\n\n'
                                          'Safety: no harassment, hate, threats, stalking, scams, sexual exploitation, unsolicited sexual content, impersonation, or intimate sharing without consent. No minors may appear.\n\n'
                                          'Verification: photo verification is a review status, not a guarantee or background check. Matches and AI prompts are not guarantees or professional advice.\n\n'
                                          'Content: you retain ownership of submitted content and grant FLOAT a limited license to host, process, and display it to operate the service.\n\n'
                                          'Privacy: account, profile, approximate location, usage, device, and security data may be processed. Photos and profile details may be visible according to app controls.\n\n'
                                          'Payments: optional digital purchases follow the applicable provider and store terms.\n\n'
                                          'Moderation: we may remove content, restrict features, preserve evidence, or terminate accounts to protect users or comply with law.\n\n'
                                          'Safety: meet publicly, tell a trusted person, arrange transportation yourself, and contact local emergency services if in immediate danger.\n\n'
                                          'Liability: the service is provided as available to the maximum extent permitted by law. We may update these terms with notice where required.',
                                        ),
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () => Navigator.pop(dialogContext),
                                          child: const Text('Close'),
                                        ),
                                        ElevatedButton(
                                          onPressed: () {
                                            setState(() => _acceptedTerms = true);
                                            Navigator.pop(dialogContext);
                                          },
                                          child: const Text('I Agree'),
                                        ),
                                      ],
                                    ),
                                  ),
                                  child: const Text('Read full Terms & Community Guidelines'),
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: FloatColors.crimsonPop,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(vertical: 15),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                    ),
                                    onPressed: _loading ? null : _submitCloudAuth,
                                    child: Text(
                                      _loading
                                          ? 'WORKING...'
                                          : (_isSignUp ? 'CREATE ACCOUNT' : 'SIGN IN'),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 1.4,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: FloatColors.champagne,
                                    side: BorderSide(
                                        color: Colors.white.withValues(alpha: 0.16)),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 15),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                  onPressed: _loading ? null : _sendMagicLink,
                                  child: const Text(
                                    'Magic Link',
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],

                    // Sandbox Instant Switcher
                    if (FloatConfig.enableSandbox) ...[
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: FloatTheme.cardDecoration(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'CREATE SANDBOX PROFILE',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.4,
                                color: FloatColors.gold,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _sandboxNameCtrl,
                                    decoration: const InputDecoration(
                                      hintText: 'Enter your first name...',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white.withValues(alpha: 0.12),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 18, vertical: 16),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                  onPressed: () {
                                    final name = _sandboxNameCtrl.text.trim();
                                    if (name.isEmpty) return;
                                    widget.controller.startNewSandboxProfile(name);
                                  },
                                  child: const Text('Start'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Instant Sandbox Sign-In',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                                Container(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.06),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                        color: Colors.white.withValues(alpha: 0.1)),
                                  ),
                                  child: Text(
                                    '${seeded.length} Seeded',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: FloatColors.gold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: seeded.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 8),
                              itemBuilder: (context, idx) {
                                final p = seeded[idx];
                                return InkWell(
                                  onTap: () => widget.controller.selectSandboxUser(p.id),
                                  borderRadius: BorderRadius.circular(16),
                                  child: Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.03),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                          color: Colors.white.withValues(alpha: 0.08)),
                                    ),
                                    child: Row(
                                      children: [
                                        FloatAvatar(
                                          imageUrl: p.avatarUrl,
                                          name: p.displayName,
                                          size: 44,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '${p.displayName}, ${p.age}',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 14,
                                                  color: Colors.white,
                                                ),
                                              ),
                                              Text(
                                                '${p.city} • ${p.icebreaker1}',
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 11.5,
                                                  color: FloatColors.mutedText,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Text(
                                          '💥 ${p.isGhost ? '?' : p.poppedCount}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: FloatColors.coralSoft,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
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

class _AuthTabChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _AuthTabChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? FloatColors.gold : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: selected ? const Color(0xFF07090F) : FloatColors.mutedText,
          ),
        ),
      ),
    );
  }
}
