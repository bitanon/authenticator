/// The rules for vault names.
library;

import 'package:hashlib/codecs.dart' show toBase64;
import 'package:hashlib/random.dart' show randomBytes;

const int vaultNameMaxLength = 40;

/// The name offered for the first vault, and used when none is given.
const String defaultVaultName = 'Personal';

/// An error message when [raw] can't name a vault, or null when it can.
/// [existing] names are compared ignoring case, so the vault list stays
/// unambiguous.
String? validateVaultName(String raw, {Iterable<String> existing = const []}) {
  final name = raw.trim();
  if (name.isEmpty) return 'Enter a name';
  if (name.length > vaultNameMaxLength) {
    return 'Use $vaultNameMaxLength characters or fewer';
  }
  if (name.codeUnits.any((c) => c < 0x20 || c == 0x7F)) {
    return 'Remove special characters';
  }
  final lower = name.toLowerCase();
  if (existing.any((e) => e.trim().toLowerCase() == lower)) {
    return 'That name is already in use';
  }
  return null;
}

/// [base], or [base] followed by " 2", " 3" and so on, whichever is not in
/// [existing] first.
String uniqueVaultName(String base, Iterable<String> existing) {
  final taken = existing.map((e) => e.trim().toLowerCase()).toSet();
  final prefix = base.trim();
  if (!taken.contains(prefix.toLowerCase())) return prefix;
  for (var n = 2; ; n++) {
    final suffix = ' $n';
    final limit = vaultNameMaxLength - suffix.length;
    final start = prefix.length > limit
        ? prefix.substring(0, limit).trimRight()
        : prefix;
    final candidate = '$start$suffix';
    if (!taken.contains(candidate.toLowerCase())) return candidate;
  }
}

/// A name safe to show for a restored vault: control characters removed,
/// trimmed, capped in length and unique among [existing]. Never empty.
String sanitizedVaultName(String raw, {Iterable<String> existing = const []}) {
  final cleaned = raw.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), ' ').trim();
  final base = cleaned.isEmpty ? defaultVaultName : cleaned;
  final capped = base.length > vaultNameMaxLength
      ? base.substring(0, vaultNameMaxLength).trim()
      : base;
  return uniqueVaultName(capped.isEmpty ? defaultVaultName : capped, existing);
}

/// A random vault ID.
String newVaultId() {
  final raw = toBase64(randomBytes(12), url: true, padding: false);
  return raw.toLowerCase().replaceAll('_', '-');
}
