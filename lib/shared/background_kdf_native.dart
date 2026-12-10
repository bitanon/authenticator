import 'package:flutter/foundation.dart';

import 'key_derivation.dart';

/// Runs [request] in another isolate, so the UI stays responsive.
Future<Uint8List> deriveKeyInBackground(KdfRequest request) =>
    compute(deriveKey, request);
