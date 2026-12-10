import 'package:material_ui/material_ui.dart';

/// Every icon the app shows, one per meaning, all from the rounded family.
/// Code writes `Icon(AppIcon.copy.data)`, never `Icons.*` directly.
enum AppIcon {
  add(Icons.add_rounded),
  copy(Icons.content_copy_rounded),
  done(Icons.check_rounded),
  edit(Icons.edit_rounded),
  delete(Icons.delete_rounded),
  deleteForever(Icons.delete_forever_rounded),
  restore(Icons.undo_rounded),
  trash(Icons.auto_delete_rounded),
  emptyTrash(Icons.delete_sweep_rounded),
  archive(Icons.archive_rounded),
  archived(Icons.inventory_2_rounded),
  lock(Icons.lock_rounded),
  lockTimer(Icons.lock_clock_rounded),
  unlocked(Icons.lock_open_rounded),
  biometric(Icons.fingerprint_rounded),
  passphrase(Icons.password_rounded),
  reveal(Icons.visibility_rounded),
  hide(Icons.visibility_off_rounded),
  backup(Icons.save_rounded),
  restoreBackup(Icons.settings_backup_restore_rounded),
  scan(Icons.qr_code_scanner_rounded),
  image(Icons.image_rounded),
  fileImport(Icons.upload_file_rounded),
  export(Icons.qr_code_2_rounded),
  manual(Icons.keyboard_rounded),
  search(Icons.search_rounded),
  clear(Icons.cancel_rounded),
  close(Icons.close_rounded),
  settings(Icons.settings_rounded),
  theme(Icons.contrast_rounded),
  timer(Icons.timer_rounded),
  info(Icons.info_rounded),
  link(Icons.open_in_new_rounded),
  success(Icons.check_circle_rounded),
  unmet(Icons.radio_button_unchecked_rounded),
  warning(Icons.warning_rounded),
  pin(Icons.push_pin_rounded),
  move(Icons.drive_file_move_rounded),
  nextCode(Icons.skip_next_rounded),
  back(Icons.chevron_left_rounded),
  forward(Icons.chevron_right_rounded),
  expand(Icons.unfold_more_rounded),
  more(Icons.more_vert_rounded),
  palette(Icons.keyboard_command_key_rounded),
  torch(Icons.flashlight_on_rounded),
  brand(Icons.security_rounded);

  const AppIcon(this.data);

  final IconData data;
}
