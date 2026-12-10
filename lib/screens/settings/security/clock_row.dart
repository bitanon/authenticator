import 'package:material_ui/material_ui.dart';

import '../../../logic/state/app_scope.dart';
import '../../../services/time/code_time.dart';
import '../../../shared/app_icons.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/theme/tokens.dart';
import '../../../utils/app_ticker.dart';
import '../../../utils/format.dart';
import '../settings_screen.dart';

/// Whether codes follow network time: in step, corrected for a device
/// clock that is off, or not checked yet. It has no button; the app checks
/// at start and whenever it returns.
class ClockRow extends StatelessWidget {
  const ClockRow({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: appTick,
    builder: (context, _, _) {
      final theme = context.theme;
      final (status, detail) = _describe(context);
      return ListTile(
        leading: const SettingIcon(AppIcon.clock),
        title: const Text('Clock'),
        subtitle: Text(detail),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: Space.xs,
          children: [
            if (CodeTime.measuredAt != null)
              Icon(
                AppIcon.success.data,
                size: IconSizes.sm * 0.85,
                color: theme.success,
              ),
            Text(status, style: theme.label),
          ],
        ),
      );
    },
  );

  static (String, String) _describe(BuildContext context) {
    final at = CodeTime.measuredAt;
    if (at == null) {
      return (
        'Not checked',
        "Codes use this device's clock until network time is found",
      );
    }
    final checked = relativeTime(context, at, AppScope.appOf(context).now());
    final offset = CodeTime.offset;
    if (offset == Duration.zero) {
      return ('In step', 'Network time, checked $checked');
    }
    final side = offset.isNegative ? 'fast' : 'slow';
    return (
      'Corrected',
      'This device is ${_gap(offset)} $side. Codes use network time, '
          'checked $checked.',
    );
  }

  /// How far the device clock is off, such as "0.7 seconds" or "2 minutes".
  static String _gap(Duration offset) {
    final ms = offset.inMilliseconds.abs();
    if (ms < 10000) return '${(ms / 1000).toStringAsFixed(1)} seconds';
    if (ms < 60000) return '${(ms / 1000).round()} seconds';
    return spokenDuration(offset.abs());
  }
}
