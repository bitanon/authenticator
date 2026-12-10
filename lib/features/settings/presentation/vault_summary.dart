import 'package:material_ui/material_ui.dart';

import '../../../shared/format.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/tokens.dart';
import '../../../shared/widgets/basics.dart';
import '../../../vault/model/vault_data.dart';

/// The vault on screen at the top of Settings, in its color: its name and
/// how many accounts it holds.
class VaultSummary extends StatelessWidget {
  const VaultSummary({super.key, required this.vault});

  final Vault vault;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final color = vaultColor(vault.id, vault.record.color);
    final count = vault.contents.accounts.length;
    return Panel(
      padding: EdgeInsets.zero,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.topLeft,
            radius: 1.4,
            colors: [color.withValues(alpha: 0.18), color.withValues(alpha: 0)],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(Space.lg),
          child: Row(
            spacing: Space.md,
            children: [
              MonogramTile(text: vault.name, color: color, size: 52),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      container: true,
                      header: true,
                      child: Text(vault.name, style: theme.headline),
                    ),
                    Text(countLabel(count, 'account'), style: theme.secondary),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
