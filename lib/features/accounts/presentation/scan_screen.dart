import 'package:material_ui/material_ui.dart';

import '../../../app/app.dart';
import '../../../shared/theme.dart';
import '../../../shared/widgets.dart';
import '../domain/account.dart';
import '../domain/otpauth.dart';
import 'account_widgets.dart';
import 'manual_add_screen.dart';
import 'scanner_view.dart';

/// Scans a setup QR code and adds its account.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  Account? _found;
  bool _saving = false;
  bool _invalidCode = false;

  bool _onCode(String raw) {
    if (_found != null) return true;
    final acct = OtpAuth.parse(raw);
    if (acct == null) {
      if (!_invalidCode && raw.toLowerCase().startsWith('otpauth:')) {
        setState(() => _invalidCode = true);
      }
      return false;
    }
    setState(() {
      _found = acct;
      _invalidCode = false;
    });
    return true;
  }

  Future<void> _add(Account account) async {
    setState(() => _saving = true);
    if (!await addAccountAndClose(context, account) && mounted) {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final found = _found;
    return BackPage(
      title: 'Scan QR code',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 30),
        children: [
          if (found == null)
            ScannerView(onCode: _onCode)
          else
            AspectRatio(
              aspectRatio: 1,
              child: Container(
                decoration: BoxDecoration(
                  color: theme.accentSoft,
                  borderRadius: BorderRadius.circular(AppTheme.radius),
                ),
                alignment: Alignment.center,
                child: Icon(Icons.check_circle, size: 64, color: theme.accent),
              ),
            ),
          const SizedBox(height: 18),
          Text(
            found != null ? 'Code detected' : 'Point at the QR code',
            textAlign: TextAlign.center,
            style: theme.title,
          ),
          const SizedBox(height: 4),
          Text(
            found != null
                ? 'Review and confirm the account below.'
                : _invalidCode
                ? 'This QR code has invalid or unsupported OTP settings.'
                : 'Align the QR code from your service inside the frame.',
            textAlign: TextAlign.center,
            style: theme.ui(
              size: 13.5,
              weight: FontWeight.w400,
              color: theme.dim,
            ),
          ),
          const SizedBox(height: 18),
          if (found == null)
            OutlinedButton.icon(
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Enter manually instead'),
              onPressed: () => Navigator.pushReplacement(
                context,
                appRoute(const ManualAddScreen()),
              ),
            )
          else ...[
            Container(
              padding: const EdgeInsets.all(15),
              decoration: theme.cardDecoration(),
              child: Row(
                spacing: 14,
                children: [
                  BrandTile(account: found, size: 46, radius: 14),
                  Expanded(child: AccountCaption(account: found)),
                  const Icon(Icons.check_circle, color: AppTheme.success),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              spacing: 11,
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _saving
                        ? null
                        : () => setState(() => _found = null),
                    child: const Text('Rescan'),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.add),
                    label: const Text('Add account'),
                    onPressed: _saving ? null : () => _add(found),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
