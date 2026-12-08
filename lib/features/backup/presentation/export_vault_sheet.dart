import 'package:material_ui/material_ui.dart';

import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/app_icons.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/sheet.dart';

void showExportSheet({
  required BuildContext context,
  required AppTheme theme,
  required int count,
  required VoidCallback onExport,
  required VoidCallback onImport,
}) {
  showAppSheet(
    context: context,
    theme: theme,
    title: 'Vault backup',
    builder: (ctx) => SingleChildScrollView(
      child: ExportVaultSheet(
        theme: theme,
        count: count,
        onExport: () {
          Navigator.pop(ctx);
          onExport();
        },
        onImport: () {
          Navigator.pop(ctx);
          onImport();
        },
      ),
    ),
  );
}

class ExportVaultSheet extends StatelessWidget {
  final AppTheme theme;
  final int count;
  final VoidCallback onExport;
  final VoidCallback onImport;

  const ExportVaultSheet({
    super.key,
    required this.theme,
    required this.count,
    required this.onExport,
    required this.onImport,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: theme.accentSoft,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: AppIcon('lock', size: 19, color: theme.accent),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    style: theme.ui(
                      size: 13,
                      weight: FontWeight.w400,
                      color: theme.muted,
                      height: 1.45,
                    ),
                    children: [
                      const TextSpan(text: 'Saves a '),
                      TextSpan(
                        text: 'bitanon-vault.enc',
                        style: theme.mono(size: 13, weight: FontWeight.w600),
                      ),
                      TextSpan(
                        text:
                            ' file with all $count accounts, encrypted with your PIN via ',
                      ),
                      TextSpan(
                        text: 'cipherlib',
                        style: theme.ui(size: 13, weight: FontWeight.w600),
                      ),
                      const TextSpan(
                        text: '. Choose where to save it and keep the PIN you used when exporting.',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        PrimaryButton(
          theme: theme,
          icon: 'cloudUp',
          label: 'Save encrypted file',
          onPressed: onExport,
        ),
        const SizedBox(height: 11),
        GhostButton(
          theme: theme,
          icon: 'refresh',
          label: 'Import from file',
          onPressed: onImport,
        ),
      ],
    );
  }
}
