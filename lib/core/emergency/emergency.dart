import 'dart:ui' show Locale;

/// The local emergency number for the phone's region.
///
/// Region comes from the device locale (e.g. en_GB -> GB). For medical help
/// we prefer the ambulance or general number where a country splits them.
/// Unknown regions get 112, which GSM phones route to emergency services on
/// almost every mobile network (as they do 911).
class EmergencyNumbers {
  EmergencyNumbers._();

  static const fallback = '112';

  static const _eu112 = [
    'AT', 'BE', 'BG', 'HR', 'CY', 'CZ', 'DK', 'EE', 'FI', 'FR', 'DE', 'GR', //
    'HU', 'IE', 'IT', 'LV', 'LT', 'LU', 'MT', 'NL', 'PL', 'PT', 'RO', 'SK',
    'SI', 'ES', 'SE', 'IS', 'NO', 'CH', 'LI',
  ];

  static final Map<String, String> byRegion = {
    // North America and 911 countries
    'US': '911', 'CA': '911', 'MX': '911', 'PR': '911', 'GU': '911',
    'VI': '911', 'AR': '911', 'PH': '911', 'PA': '911', 'CR': '911',
    'SV': '911', 'HN': '911', 'DO': '911', 'EC': '911', 'PY': '911',
    'UY': '911', 'JO': '911',
    // UK and 999 countries
    'GB': '999', 'HK': '999', 'MO': '999', 'MY': '999', 'BD': '999',
    'KE': '999', 'TT': '999',
    // Europe (EU 112 plus EEA / Switzerland)
    for (final c in _eu112) c: '112',
    // Other 112 countries
    'IN': '112', 'TR': '112', 'RU': '112', 'UA': '112', 'GE': '112',
    'KZ': '112', 'ZA': '112', 'NG': '112',
    // Gulf
    'OM': '9999', 'AE': '999', 'SA': '911', 'QA': '999', 'KW': '112',
    'BH': '999',
    // Asia-Pacific and others with their own numbers
    'AU': '000', 'NZ': '111', 'JP': '119', 'KR': '119', 'TW': '119',
    'CN': '120', 'SG': '995', 'IL': '101', 'BR': '192', 'EG': '123',
    'CO': '123',
  };

  static String forRegion(String? countryCode) {
    if (countryCode == null || countryCode.isEmpty) return fallback;
    return byRegion[countryCode.toUpperCase()] ?? fallback;
  }

  /// The first locale that names a region decides (users can list several).
  static String forLocales(Iterable<Locale> locales) {
    for (final l in locales) {
      final cc = l.countryCode;
      if (cc != null && cc.isNotEmpty) return forRegion(cc);
    }
    return fallback;
  }
}

/// Builds the "text my emergency contacts" link. It only opens the phone's
/// messages app with the text ready; the user presses Send. Nothing is sent
/// in the background and no location is attached (the user can add it in
/// the messages app).
class EmergencySms {
  EmergencySms._();

  static const message =
      'I need help. Please call me or come as soon as you can. '
      '(Sent from Silver Suite)';

  /// Keeps "+" and digits: "+1 (555) 013-4" -> "+15550134".
  static String cleanNumber(String raw) =>
      raw.replaceAll(RegExp(r'[^0-9+]'), '');

  /// iOS: `sms://open?addresses=a,b&body=...` (several recipients).
  /// Android: `sms:a,b?body=...` (Google Messages and Samsung both accept
  /// commas).
  static Uri build({
    required Iterable<String> phones,
    required bool isIos,
    String body = message,
  }) {
    final to = phones.map(cleanNumber).where((p) => p.isNotEmpty).join(',');
    final text = Uri.encodeComponent(body);
    return Uri.parse(
      isIos ? 'sms://open?addresses=$to&body=$text' : 'sms:$to?body=$text',
    );
  }
}
