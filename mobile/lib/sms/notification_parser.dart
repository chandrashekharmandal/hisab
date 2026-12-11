import '../data/apps.dart';
import 'bank_parsers.dart';
import 'parsed_sms.dart';
import 'sms_parser_registry.dart';
import 'sms_senders.dart';
import 'transaction_sms_parser.dart';
import 'tx_enums.dart';

/// Payment / bank apps whose notifications are read. Keep in sync with
/// `PaymentNotificationListener.PAYMENT_APPS` in Kotlin.
abstract final class NotificationApps {
  static const prefix = 'NOTIF:';

  static const names = <String, String>{
    'com.google.android.apps.nbu.paisa.user': 'Google Pay',
    'com.phonepe.app': 'PhonePe',
    'net.one97.paytm': 'Paytm',
    'in.org.npci.upiapp': 'BHIM',
    'com.dreamplug.androidapp': 'CRED',
    'in.amazon.mShop.android.shopping': 'Amazon Pay',
    'com.mobikwik_new': 'MobiKwik',
    'com.freecharge.android': 'Freecharge',
    'money.super.payments': 'super.money',
    'com.naviapp': 'Navi',
    'com.myairtelapp': 'Airtel Thanks',
    'com.sbi.lotusintouch': 'SBI YONO',
    'com.sbi.SBIFreedomPlus': 'YONO Lite',
    'com.sbi.upi': 'BHIM SBI Pay',
    'com.axis.mobile': 'Axis Mobile',
    'com.axisbank.open': 'Axis open',
    'com.msf.kbank.mobile': 'Kotak',
    'com.kotak811mobilebankingapp.instantsavingsupiscanandpayrecharge': 'Kotak811',
    'com.google.android.gm': 'Bank email alert',
    'com.snapwork.hdfc': 'HDFC Bank',
    'com.hdfcbank.payzapp': 'PayZapp',
    'com.csam.icici.bank.imobile': 'ICICI iMobile',
    'com.icicibank.pockets': 'ICICI Pockets',
    'com.idfcfirstbank.optimus': 'IDFC FIRST',
    'com.yesbank': 'Yes Bank',
    'com.onecard.android': 'OneCard',
    'com.sbicard.SBICard': 'SBI Card',
    'com.whatsapp': 'WhatsApp',
    'com.whatsapp.w4b': 'WhatsApp Business',
  };

  static const whatsapp = {'com.whatsapp', 'com.whatsapp.w4b'};

  static bool isWhatsApp(String sender) => whatsapp.contains(packageOf(sender));

  /// Shopping / food / travel apps (their own order notifications).
  static bool isShoppingApp(String sender) => appPackages.containsKey(packageOf(sender));

  /// Payment apps (not bank apps): a default account can be set for these
  /// because their notifications rarely name the account.
  static const paymentApps = [
    'com.google.android.apps.nbu.paisa.user',
    'com.phonepe.app',
    'net.one97.paytm',
    'in.org.npci.upiapp',
    'com.dreamplug.androidapp',
    'com.mobikwik_new',
    'com.freecharge.android',
    'money.super.payments',
    'com.naviapp',
  ];

  /// Bank named by a bank app's package, to narrow account matches.
  static const _institution = <String, String>{
    'com.sbi.lotusintouch': 'SBI',
    'com.sbi.SBIFreedomPlus': 'SBI',
    'com.sbi.upi': 'SBI',
    'com.axis.mobile': 'Axis Bank',
    'com.axisbank.open': 'Axis Bank',
    'com.msf.kbank.mobile': 'Kotak Mahindra Bank',
    'com.kotak811mobilebankingapp.instantsavingsupiscanandpayrecharge': 'Kotak Mahindra Bank',
    'com.snapwork.hdfc': 'HDFC Bank',
    'com.hdfcbank.payzapp': 'HDFC Bank',
    'com.csam.icici.bank.imobile': 'ICICI Bank',
    'com.icicibank.pockets': 'ICICI Bank',
    'com.idfcfirstbank.optimus': 'IDFC FIRST Bank',
    'com.yesbank': 'Yes Bank',
    'com.myairtelapp': 'Airtel Payments Bank',
    'com.sbicard.SBICard': 'SBI Card',
  };

  static bool isNotification(String sender) => sender.startsWith(prefix);

  static String packageOf(String sender) =>
      isNotification(sender) ? sender.substring(prefix.length) : sender;

  static String label(String sender) {
    final pkg = packageOf(sender);
    return names[pkg] ?? pkg;
  }

