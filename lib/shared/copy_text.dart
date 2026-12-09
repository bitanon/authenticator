import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'overlays.dart';

const _channel = MethodChannel('dev.bitanon.authenticator/clipboard');

/// How long a copied code or setup key stays on the clipboard.
const clipboardLifetime = Duration(seconds: 30);

Timer? _clipboardClear;

bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// Copies [text] and schedules its removal from the clipboard after
/// [clipboardLifetime]. [sensitive] also hides it from Android's clipboard
/// preview.
Future<bool> copyText(
  BuildContext context,
  String text,
  String confirmation, {
  required bool sensitive,
}) async {
  try {
    var showConfirmation = !_android;
    if (sensitive && _android) {
      showConfirmation =
          await _channel.invokeMethod<bool>('copySensitive', text) != true;
    } else {
      await Clipboard.setData(ClipboardData(text: text));
    }
    _clipboardClear?.cancel();
    _clipboardClear = Timer(clipboardLifetime, () => _clearCopied(text));
    if (context.mounted && showConfirmation) {
      showAppToast(context, confirmation);
    }
    return true;
  } on MissingPluginException {
    if (context.mounted) {
      showAppToast(context, 'Copy unavailable in this app build');
    }
    return false;
  } on PlatformException {
    if (context.mounted) showAppToast(context, 'Unable to copy');
    return false;
  }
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
