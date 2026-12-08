import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'toast.dart';

const _channel = MethodChannel('dev.bitanon.authenticator/clipboard');

Future<bool> copyText(
  BuildContext context,
  AppTheme theme,
  String text,
  String confirmation, {
  required bool sensitive,
}) async {
  try {
    final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    var showConfirmation = !android;
    if (sensitive && android) {
      showConfirmation =
          await _channel.invokeMethod<bool>('copySensitive', text) != true;
    } else {
      await Clipboard.setData(ClipboardData(text: text));
    }
    if (context.mounted && showConfirmation) {
      showAppToast(context, theme, confirmation);
    }
    return true;
  } on MissingPluginException {
    if (context.mounted) {
      showAppToast(context, theme, 'Copy unavailable in this app build');
    }
    return false;
  } on PlatformException {
    if (context.mounted) showAppToast(context, theme, 'Unable to copy');
    return false;
  }
}
