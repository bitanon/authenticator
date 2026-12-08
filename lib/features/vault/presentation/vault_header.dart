import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/screen_header.dart';
import '../../settings/presentation/settings_screen.dart';
import 'vault_search_bar.dart';

class VaultHeader extends StatelessWidget {
  final AppTheme theme;

  final TextEditingController searchCtrl;
  final FocusNode searchFocus;
  final String query;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback onBackup;

  const VaultHeader({
    super.key,
    required this.theme,

    required this.searchCtrl,
    required this.searchFocus,
    required this.query,
    required this.onQueryChanged,
    required this.onBackup,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'BITANON',
                      style: theme.ui(
                        size: 12.5,
                        weight: FontWeight.w600,
                        color: theme.dim,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      'Authenticator',
                      style: theme.ui(
                        size: 30,
                        weight: FontWeight.w700,
                        height: 1.05,
                      ),
                    ),
                  ],
                ),
              ),
              Tooltip(
                message: 'Back up or restore vault',
                child: IconSquareButton(
                  theme: theme,
                  icon: 'download',
                  onTap: onBackup,
                ),
              ),
              const SizedBox(width: 9),
              IconSquareButton(
                theme: theme,
                icon: 'settings',
                onTap: () {
                  Navigator.push(context, appRoute(const SettingsScreen()));
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          VaultSearchBar(
            theme: theme,
            controller: searchCtrl,
            focusNode: searchFocus,
            query: query,
            onChanged: onQueryChanged,
          ),
        ],
      ),
    );
  }
}
