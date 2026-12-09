import 'package:material_ui/material_ui.dart';

import '../../../shared/theme.dart';
import '../../../shared/widgets.dart';

const _slides = [
  (
    icon: Icons.verified_user_outlined,
    title: 'A passphrase for each vault',
    body: 'Keep work and personal accounts in separate, encrypted vaults.',
  ),
  (
    icon: Icons.qr_code_2,
    title: 'Add your accounts',
    body:
        'Scan a setup QR code, enter a setup key, or import from Google '
        'Authenticator.',
  ),
  (
    icon: Icons.backup_outlined,
    title: 'Back up your vaults',
    body:
        'Save one encrypted vault or export all vaults in a '
        'password-protected ZIP.',
  ),
];

/// First-run introduction slides.
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onDone;
  final Future<void> Function(BuildContext)? onRestore;

  const OnboardingScreen({super.key, required this.onDone, this.onRestore});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _i = 0;
  bool _restoring = false;

  Future<void> _restore() async {
    setState(() => _restoring = true);
    try {
      await widget.onRestore?.call(context);
    } finally {
      if (mounted) setState(() => _restoring = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final slide = _slides[_i];
    final last = _i == _slides.length - 1;

    return GradientScaffold(
      maxWidth: 520,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 30, 28, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 350),
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween(
                          begin: const Offset(0, 0.1),
                          end: Offset.zero,
                        ).animate(anim),
                        child: child,
                      ),
                    ),
                    child: Column(
                      key: ValueKey(_i),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            gradient: theme.accentGradient,
                            borderRadius: BorderRadius.circular(30),
                            boxShadow: [
                              BoxShadow(
                                color: theme.accent.withValues(alpha: 0.33),
                                blurRadius: 44,
                                offset: const Offset(0, 18),
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            slide.icon,
                            size: 46,
                            color: theme.onAccent,
                          ),
                        ),
                        const SizedBox(height: 34),
                        Text(
                          slide.title,
                          textAlign: TextAlign.center,
                          style: theme.ui(
                            size: 32,
                            weight: FontWeight.w700,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 300),
                          child: Text(
                            slide.body,
                            textAlign: TextAlign.center,
                            style: theme.ui(
                              size: 15.5,
                              weight: FontWeight.w400,
                              color: theme.muted,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 8,
              children: [
                for (var k = 0; k < _slides.length; k++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    width: k == _i ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: k == _i ? theme.accent : theme.borderHi,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 26),
            FilledButton(
              onPressed: _restoring
                  ? null
                  : last
                  ? widget.onDone
                  : () => setState(() => _i++),
              child: Text(last ? 'Get started' : 'Continue'),
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                if (!last)
                  TextButton(
                    onPressed: _restoring ? null : widget.onDone,
                    child: const Text('Skip'),
                  ),
                if (widget.onRestore != null)
                  TextButton(
                    onPressed: _restoring ? null : _restore,
                    child: Text(
                      _restoring ? 'Restoring…' : 'Restore from backup',
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