  static String? institution(String sender) => _institution[packageOf(sender)];
}

const _amt = r'(?<amount>\d[\d,]*(?:\.\d{1,2})?)';
const _rs = r'(?:rs\.?|inr|₹)\s?';
const _end = r'(?=\s+(?:on|via|using|from|through|for|at|with|in)\b|[.!,|]|$)';

/// Layouts used by UPI apps ("You paid ₹250 to Zomato", "Received ₹500 from
/// Rahul"), falling back to the generic bank rules for bank-app alerts.
final class NotificationSmsParser extends BankSmsParser {
  NotificationSmsParser()
    : super(
        id: 'notif.v1',
        institution: null,
        senderCodes: const {},
        patterns: [
          SmsPattern(
            '(?:you\\s+)?(?:have\\s+)?(?:paid|sent)\\s+$_rs$_amt\\s+to\\s+(?<merchant>.+?)$_end',
            direction: TxDirection.debit,
            method: PaymentMethod.upi,
          ),
          SmsPattern(
            '$_rs$_amt\\s+(?:paid|sent|transferred)\\s+to\\s+(?<merchant>.+?)$_end',
            direction: TxDirection.debit,
            method: PaymentMethod.upi,
          ),
          SmsPattern(
            'payment\\s+of\\s+$_rs$_amt\\s+to\\s+(?<merchant>.+?)\\s+(?:was\\s+|is\\s+|has\\s+been\\s+)?(?:successful|completed|done)',
            direction: TxDirection.debit,
            method: PaymentMethod.upi,
          ),
          SmsPattern(
            '(?:you\\s+)?(?:have\\s+)?(?:received|got)\\s+$_rs$_amt\\s+from\\s+(?<merchant>.+?)$_end',
            direction: TxDirection.credit,
            method: PaymentMethod.upi,
          ),
          SmsPattern(
            '$_rs$_amt\\s+received\\s+from\\s+(?<merchant>.+?)$_end',
            direction: TxDirection.credit,
            method: PaymentMethod.upi,
          ),
          // App order / ride / booking totals.
          SmsPattern(
            '(?:order|booking|ride|trip|bill)\\s+(?:total|value|amount|fare)\\s*(?:of|is|:)?\\s*$_rs$_amt',
            direction: TxDirection.debit,
          ),
          SmsPattern(
            '(?:total|fare|amount paid|paid)\\s*(?:of|is|:)?\\s*$_rs$_amt',
            direction: TxDirection.debit,
          ),
          // WhatsApp order / payment confirmations from apps.
          SmsPattern(
            '(?:order|booking|payment|purchase)\\s+(?:of|for|worth|amount(?:ing)? to)\\s+$_rs$_amt',
            direction: TxDirection.debit,
          ),
          SmsPattern(
            '$_rs$_amt\\s+(?:has been\\s+|was\\s+)?(?:paid|charged|deducted)(?:\\s+successfully)?',
            direction: TxDirection.debit,
          ),
          SmsPattern(
            '^(?<merchant>[^₹\\n]{2,40}?)\\s+(?:paid|sent)\\s+you\\s+$_rs$_amt',
            direction: TxDirection.credit,
            method: PaymentMethod.upi,
          ),
        ],
      );

  @override
  bool supports(String sender) => NotificationApps.isNotification(sender);

  @override
  String? institutionFor(String sender, String text) =>
      NotificationApps.institution(sender) ?? GenericSmsParser().institutionFor(sender, text);
}

final _notifParser = NotificationSmsParser();

/// Parses a queued payment-app notification. Bank-app notifications usually
/// copy the bank SMS text, so the bank parsers are tried when the app is a
/// bank's; UPI-app layouts are tried first otherwise.
ParsedSms? parseNotification(
  SmsParserRegistry registry,
  String sender,
  String body,
  DateTime receivedAt,
) {
  final pkg = NotificationApps.packageOf(sender);
  if (NotificationApps.isWhatsApp(sender)) {
    return _parseWhatsApp(registry, sender, body, receivedAt);
  }
  if (NotificationApps.isShoppingApp(sender)) return _parseAppOrder(sender, body, receivedAt);
  if (pkg == 'com.google.android.gm') return _parseBankMail(registry, body, receivedAt);
  // Title and text are separate lines; keep that boundary so a merchant
  // name doesn't swallow the next line ("Zomato | Tap to see details").
  final piped = body.trim().replaceAll(RegExp(r'\s*\n\s*'), ' | ');
  final ownLayouts = _notifParser.parse(sender, piped, receivedAt);
  if (ownLayouts != null && NotificationApps.paymentApps.contains(pkg)) return ownLayouts;
  final bankSender = SmsSenders.senderForPaste(
    '${NotificationApps.institution(sender) ?? ''} $body',
  );
  final viaBank = registry.parse(bankSender, body, receivedAt);
  return viaBank ?? ownLayouts;
}

