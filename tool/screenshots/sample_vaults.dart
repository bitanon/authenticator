// The sample vaults the store screenshots show: made-up people and keys, at
// services a reader knows.
import 'package:authenticator/logic/accounts/otpauth.dart';
import 'package:authenticator/models/account.dart';

import '../../test/support/harness.dart';

Account _totp(String issuer, String label, String secret) =>
    OtpAuth.createAccount(
      kind: OtpKind.totp,
      issuer: issuer,
      label: label,
      secret: secret,
    );

final _personal = [
  _totp('GitHub', 'alex-morgan', 'JBSWY3DPEHPK3PXPJBSWY3DPEH'),
  _totp('Google', 'alex.morgan@example.com', 'GEZDGNBVGY3TQOJQGEZDGNBVGY'),
  _totp('Microsoft', 'alex@example.com', 'MFRGGZDFMZTWQ2LKNNWG23TPOA'),
  _totp('Dropbox', 'alex@example.com', 'KRUGKIDROVUWG2ZAMJZG653OEB'),
  _totp('Discord', 'alexm', 'ONSWG4TFORXXK4TMMFZXIZLSMF'),
  _totp('Proton', 'alex@example.com', 'NB2HI4DTHIXS6Z3JORUHKYROMN'),
  OtpAuth.createAccount(
    kind: OtpKind.steam,
    issuer: 'Steam',
    label: 'alexmorgan',
    secret: 'IFBEGRCFIZDUQSKKJNGE2TSPKA',
  ),
];

final _work = [
  _totp('AWS', 'alex@acme.example', 'OBQXG43XN5ZGIMJSGMZDINJWG4'),
  _totp('Slack', 'Acme team', 'MNXW23LFNZ2CA3LFONZWCZ3FEB'),
  _totp('Okta', 'alex@acme.example', 'NFXHIZLSMVZXIZLEEBUW4IDCNF'),
  _totp('Atlassian', 'alex@acme.example', 'MFZXGYLTONUWC3RAMFRWCZDFNV'),
];

final _family = [
  _totp('Netflix', 'morgan.family@example.com', 'NZSXI5DMNF4CA3LPOJTWC3RAMN'),
  _totp('Apple', 'sam.morgan@example.com', 'MFYHA3DFEBZWC3JAN5ZGOYLOEB'),
  _totp('Amazon', 'morgan.family@example.com', 'MFWWC6TPNYQGM2LMNVQXEYLOEB'),
];

/// Fills the app with three vaults of sample accounts, and returns the IDs
/// of Personal and Work.
Future<(String, String)> fillSampleVaults(Harness harness) async {
  final app = harness.app;
  final personal = await harness.setUp();
  final work = await harness.createVault('Work');
  final family = await harness.createVault('Family');
  await app.vaultActions.setColor(work, 3);
  await app.vaultActions.setColor(family, 1);
  await app.accountActions.import(personal, _personal);
  await app.accountActions.import(work, _work);
  await app.accountActions.import(family, _family);
  return (personal, work);
}
