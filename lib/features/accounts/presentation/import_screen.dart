import 'package:material_ui/material_ui.dart';

import '../../../app/app.dart';
import '../../../shared/overlays.dart';
import '../../../shared/theme.dart';
import '../../../shared/util.dart';
import '../../../shared/widgets.dart';
import '../domain/account.dart';
import '../domain/ga_migration.dart';
import '../domain/otpauth.dart';
import 'account_widgets.dart';
import 'scanner_view.dart';

/// Scans a Google Authenticator export code and imports the chosen accounts.
class ImportScreen extends StatefulWidget {
  const ImportScreen({super.key});

  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends State<ImportScreen> {
  static const _steps = [
    'Open Google Authenticator',
    'Tap ⋮ → Transfer accounts → Export',
    'Scan the QR code it shows',
  ];

  List<Account> _found = [];
  final Set<String> _sel = {};
  bool _saving = false;
  String? _notice;

  bool _onCode(String raw) {
    if (_found.isNotEmpty) return true;
    final migration = GoogleAuthMigration.parsePart(raw);
    var accounts = migration?.accounts ?? <Account>[];
    if (accounts.isEmpty) {
      final single = OtpAuth.parse(raw);
      if (single != null) accounts = [single];
    }
    if (accounts.isEmpty) {
      if (_notice == null && raw.toLowerCase().startsWith('otpauth')) {
        setState(
          () => _notice = 'This QR code has no supported TOTP accounts.',
        );
      }
      return false;
    }
    setState(() {
      _found = accounts;
      _sel.addAll(accounts.map((a) => a.id));
      _notice = [
        if (migration != null && migration.total > 1)
          'Part ${migration.index + 1} of ${migration.total}. Import the other parts separately.',
        if (migration != null && migration.skipped > 0)
          'Skipped ${migration.skipped} ${migration.skipped == 1 ? 'entry' : 'entries'}.',
      ].join(' ');
    });
    return true;
  }

  Future<void> _import() async {
    if (_saving || _sel.isEmpty) return;
    final app = AppScope.appOf(context);
    final items = _found.where((a) => _sel.contains(a.id)).toList();
    var added = 0;
    setState(() => _saving = true);
    final saved = await runAction(
      context,
      () async => added = await app.importAccounts(items),
      failed: 'Could not save imported accounts',
    );
    if (!mounted) return;
    if (!saved) return setState(() => _saving = false);
    if (ModalRoute.of(context)?.isCurrent != true) return;
    showAppToast(context, 'Imported ${countLabel(added, 'account')}');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => BackPage(
    title: 'Import accounts',
    subtitle: _notice?.isNotEmpty == true
        ? _notice
        : 'From Google Authenticator',
    child: ListView(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 30),
      children: _found.isEmpty ? _scanStep() : _selectStep(),
    ),
  );

  List<Widget> _scanStep() {
    final theme = context.theme;
    return [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: theme.cardDecoration(),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 11,
          children: [
            for (final (i, step) in _steps.indexed)
              Expanded(
                child: Column(
                  spacing: 7,
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: theme.accentSoft,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '${i + 1}',
                        style: theme.ui(
                          size: 13,
                          weight: FontWeight.w700,
                          color: theme.accent,
                        ),
                      ),
                    ),
                    Text(
                      step,
                      textAlign: TextAlign.center,
                      style: theme.ui(
                        size: 11.5,
                        weight: FontWeight.w400,
                        color: theme.muted,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      ScannerView(onCode: _onCode),
      const SizedBox(height: 16),
      Text(
        'Looking for an export QR code…',
        textAlign: TextAlign.center,
        style: theme.ui(size: 13.5, weight: FontWeight.w400, color: theme.dim),
      ),
    ];
  }

  List<Widget> _selectStep() {
    final theme = context.theme;
    final allOn = _sel.length == _found.length;
    return [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '${countLabel(_found.length, 'account')} found',
            style: theme.label,
          ),
          TextButton(
            onPressed: () => setState(() {
              _sel.clear();
              if (!allOn) _sel.addAll(_found.map((a) => a.id));
            }),
            child: Text(allOn ? 'Deselect all' : 'Select all'),
          ),
        ],
      ),
      const SizedBox(height: 6),
      for (final a in _found)
        Padding(
          padding: const EdgeInsets.only(bottom: 9),
          child: _selectable(theme, a, _sel.contains(a.id)),
        ),
      const SizedBox(height: 18),
      FilledButton.icon(
        icon: const Icon(Icons.check_rounded),
        label: Text('Import ${countLabel(_sel.length, 'account')}'),
        onPressed: _saving || _sel.isEmpty ? null : _import,
      ),
    ];
  }

  Widget _selectable(AppTheme theme, Account account, bool selected) =>
      GestureDetector(
        onTap: () => setState(
          () => selected ? _sel.remove(account.id) : _sel.add(account.id),
        ),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.fromLTRB(13, 13, 5, 13),
          decoration: theme.cardDecoration(
            outline: selected
                ? theme.accent.withValues(alpha: 0.45)
                : theme.border,
          ),
          child: Row(
            spacing: 13,
            children: [
              BrandTile(account: account, size: 40, radius: 12),
              Expanded(
                child: AccountCaption(
                  account: account,
                  titleSize: 15,
                  labelSize: 12.5,
                ),
              ),
              IgnorePointer(
                child: Checkbox(value: selected, onChanged: (_) {}),
              ),
            ],
          ),
        ),
      );
}
