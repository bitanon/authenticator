import 'package:material_ui/material_ui.dart';

import '../../../shared/app_icons.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/tokens.dart';
import '../../../vault/model/passphrase.dart';

/// Each part of the passphrase rule, ticked once [value] meets it.
class PassphraseChecklist extends StatelessWidget {
  const PassphraseChecklist(this.value, {super.key});

  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final checks = passphraseChecks(value);
    final missing = [
      for (final (name, met) in checks)
        if (!met) name.toLowerCase(),
    ];
    return Semantics(
      container: true,
      label: missing.isEmpty
          ? 'Meets every part of the rule'
          : 'Still needs: ${missing.join(', ')}',
      excludeSemantics: true,
      child: Wrap(
        spacing: Space.lg,
        runSpacing: Space.xs,
        children: [
          for (final (name, met) in checks)
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: Space.xs * 1.5,
              children: [
                Icon(
                  (met ? AppIcon.success : AppIcon.unmet).data,
                  size: IconSizes.sm * 0.8,
                  color: met ? theme.success : theme.dim,
                ),
                Text(
                  name,
                  style: theme.caption.copyWith(
                    color: met ? theme.text : theme.dim,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Three bars and a line on how hard the passphrase is to guess. It only
/// advises: the rule decides what is accepted.
class PassphraseStrengthMeter extends StatelessWidget {
  const PassphraseStrengthMeter(this.strength, {super.key});

  final PassphraseStrength strength;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final (lit, color, text) = switch (strength) {
      PassphraseStrength.weak => (
        1,
        theme.danger,
        'Weak. Add a few more words to make it harder to guess.',
      ),
      PassphraseStrength.fair => (2, theme.ring, 'Fair. Longer is stronger.'),
      PassphraseStrength.strong => (3, theme.success, 'Strong.'),
    };
    return Semantics(
      container: true,
      liveRegion: true,
      label: 'Strength: $text',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Space.sm,
        children: [
          Row(
            spacing: Space.xs,
            children: [
              for (var i = 0; i < 3; i++)
                Expanded(
                  child: Container(
                    height: Space.xs,
                    decoration: BoxDecoration(
                      color: i < lit ? color : theme.tick,
                      borderRadius: BorderRadius.circular(Radii.pill),
                    ),
                  ),
                ),
            ],
          ),
          Text(text, style: theme.caption),
        ],
      ),
    );
  }
}

/// A short note on a soft amber ground, such as a warning that a lost
/// passphrase can't be recovered.
class PassphraseNote extends StatelessWidget {
  const PassphraseNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Container(
      padding: const EdgeInsets.all(Space.md),
      decoration: BoxDecoration(
        color: theme.accentSoft,
        borderRadius: BorderRadius.circular(Radii.sm),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Space.md,
        children: [
          Icon(AppIcon.info.data, size: IconSizes.sm, color: theme.accentText),
          Expanded(
            child: Text(
              text,
              style: theme.secondary.copyWith(color: theme.text),
            ),
          ),
        ],
      ),
    );
  }
}
