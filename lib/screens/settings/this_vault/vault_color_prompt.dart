import 'dart:math' show min;

import 'package:material_ui/material_ui.dart';

import '../../../logic/state/app_scope.dart';
import '../../../models/vault_record.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/tokens.dart';

/// Asks for a color for [vault] from the vault palette, and applies it.
Future<void> chooseVaultColor(BuildContext context, VaultRecord vault) async {
  final app = AppScope.appOf(context);
  final index = await showAdaptive<int>(
    context,
    title: 'Vault color',
    subtitle: vault.name,
    builder: (context) => _Palette(
      current: vaultColorIndex(vault.id, vault.color),
      name: vault.name,
    ),
  );
  if (index == null || !context.mounted) return;
  await runAction(context, () => app.vaultActions.setColor(vault.id, index));
}

/// The color at [index] in the vault palette, as a small dot named for
/// screen readers.
class ColorDot extends StatelessWidget {
  const ColorDot({super.key, required this.index});

  final int index;

  @override
  Widget build(BuildContext context) => Semantics(
    label: kVaultColorNames[index % kVaultColorNames.length],
    child: Container(
      width: IconSizes.sm,
      height: IconSizes.sm,
      decoration: BoxDecoration(
        color: kVaultColors[index % kVaultColors.length],
        shape: BoxShape.circle,
        border: Border.all(color: context.theme.borderHi, width: 2),
      ),
    ),
  );
}

class _Palette extends StatelessWidget {
  const _Palette({required this.current, required this.name});

  final int current;
  final String name;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Space.lg,
    children: [
      LayoutBuilder(
        builder: (context, box) {
          // One row on any width: each swatch takes its share, up to a cap.
          final share = box.maxWidth / kVaultColors.length;
          final extent = min(share, Space.xxl * 2) - Space.sm;
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < kVaultColors.length; i++)
                SizedBox.square(
                  dimension: extent,
                  child: _Swatch(index: i, selected: i == current),
                ),
            ],
          );
        },
      ),
      Text(
        'Tints the emblem, the glow and the unlock seal of $name.',
        style: context.theme.secondary,
      ),
    ],
  );
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.index, required this.selected});

  final int index;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Semantics(
      button: true,
      selected: selected,
      label: kVaultColorNames[index],
      child: Container(
        padding: const EdgeInsets.all(Space.xs * 0.75),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? theme.text : Colors.transparent,
            width: 2,
          ),
        ),
        child: Material(
          color: kVaultColors[index],
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            autofocus: selected,
            onTap: () => Navigator.pop(context, index),
            child: selected
                ? Icon(AppIcon.done.data, color: FixedColors.onLightTile)
                : const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}
