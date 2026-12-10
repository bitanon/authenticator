import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'overlays.dart';

const _channel = MethodChannel('dev.bitanon.authenticator/clipboard');

/// How long a copied code or setup key stays on the clipboard. The iOS
/// runner sets the same expiry.
const clipboardLifetime = Duration(seconds: 30);

Timer? _clipboardClear;

bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// iOS removes the copy itself, and asks the user before the app reads the
/// clipboard back.
bool get _expires => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

/// Copies [text], a code or a setup key, and removes it from the clipboard
/// after [clipboardLifetime]. Each platform's runner keeps the copy private
/// where it can: Android hides it from its clipboard preview, iOS keeps it
/// off other devices, and the desktops mark it for clipboard history and
/// managers to skip.
Future<bool> copyText(
  BuildContext context,
  String text,
  String confirmation,
) async {
  try {
    final systemNotice = await _copy(text);
    _clipboardClear?.cancel();
    if (!_expires) {
      _clipboardClear = Timer(clipboardLifetime, () => _clearCopied(text));
    }
    if (!context.mounted) return true;
    if (!systemNotice) {
      showSnack(context, confirmation);
    } else {
      // Android shows its own notice, which screen readers may not read.
      unawaited(
        SemanticsService.sendAnnouncement(
          View.of(context),
          confirmation,
          Directionality.of(context),
        ),
      );
    }
    return true;
  } on PlatformException {
    if (context.mounted) showSnack(context, "Couldn't copy. Try again.");
    return false;
  }
}

/// Copies [text] through the runner, or plainly where it has no handler,
/// such as on the web. Returns whether the system showed its own notice.
Future<bool> _copy(String text) async {
  if (!kIsWeb) {
    try {
      return await _channel.invokeMethod<bool>('copySensitive', text) ?? false;
    } on MissingPluginException {
      // A runner without the handler copies plainly below.
    }
  }
  await Clipboard.setData(ClipboardData(text: text));
  return _android;
}

/// Empties the clipboard unless it now holds something else.
///
/// Browsers ask for permission to read the clipboard, and Android refuses the
/// read while the app is in the background. In both cases the clipboard is
/// cleared without the check.
Future<void> _clearCopied(String text) async {
  _clipboardClear = null;
  try {
    if (!kIsWeb) {
      final current = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
      final unreadable = current == null && _android;
      if (current != text && !unreadable) return;
    }
    await Clipboard.setData(const ClipboardData(text: ''));
  } catch (_) {
    // Clearing is best effort. The platform may refuse clipboard access.
  }
}
