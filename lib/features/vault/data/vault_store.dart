import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists the encrypted vault blob. Uses a file on native platforms and
/// falls back to SharedPreferences on web (no file system).
class VaultStore {
  VaultStore._();
  static final VaultStore instance = VaultStore._();

  static const _fileName = 'bitanon_vault.enc';
  static const _prefsKey = 'bitanon_vault_blob';

  File? _file;

  Future<File> _ensureFile() async {
    if (_file != null) return _file!;
    final dir = await getApplicationDocumentsDirectory();
    return _file = File('${dir.path}/$_fileName');
  }

  /// Whether a vault has been created (i.e. a PIN was set).
  Future<bool> exists() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      return prefs.containsKey(_prefsKey);
    }
    return (await _ensureFile()).exists();
  }

  Future<String?> readBlob() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_prefsKey);
    }
    final f = await _ensureFile();
    if (!await f.exists()) return null;
    return f.readAsString();
  }

  Future<void> writeBlob(String blob) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setString(_prefsKey, blob)) {
        throw StateError('Vault write failed');
      }
      return;
    }
    final f = await _ensureFile();
    final pending = File('${f.path}.tmp');
    await pending.writeAsString(blob, flush: true);
    await pending.rename(f.path);
  }

  Future<void> delete() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsKey);
      return;
    }
    final f = await _ensureFile();
    if (await f.exists()) await f.delete();
  }
}