/// A WhatsApp business chat: the first line is the chat name (bank or app),
/// the rest is the message. Bank chats use the bank parsers; app chats use
/// the payment layouts, with the app as the merchant.
ParsedSms? _parseWhatsApp(
  SmsParserRegistry registry,
  String sender,
  String body,
  DateTime receivedAt,
) {
  final lines = body.split('\n');
  final chat = lines.first.trim();
  final text = lines.skip(1).join('\n').trim();
  if (text.isEmpty) return null;
  final app = detectApp(chat);
  if (app == null) {
    // Bank chat: same text as the bank SMS.
    return registry.parse(SmsSenders.senderForPaste('$chat $text'), text, receivedAt);
  }
  final p =
      _notifParser.parse(sender, text.replaceAll(RegExp(r'\s*\n\s*'), ' | '), receivedAt) ??
      registry.parse(SmsSenders.senderForPaste(text), text, receivedAt);
  if (p == null || p.direction != TxDirection.debit) return p;
  return ParsedSms(
    parserId: 'wa.v1',
    amount: p.amount,
    direction: p.direction,
    transactionType: p.transactionType,
    paymentMethod: p.paymentMethod,
    lastFour: p.lastFour,
    institution: p.institution,
    merchant: app.name,
    referenceNumber: p.referenceNumber,
    transactionDate: p.transactionDate,
    availableBalance: p.availableBalance,
  );
}

/// A shopping / food / travel app's own notification ("Your order of ₹349
/// is placed"). Debits only; the app is the merchant unless the text pays
/// someone else (e.g. Amazon Pay "You paid ₹200 to Ravi").
ParsedSms? _parseAppOrder(String sender, String body, DateTime receivedAt) {
  final p = _notifParser.parse(
    sender,
    body.trim().replaceAll(RegExp(r'\s*\n\s*'), ' | '),
    receivedAt,
  );
  if (p == null || p.direction != TxDirection.debit) return null;
  final app = appForPackage(NotificationApps.packageOf(sender));
  final paidSomeoneElse = p.merchant != null && detectApp(p.merchant) == null;
  return ParsedSms(
    parserId: 'app.v1',
    amount: p.amount,
    direction: p.direction,
    transactionType: p.transactionType,
    paymentMethod: p.paymentMethod,
    lastFour: p.lastFour,
    institution: p.institution,
    merchant: paidSomeoneElse ? p.merchant : (detectApp('${p.merchant ?? ''} $body') ?? app)?.name,
    referenceNumber: p.referenceNumber,
    transactionDate: p.transactionDate,
  );
}

/// A bank's transaction-alert email shown as a Gmail notification: the
/// first line is the sender, the rest is the mail text (same wording as the
/// bank's SMS, padded with invisible characters and footer lines).
ParsedSms? _parseBankMail(SmsParserRegistry registry, String body, DateTime receivedAt) {
  final lines = body.split('\n');
  final from = lines.first.trim();
  final text = lines
      .skip(1)
      .map((l) => l.replaceAll(RegExp('[\u200b-\u200f\u2060\ufeff\u00a0]'), ' ').trim())
      .where(
        (l) =>
            l.isNotEmpty &&
            !RegExp(
              r'click here|do not reply|copyright|privacy policy|explore card offers|not you\?',
              caseSensitive: false,
            ).hasMatch(l),
      )
      .join(' ');
  if (text.isEmpty) return null;
  final p = registry.parse(SmsSenders.senderForPaste('$from $text'), text, receivedAt);
  if (p == null || p.merchant != null) return p;
  // Card alerts print a clipped code ("UPI-K-123456-ZEP"); name the app if known.
  final app = detectApp(text);
  if (app == null) return p;
  return ParsedSms(
    parserId: p.parserId,
    amount: p.amount,
    direction: p.direction,
    transactionType: p.transactionType,
    paymentMethod: p.paymentMethod,
    lastFour: p.lastFour,
    institution: p.institution,
    merchant: app.name,
    referenceNumber: p.referenceNumber,
    transactionDate: p.transactionDate,
    counterpartyLastFour: p.counterpartyLastFour,
    availableBalance: p.availableBalance,
  );
}
