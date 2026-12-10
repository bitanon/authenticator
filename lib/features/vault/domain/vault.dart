import 'package:hashlib/codecs.dart' show toBase64;
import 'package:hashlib/random.dart' show randomBytes;
import 'package:material_ui/material_ui.dart' show immutable;

/// A vault's name, color and dates. Its accounts are in its contents, and
/// both are stored encrypted under the app's passphrase.
@immutable
class VaultRecord {
  const VaultRecord({
    required this.id,
    required this.name,
    required this.createdAt,
    this.archivedAt,
    this.color,
  });

  final String id;
  final String name;
  final DateTime createdAt;

  /// When this vault moved to Archived vaults, or null while it's in use.
  final DateTime? archivedAt;

  /// The chosen place in the vault palette, or null for the color its ID
  /// picks.
  final int? color;

  bool get isArchived => archivedAt != null;

  VaultRecord copyWith({String? id, String? name, int? color}) => VaultRecord(
    id: id ?? this.id,
    name: name ?? this.name,
    createdAt: createdAt,
    archivedAt: archivedAt,
    color: color ?? this.color,
  );

  /// This record moved to Archived vaults at [time], or back in use when
  /// [time] is null.
  VaultRecord withArchivedAt(DateTime? time) => VaultRecord(
    id: id,
    name: name,
    createdAt: createdAt,
    archivedAt: time,
    color: color,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'createdAt': createdAt.millisecondsSinceEpoch,
    'archivedAt': archivedAt?.millisecondsSinceEpoch,
    'color': color,
  };

  /// Reads a stored record, or returns null when any field is missing or
  /// invalid.
  static VaultRecord? fromJson(Object? json) {
    if (json
        case {
          'id': final String id,
          'name': final String name,
          'createdAt': final Object? createdAt,
          'archivedAt': final Object? archivedAt,
          'color': final int? color,
        }
        when isValidVaultId(id) &&
            (archivedAt == null || storedTime(archivedAt) != null) &&
            (color == null || color >= 0)) {
      if (storedTime(createdAt) case final created?) {
        return VaultRecord(
          id: id,
          name: name,
          createdAt: created,
          archivedAt: storedTime(archivedAt),
          color: color,
        );
      }
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is VaultRecord &&
      other.id == id &&
      other.name == name &&
      other.createdAt == createdAt &&
      other.archivedAt == archivedAt &&
      other.color == color;

  @override
  int get hashCode => Object.hash(id, name, createdAt, archivedAt, color);
}

/// A stored time, or null when [value] isn't one a [DateTime] can hold.
DateTime? storedTime(Object? value) =>
    value is int && value.abs() <= 8640000000000000
    ? DateTime.fromMillisecondsSinceEpoch(value)
    : null;

/// IDs use a short, safe lower-case alphabet.
final RegExp _vaultIdPattern = RegExp(r'^[a-z0-9-]{1,64}$');

bool isValidVaultId(String id) => _vaultIdPattern.hasMatch(id);

/// A random vault ID.
String newVaultId() {
  final raw = toBase64(randomBytes(12), url: true, padding: false);
  return raw.toLowerCase().replaceAll('_', '-');
}
