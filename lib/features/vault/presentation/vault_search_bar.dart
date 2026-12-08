import 'package:material_ui/material_ui.dart';

import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/app_icons.dart';

class VaultSearchBar extends StatelessWidget {
  final AppTheme theme;
  final TextEditingController controller;
  final FocusNode focusNode;
  final String query;
  final ValueChanged<String> onChanged;

  const VaultSearchBar({
    super.key,
    required this.theme,
    required this.controller,
    required this.focusNode,
    required this.query,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final focused = focusNode.hasFocus;
    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: theme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: focused ? theme.accent : theme.border),
      ),
      child: Row(
        children: [
          AppIcon(
            'search',
            size: 19,
            color: focused ? theme.accent : theme.dim,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              onChanged: onChanged,
              cursorColor: theme.accent,
              style: theme.ui(size: 15.5),
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: 'Search accounts',
                hintStyle: theme.ui(size: 15.5, color: theme.dim),
              ),
            ),
          ),
          if (query.isNotEmpty)
            GestureDetector(
              onTap: () {
                controller.clear();
                onChanged('');
              },
              child: AppIcon('x', size: 17, color: theme.dim),
            ),
        ],
      ),
    );
  }
}
