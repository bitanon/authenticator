import 'package:material_ui/material_ui.dart';

import '../../../../shared/app_icons.dart';
import '../../../../shared/format.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/theme/tokens.dart';
import '../../../../shared/widgets/basics.dart';
import '../../../../vault/model/vault_data.dart';
import 'vault_menu.dart';

/// An engraved card for one vault: its emblem, name and how many accounts
/// it holds. A tap chooses it, and a right-click or long press opens Rename
/// and Archive vault.
class VaultCard extends StatelessWidget {
  const VaultCard({
    super.key,
    required this.vault,
    required this.onTap,
    this.selected = false,
    this.dense = false,
  });

  final Vault vault;
  final VoidCallback onTap;
  final bool selected;

  /// Smaller, for the vault rail.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final color = vaultColor(vault.id, vault.record.color);
    return VaultMenu(
      vault: vault.record,
      builder: (context, openMenu) => Material(
        color: selected ? theme.selected : theme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.lg),
          side: BorderSide(
            color: selected
                ? theme.selectedLine
                : Color.alphaBlend(color.withValues(alpha: 0.14), theme.border),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: openMenu,
          onSecondaryTapUp: (details) => openMenu(details.localPosition),
          child: CustomPaint(
            painter: _Engraving(
              color.withValues(alpha: theme.dark ? 0.14 : 0.12),
            ),
            child: Padding(
              padding: EdgeInsets.all(dense ? Space.md : Space.lg),
              child: Row(
                spacing: Space.md,
                children: [
                  MonogramTile(
                    text: vault.name,
                    color: color,
                    size: dense ? 36 : 46,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: Space.xs,
                      children: [
                        Text(
                          vault.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: dense
                              ? theme.title
                              : theme.title.copyWith(fontSize: 17),
                        ),
                        Text(
                          countLabel(vault.contents.accounts.length, 'account'),
                          style: theme.secondary,
                        ),
                      ],
                    ),
                  ),
                  Icon(AppIcon.forward.data, color: theme.dim),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fine curves at the trailing edge, tinted with the vault's color.
class _Engraving extends CustomPainter {
  const _Engraving(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width * 0.32;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = color;
    canvas.translate(size.width, 0);
    for (var i = 0; i < 8; i++) {
      final inset = width * i / 15;
      canvas.drawPath(
        Path()
          ..moveTo(-width + inset, size.height + 2)
          ..cubicTo(
            -width * 0.40 + inset,
            size.height * 0.88,
            -width * 0.72 + inset,
            size.height * 0.18,
            inset,
            -2,
          ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Engraving old) => old.color != color;
}
