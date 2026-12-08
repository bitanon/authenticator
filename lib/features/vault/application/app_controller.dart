import 'package:flutter/foundation.dart';

import '../../accounts/domain/account.dart';
import '../../accounts/domain/merge_accounts.dart';
import '../../settings/data/security_preferences.dart';
import '../../unlock/data/secure_key_store.dart';
import '../data/vault_codec.dart';
import '../data/vault_crypto.dart';
import '../data/vault_store.dart';
import 'vault_session.dart';

class AppController extends ChangeNotifier {
  final security = SecurityPreferences();
  Future<void> cycleTimeout() async {
    await security.cycleTimeout();
    notifyListeners();
  }

  Future<void> toggleCodes() async {
    await security.toggleCodes();
    notifyListeners();
  }

  final VaultStore store;
  final SecureKeyStore keys;
  AppController({VaultStore? store, SecureKeyStore? keys})
    : store = store ?? VaultStore.instance,
      keys = keys ?? SecureKeyStore.instance;

  VaultSession? _session;
  bool _hasVault = false;
  bool _biometricEnabled = false;
  bool get biometricEnabled => _biometricEnabled;
  bool get hasVault => _hasVault;
  bool get isUnlocked => _session != null;
  List<Account> get accounts => _session?.accounts ?? const [];
  int get count => accounts.length;
  VaultSession get _active => _session ?? (throw StateError('Vault is locked'));

  Future<void> _pending = Future.value();
  Future<T> _queue<T>(Future<T> Function() action) {
    final result = _pending.then((_) => action());
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<void> init() async {
    _hasVault = await store.exists();
    await security.load();
    try {
      _biometricEnabled = await keys.isEnabled;
    } catch (_) {
      _biometricEnabled = false;
    }
    notifyListeners();
  }

  Future<void> createVault(String pin) => _queue(() async {
    if (await store.exists()) throw StateError('A vault already exists');
    final session = VaultSession.create(pin, []);
    await store.writeBlob(session.encrypt([]));
    _session = session;
    _hasVault = true;
    notifyListeners();
  });

  Future<bool> unlockWithPin(String pin) =>
      _unlock((blob) async => VaultCrypto.decryptWithPin(blob, pin));

  Future<bool> unlockWithCachedKey() => _unlock((blob) async {
    final key = await keys.readKey();
    return key == null ? null : VaultCrypto.openWithKey(blob, key);
  });

  Future<bool> _unlock(Future<DecryptedVault?> Function(String) decrypt) =>
      _queue(() async {
        final blob = await store.readBlob();
        if (blob == null) return false;
        try {
          final data = await decrypt(blob);
          if (data == null) return false;
          _session = VaultSession.open(data);
          notifyListeners();
          return true;
        } catch (_) {
          return false;
        }
      });

  void lock() {
    _session = null;
    notifyListeners();
  }

  Future<void> setBiometricEnabled(bool enabled) => _queue(() async {
    if (enabled) {
      await keys.saveKey(_active.key);
    } else {
      await keys.clear();
    }
    _biometricEnabled = enabled;
    notifyListeners();
  });

  Future<void> changePin(String pin) => _queue(() async {
    final old = _active;
    final next = VaultSession.create(pin, old.accounts);
    await store.writeBlob(next.encrypt(next.accounts));
    if (identical(_session, old)) _session = next;
    if (biometricEnabled) await keys.saveKey(next.key);
    notifyListeners();
  });

  Future<void> _save(List<Account> items) async {
    final session = _active;
    await store.writeBlob(session.encrypt(items));
    session.accounts = List.unmodifiable(items);
    notifyListeners();
  }

  Future<void> addAccount(Account item) => _queue(() async {
    if (!accounts.any((a) => a.id == item.id)) await _save([...accounts, item]);
  });

  Future<int> importAccounts(List<Account> items) => _queue(() async {
    final added = newAccounts(accounts, items);
    if (added.isNotEmpty) await _save([...accounts, ...added]);
    return added.length;
  });

  Future<void> deleteAccount(Account item) =>
      _queue(() => _save(accounts.where((a) => a.id != item.id).toList()));

  Future<void> saveEdit(
    String id, {
    required String issuer,
    required String label,
  }) => _queue(
    () => _save([
      for (final a in accounts)
        a.id == id ? a.copyWith(issuer: issuer, label: label) : a,
    ]),
  );

  String? exportEncrypted() => _session?.encrypt(accounts);

  List<Account>? decodeBackup(String blob, {String? pin}) {
    try {
      final data = pin == null
          ? VaultCrypto.openWithKey(blob, _active.key)
          : VaultCrypto.decryptWithPin(blob, pin);
      return VaultCodec.decode(data.json);
    } catch (_) {
      return null;
    }
  }
}
