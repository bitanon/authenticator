import 'package:flutter/foundation.dart';

import 'derive_vault_key.dart';

Future<Uint8List> deriveKeyInBackground(List<int> credential, List<int> salt) =>
    compute(deriveVaultKey, (credential, salt));
