import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Result of trying to open a deeplink.
enum LaunchStatus { opened, invalid, noHandler, failed }

class LaunchOutcome {
  const LaunchOutcome(this.status, [this.message]);

  final LaunchStatus status;
  final String? message;

  bool get opened => status == LaunchStatus.opened;
}

final _schemePattern = RegExp(r'^[A-Za-z][A-Za-z0-9+.\-]*:');
final _whitespace = RegExp(r'\s');

/// Returns an error message for [input], or null when it looks like a
/// deeplink that can be handed to Android. Leading and trailing
/// whitespace is ignored.
String? validateDeeplink(String input) {
  final link = input.trim();
  if (link.isEmpty) return 'Enter a deeplink';
  if (_whitespace.hasMatch(link)) return 'A deeplink cannot contain spaces';
  if (!_schemePattern.hasMatch(link)) {
    return 'Add a scheme, for example https:// or myapp://';
  }
  if (Uri.tryParse(link) == null) return 'This is not a valid URI';
  return null;
}

/// Opens deeplinks. Swapped for a fake in tests.
abstract class LinkLauncher {
  Future<LaunchOutcome> open(String link);
}

/// Opens links with an ACTION_VIEW intent through url_launcher, so the
/// matching app (or the browser for http/https) handles them.
class UrlLinkLauncher implements LinkLauncher {
  const UrlLinkLauncher();

  @override
  Future<LaunchOutcome> open(String input) async {
    final link = input.trim();
    final error = validateDeeplink(link);
    if (error != null) return LaunchOutcome(LaunchStatus.invalid, error);
    try {
      final ok = await launchUrl(
        Uri.parse(link),
        mode: LaunchMode.externalApplication,
      );
      return ok
          ? const LaunchOutcome(LaunchStatus.opened)
          : const LaunchOutcome(LaunchStatus.noHandler, 'No app can open this link');
    } on PlatformException catch (e) {
      if (e.code == 'ACTIVITY_NOT_FOUND') {
        return const LaunchOutcome(LaunchStatus.noHandler, 'No app can open this link');
      }
      return LaunchOutcome(LaunchStatus.failed, e.message ?? 'Could not open the link');
    } on ArgumentError catch (e) {
      return LaunchOutcome(LaunchStatus.invalid, e.message?.toString() ?? 'Invalid link');
    }
  }
}
