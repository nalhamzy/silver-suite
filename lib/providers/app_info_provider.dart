import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// "Version 1.1.0 (10)", read from the installed build instead of a
/// hard-coded string.
final appVersionProvider = FutureProvider<String>((ref) async {
  try {
    final info = await PackageInfo.fromPlatform();
    final build = info.buildNumber.isEmpty ? '' : ' (${info.buildNumber})';
    return 'Version ${info.version}$build';
  } catch (_) {
    return '';
  }
});
