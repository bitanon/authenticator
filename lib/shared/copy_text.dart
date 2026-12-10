import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/accounts/otp.dart';
import '../models/account.dart';
import '../services/clipboard.dart';
import 'overlays.dart';

/// Copies [text], a code or a setup key, with [copySensitive], and confirms
/// it with [confirmation]. Returns whether it was copied.
Future<bool> copyText(
  BuildContext context,
  String text,
  String confirmation,
) async {
  try {
    final systemNotice = await copySensitive(text);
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

/// Copies [account]'s current code and names it in the message.
Future<void> copyCode(BuildContext context, Account account) => copyText(
  context,
  Otp.current(account),
  '${account.name} copied',
);
