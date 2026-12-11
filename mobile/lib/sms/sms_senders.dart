/// Bank SMS sender IDs (DLT headers such as `VM-HDFCBK-S`).
///
/// Keep [allBankCodes] in sync with `SmsFilter.kt` on Android, which applies
/// the same allow-list before anything is stored.
abstract final class SmsSenders {
  static const hdfc = {'HDFCBK', 'HDFCBN', 'HDFCCC', 'HDFCCD'};
  static const sbi = {
    'SBIUPI',
    'SBIINB',
    'SBIPSG',
    'SBMSMS',
    'CBSSBI',
    'ATMSBI',
    'SBIBNK',
    'SBISMS',
  };
  static const icici = {'ICICIB', 'ICICIT', 'ICICIO'};
  static const axis = {'AXISBK', 'AXISMR', 'AXISCC', 'AXISBN'};
  static const kotak = {'KOTAKB', 'KOTAKM', 'KMBANK'};

  /// Other banks handled by the generic parser, with display names.
  static const others = {
    'IDFCFB': 'IDFC FIRST Bank',
    'YESBNK': 'Yes Bank',
    'INDUSB': 'IndusInd Bank',
    'PNBSMS': 'PNB',
    'BOBTXN': 'Bank of Baroda',
    'BOBSMS': 'Bank of Baroda',
    'CANBNK': 'Canara Bank',
    'UNIONB': 'Union Bank of India',
    'FEDBNK': 'Federal Bank',
    'AUBANK': 'AU Small Finance Bank',
    'SCBANK': 'Standard Chartered',
    'CITIBK': 'Citibank',
    'HSBCIN': 'HSBC',
    'IDBIBK': 'IDBI Bank',
    'IOBCHN': 'Indian Overseas Bank',
    'BOIIND': 'Bank of India',
    'CENTBK': 'Central Bank of India',
    'PAYTMB': 'Paytm Payments Bank',
    'AIRBNK': 'Airtel Payments Bank',
    'SBICRD': 'SBI Card',
    'SBMCRD': 'SBI Card',
    'AMEXIN': 'American Express',
    'ONECRD': 'OneCard',
  };

  static Set<String> get allBankCodes => {
    ...hdfc,
    ...sbi,
    ...icici,
    ...axis,
    ...kotak,
    ...others.keys,
  };

  /// `VM-HDFCBK-S` → `HDFCBK`; `HDFCBK` → `HDFCBK`; `+9198…` stays as is.
  static String normalize(String sender) {
    final parts = sender.trim().toUpperCase().split('-');
    if (parts.length >= 2 && parts[0].length == 2) return parts[1];
    return parts[0];
  }

  static bool isBank(String sender) => allBankCodes.contains(normalize(sender));

  /// Guesses a pseudo sender for pasted text, so the matching bank parser
  /// runs. Prefixed `PS-` (pasted) so it is never confused with a real header.
  static String senderForPaste(String body) {
    final b = body.toLowerCase();
    if (b.contains('hdfc')) return 'PS-HDFCBK';
    if (b.contains('icici')) return 'PS-ICICIB';
    if (b.contains('axis')) return 'PS-AXISBK';
    if (b.contains('kotak')) return 'PS-KOTAKB';
    if (RegExp(r'\bsbi\b|state bank').hasMatch(b)) return 'PS-SBIINB';
    return 'PS-UNKNWN';
  }
}
