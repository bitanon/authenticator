import 'package:url_launcher/url_launcher.dart';

/// Opens [url] in the system's browser or the app that handles it. Returns
/// whether it opened.
Future<bool> openLink(Uri url) async {
  try {
    return await launchUrl(url, mode: LaunchMode.externalApplication);
  } catch (_) {
    // Launchers may throw when the platform has no handler.
    return false;
  }
}
