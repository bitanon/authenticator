import 'package:hashlib/codecs.dart' show toBase64;
import 'package:hashlib/random.dart' show randomBytes;
import 'package:material_ui/material_ui.dart' show immutable;

/// A vault's metadata. Secrets live only in its encrypted data, which is
/// stored separately under [id].
@immutable
class VaultRecord {
  const VaultRecord({
    required this.id,
    required this.name,
    required this.createdAt,
    this.biometric = false,
    this.changedAt,
    this.backedUpAt,
    this.reminderDismissedAt,
    this.archivedAt,
    this.color,
  });

  final String id;
  final String name;
  final DateTime createdAt;

  /// Whether a key for biometric unlock is cached on this device.
  final bool biometric;

  /// When an account in this vault last changed.
  final DateTime? changedAt;

  /// When this vault was last saved in a backup.
  final DateTime? backedUpAt;

  /// When the backup reminder was last dismissed.
  final DateTime? reminderDismissedAt;

  /// When this vault moved to Archived vaults, or null while it's in use.
  final DateTime? archivedAt;

  /// The chosen place in the vault palette, or null for the color its ID
  /// picks.
  final int? color;

  bool get isArchived => archivedAt != null;

  /// Whether accounts changed since the last backup, and since the backup
  /// reminder was last dismissed.
  bool get needsBackup {
    final changed = changedAt;
    if (changed == null) return false;
    return [backedUpAt, reminderDismissedAt].nonNulls.every(changed.isAfter);
  }

  VaultRecord copyWith({
    String? name,
    bool? biometric,
    DateTime? changedAt,
    DateTime? backedUpAt,
    DateTime? reminderDismissedAt,
    int? color,
  }) => VaultRecord(
    id: id,
    name: name ?? this.name,
    createdAt: createdAt,
    biometric: biometric ?? this.biometric,
    changedAt: changedAt ?? this.changedAt,
    backedUpAt: backedUpAt ?? this.backedUpAt,
    reminderDismissedAt: reminderDismissedAt ?? this.reminderDismissedAt,
    archivedAt: archivedAt,
    color: color ?? this.color,
  );

  /// This record moved to Archived vaults at [time], or back in use when
  /// [time] is null.
  VaultRecord withArchivedAt(DateTime? time) => VaultRecord(
    id: id,
    name: name,
    createdAt: createdAt,
    biometric: biometric,
    changedAt: changedAt,
    backedUpAt: backedUpAt,
    reminderDismissedAt: reminderDismissedAt,
    archivedAt: time,
    color: color,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'createdAt': createdAt.millisecondsSinceEpoch,
    'biometric': biometric,
    'changedAt': changedAt?.millisecondsSinceEpoch,
    'backedUpAt': backedUpAt?.millisecondsSinceEpoch,
    'reminderDismissedAt': reminderDismissedAt?.millisecondsSinceEpoch,
    'archivedAt': archivedAt?.millisecondsSinceEpoch,
    'color': color,
  };

  /// Reads a stored record, or returns null when a required field is missing
  /// or invalid. An unreadable optional time is treated as never.
  static VaultRecord? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final id = json['id'];
    final name = json['name'];
    final createdAt = _time(json['createdAt']);
    final biometric = json['biometric'];
    final color = json['color'];
    if (id is! String ||
        !isValidVaultId(id) ||
        name is! String ||
        createdAt == null ||
        biometric is! bool) {
      return null;
    }
    return VaultRecord(
      id: id,
      name: name,
      createdAt: createdAt,
      biometric: biometric,
      changedAt: _time(json['changedAt']),
      backedUpAt: _time(json['backedUpAt']),
      reminderDismissedAt: _time(json['reminderDismissedAt']),
      archivedAt: _time(json['archivedAt']),
      color: color is int && color >= 0 ? color : null,
    );
  }

  static DateTime? _time(Object? value) =>
      value is int && value.abs() <= 8640000000000000
      ? DateTime.fromMillisecondsSinceEpoch(value)
      : null;

  @override
  bool operator ==(Object other) =>
      other is VaultRecord &&
      other.id == id &&
      other.name == name &&
      other.createdAt == createdAt &&
      other.biometric == biometric &&
      other.changedAt == changedAt &&
      other.backedUpAt == backedUpAt &&
      other.reminderDismissedAt == reminderDismissedAt &&
      other.archivedAt == archivedAt &&
      other.color == color;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    createdAt,
    biometric,
    changedAt,
    backedUpAt,
    reminderDismissedAt,
    archivedAt,
    color,
  );
}

/// The envelope ID of a full backup. No vault may use it.
const allVaultsId = 'all-vaults';

/// IDs name files and storage keys, so they use a safe lower-case alphabet.
final RegExp _vaultIdPattern = RegExp(r'^[a-z0-9-]{1,64}$');

final RegExp _reservedFileName = RegExp(
  r'^(con|prn|aux|nul|com[1-9]|lpt[1-9])$',
);

/// Whether [id] may name an encrypted envelope: a vault or a full backup.
bool isValidEnvelopeId(String id) =>
    _vaultIdPattern.hasMatch(id) && !_reservedFileName.hasMatch(id);

bool isValidVaultId(String id) => id != allVaultsId && isValidEnvelopeId(id);

/// A random ID that suits a file name and a storage key.
String newVaultId() {
  final raw = toBase64(randomBytes(12), url: true, padding: false);
  return raw.toLowerCase().replaceAll('_', '-');
}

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
