import 'package:hashlib/codecs.dart';
import 'package:hashlib/random.dart';
import 'package:material_ui/material_ui.dart' show immutable;

/// A vault's metadata. No secret material lives here: the encrypted blob is
/// stored separately and keyed by [id].
@immutable
class VaultRecord {
  final String id;
  final String name;
  final DateTime createdAt;

  const VaultRecord({
    required this.id,
    required this.name,
    required this.createdAt,
  });

  VaultRecord copyWith({String? name}) => VaultRecord(
    id: id,
    name: name ?? this.name,
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'createdAt': createdAt.millisecondsSinceEpoch,
  };

  static VaultRecord? fromJson(Map<String, dynamic> j) {
    final id = j['id'];
    final name = j['name'];
    if (id is! String || name is! String || !isValidVaultId(id)) return null;
    final created = j['createdAt'];
    if (created != null &&
        (created is! int || created.abs() > 8640000000000000)) {
      return null;
    }
    return VaultRecord(
      id: id,
      name: name,
      createdAt: created == null
          ? DateTime.fromMillisecondsSinceEpoch(0)
          : DateTime.fromMillisecondsSinceEpoch(created as int),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is VaultRecord &&
      other.id == id &&
      other.name == name &&
      other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(id, name, createdAt);
}

/// Ids are used in file paths and preference keys, so they are restricted to
/// a safe, lower-case alphabet.
final RegExp _vaultIdPattern = RegExp(r'^[a-z0-9-]{1,64}$');

final RegExp _reservedFileName = RegExp(
  r'^(con|prn|aux|nul|com[1-9]|lpt[1-9])$',
);

bool isValidVaultId(String id) =>
    _vaultIdPattern.hasMatch(id) && !_reservedFileName.hasMatch(id);

/// A random, URL-safe, lower-case id suitable for a file name and prefs key.
String newVaultId() {
  final raw = toBase64(randomBytes(12), url: true, padding: false);
  return raw.toLowerCase().replaceAll('_', '-');
}

const int vaultNameMaxLength = 40;

/// The name offered for the first vault and as a fallback.
const String defaultVaultName = 'Personal';

/// Returns an error message when [raw] cannot name a vault, or null when it is
/// valid. [existing] names are compared case-insensitively to avoid ambiguity
/// in the picker.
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

/// Appends " 2", " 3", … until [base] is unique among [existing].
String uniqueVaultName(String base, Iterable<String> existing) {
  final taken = existing.map((e) => e.trim().toLowerCase()).toSet();
  if (!taken.contains(base.trim().toLowerCase())) return base.trim();
  for (var n = 2; ; n++) {
    final suffix = ' $n';
    final limit = vaultNameMaxLength - suffix.length;
    final prefix = base.trim();
    final candidate =
        '${prefix.length > limit ? prefix.substring(0, limit).trimRight() : prefix}$suffix';
    if (!taken.contains(candidate.toLowerCase())) return candidate;
  }
}

/// A display-safe name for an imported vault: control characters removed,
/// trimmed and length-capped. Never returns empty.
String sanitizedVaultName(String raw, {Iterable<String> existing = const []}) {
  final cleaned = raw.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), ' ').trim();
  final base = cleaned.isEmpty ? defaultVaultName : cleaned;
  final capped = base.length > vaultNameMaxLength
      ? base.substring(0, vaultNameMaxLength).trim()
      : base;
  return uniqueVaultName(capped.isEmpty ? defaultVaultName : capped, existing);
}

/// Shortest passphrase accepted for a new vault, in Unicode code points.
const int minPassphraseLength = 10;

/// The rule shown wherever a passphrase is chosen.
const String passphraseRule =
    'Use at least $minPassphraseLength characters with an uppercase letter, '
    'a lowercase letter, a number and a punctuation mark.';

final _upper = RegExp(r'\p{Lu}', unicode: true);
final _lower = RegExp(r'\p{Ll}', unicode: true);
final _digit = RegExp(r'\p{Nd}', unicode: true);
final _punctuation = RegExp(r'[\p{P}\p{S}]', unicode: true);

/// Whether [value] may protect a new vault. Existing vaults open with
/// whatever passphrase sealed them.
bool isStrongPassphrase(String value) =>
    value.runes.length >= minPassphraseLength &&
    _upper.hasMatch(value) &&
    _lower.hasMatch(value) &&
    _digit.hasMatch(value) &&
    _punctuation.hasMatch(value);

// Look-alike characters (0/O, 1/l/I) are left out so a passphrase copied by
// hand is unambiguous.
const _alphabet =
    'ABCDEFGHJKLMNPQRSTUVWXYZ'
    'abcdefghijkmnopqrstuvwxyz'
    '23456789'
    '-_.!@#%+=';

/// A random passphrase of [length] characters that satisfies
/// [isStrongPassphrase]. Twenty characters carry about 120 bits.
String newPassphrase({int length = 20}) {
  // Bytes at or above this bound would bias the choice, so they are skipped.
  final bound = 256 - 256 % _alphabet.length;
  while (true) {
    final buffer = StringBuffer();
    while (buffer.length < length) {
      for (final byte in randomBytes(length * 2)) {
        if (byte < bound && buffer.length < length) {
          buffer.write(_alphabet[byte % _alphabet.length]);
        }
      }
    }
    final candidate = buffer.toString();
    if (isStrongPassphrase(candidate)) return candidate;
  }
}
