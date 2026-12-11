import '../core/money/money.dart';
import '../core/util/dates.dart';
import 'tx_enums.dart';

/// Shared, bank-agnostic extraction rules for Indian bank SMS.
abstract final class SmsText {
  static RegExp _re(String p) => RegExp(p, caseSensitive: false);

  // ---- messages that must be ignored ------------------------------------

  static final _otp = _re(
    r'\botp\b|one[\s-]?time[\s-]?pass(?:word|code)|verification code|'
    r'security code|\bpasscode\b',
  );
  static final _promo = _re(
    r'pre-?approved|apply now|click here|\bt\s?&\s?c\b|\boffers?\b|'
    r'congratulations|\bwin\b|eligible for|limited period|\bvoucher\b|'
    r'\bcoupon\b|\bdiscount\b|\bget (?:flat|up\s?to|upto)\b|avail now|'
    r'cashback (?:of )?up\s?to',
  );
  static final _failed = _re(
    r'\bfailed\b|\bdeclined\b|\bunsuccessful\b|not successful|'
    r'could not be (?:processed|completed)|\brejected\b|'
    r'insufficient (?:funds|balance)|(?:has been|was) cancell?ed',
  );
  static final _collectRequest = _re(
    r'has requested|requested (?:money|payment|rs|inr|₹)|collect request|'
    r'is requesting|requesting (?:money|payment)|payment request',
  );
  static final _future = _re(
    r'will be (?:auto[\s-]?)?(?:debited|deducted|charged|processed)|'
    r'(?:to|shall|would) be debited|\bis due\b|\bdue (?:on|by|date)\b|'
    r'\breminder\b|scheduled (?:for|on)|upcoming (?:payment|debit|mandate)|'
    r'min(?:imum)?\.? (?:amt|amount) due|total (?:amt|amount) due',
  );

  /// Card statements and bill reminders. They print the dues and often say
  /// "ignore if already paid", which looks like a payment but isn't one.
  static final _statement = _re(
    r'\b(?:statement|stmt)\b.*\b(?:due|outstanding|payable)\b|'
    r'\b(?:total|tot\.?)\s*(?:amt\.?|amount)?\s*(?:due|payable)\b|'
    r'\bmin(?:imum)?\.?\s*(?:amt\.?|amount)?\s*due\b|'
    r'\bif (?:already |you have already )?paid\b|ignore if (?:already )?paid',
  );

  /// Account and card notices that mention an amount but move no money.
  static final _notice = _re(
    r'(?:credit |card |cash )?limit (?:has been |is |was )?(?:increased|enhanced|revised|changed|reduced)|'
    r'card (?:has been |is |was )?(?:blocked|hotlisted|activated|dispatched|delivered|renewed)|'
    r'mandate (?:has been |is |was )?(?:registered|created|set ?up|modified|revoked|successfully)|'
    r'\bautopay (?:has been |is )?(?:set ?up|registered|enabled|activated)\b|'
    r'\bemi conversion (?:request|is available)\b',
  );

  /// Why a message is not a completed transaction, or null if it may be one.
  static String? ignoreReason(String text) {
    if (_otp.hasMatch(text)) return 'otp';
    if (_statement.hasMatch(text)) return 'statement';
    if (_notice.hasMatch(text)) return 'notice';
    if (_promo.hasMatch(text)) return 'promotional';
    if (_failed.hasMatch(text)) return 'failed';
    if (_collectRequest.hasMatch(text)) return 'collect-request';
    if (_future.hasMatch(text)) return 'future-debit';
    return null;
  }

  // ---- direction -------------------------------------------------------

  static final _debitWords = _re(
    r'\b(?:debited|spent|sent|paid|withdrawn|withdrawal|purchased?|charged|'
    r'deducted|transferred to|txn of|dr\.?)\b',
  );
  static final _creditWords = _re(
    r'\b(?:credited|received|deposited|refund(?:ed)?|reversed|reversal|'
    r'added to|cr\.?)\b',
  );

  /// The earliest debit/credit verb decides; null when there is none
  /// (balance enquiries and other informational SMS).
  static TxDirection? direction(String text) {
    final d = _debitWords.firstMatch(text)?.start;
    final c = _creditWords.firstMatch(text)?.start;
    if (d == null && c == null) return null;
    if (d == null) return TxDirection.credit;
    if (c == null) return TxDirection.debit;
    return d < c ? TxDirection.debit : TxDirection.credit;
  }

  // ---- amounts -----------------------------------------------------------

  static const _num = r'(\d[\d,]*(?:\.\d{1,2})?)';
  static final _currencyAmount = _re(r'(?:rs\.?|inr|₹)\s*:?\s*' + _num);
  static final _verbAmount = _re(
    r'\b(?:debited|credited|spent|paid|sent|received|withdrawn)\s+'
    r'(?:by|for|with|of)?\s*(\d[\d,]*(?:\.\d{1,2})?)',
  );
  static final _balanceContext = _re(
    r'(?:\bavl|\bavail|available|\bbal\b|balance|\blmt\b|limit)\W{0,4}'
    r'(?:\w+\W{0,3}){0,2}$',
  );

  /// The transaction amount: the first currency amount that isn't a
  /// balance or limit, else a number right after a debit/credit verb.
  static Money? amount(String text) {
    for (final m in _currencyAmount.allMatches(text)) {
      final before = text.substring(m.start < 25 ? 0 : m.start - 25, m.start);
      if (_balanceContext.hasMatch(before)) continue;
      final money = Money.tryParse(m.group(1)!, allowGrouping: true);
      if (money != null) return money;
    }
    final v = _verbAmount.firstMatch(text);
    if (v != null) return Money.tryParse(v.group(1)!, allowGrouping: true);
    return null;
  }

  static final _availableBalance = _re(
    r'(?:avl\.?|avail(?:able)?\.?|available)\s*(?:bal(?:ance)?|lmt|limit|'
    r'credit limit|cr\.? lmt)\.?\s*(?:is|of|:)?\s*(?:rs\.?|inr|₹)?\s*:?\s*'
    r'(\d[\d,]*(?:\.\d{1,2})?)',
  );
  static final _balanceIs = _re(r'\bbal(?:ance)?\s*(?:is|:)?\s*(?:rs\.?|inr|₹)\s*:?\s*' + _num);

  static Money? availableBalance(String text) {
    final m = _availableBalance.firstMatch(text) ?? _balanceIs.firstMatch(text);
    return m == null ? null : Money.tryParse(m.group(1)!, allowGrouping: true);
  }

  // ---- account digits ------------------------------------------------------

  static final _masked = RegExp(r'(?<![A-Za-z0-9])[xX*]+(\d{3,6})\b');
  static final _plainAccount = _re(
    r'(?<!loan )\b(?:a/?c|acct|account|card)(?:\s*no\.?)?\s*'
    r'(?:ending(?:\s*(?:with|in))?)?\s*[:\-]?\s*(\d{4,})\b',
  );
  static final _cardMention = _re(r'\bcard\b');

  static String _last4(String digits) =>
      digits.length <= 4 ? digits : digits.substring(digits.length - 4);

  /// All masked numbers (`XX1234`, `*1234`) with their positions.
  static List<({int start, String digits})> maskedNumbers(String text) => [
    for (final m in _masked.allMatches(text)) (start: m.start, digits: _last4(m.group(1)!)),
  ];

  /// The user's account/card digits: first masked number, else an
  /// unmasked number after "a/c", "card"…
  static String? lastFour(String text, {Set<String> exclude = const {}}) {
    for (final m in maskedNumbers(text)) {
      if (!exclude.contains(m.digits)) return m.digits;
    }
    final p = _plainAccount.firstMatch(text);
    return p == null ? null : _last4(p.group(1)!);
  }

  /// Digits of a card mentioned within ~30 characters after the word "card".
  static String? cardDigits(String text) {
    for (final c in _cardMention.allMatches(text)) {
      final window = text.substring(c.end, c.end + 30 > text.length ? text.length : c.end + 30);
      final m = RegExp(r'(?:[xX*]+|ending\s*(?:with|in)?\s*)(\d{3,4})\b').firstMatch(window);
      if (m != null) return m.group(1);
    }
    return null;
  }

  // ---- reference -----------------------------------------------------------

  static final _reference = _re(
    r'\b(?:upi\s*(?:ref(?:erence)?\.?\s*(?:no\.?|number)?|txn\.?\s*(?:id|no\.?)|'
    r'transaction\s*id)|ref(?:erence)?\.?\s*(?:no\.?|number|id)?|utr(?:\s*no\.?)?|'
    r'rrn|txn\s*(?:id|no\.?)|transaction\s*id|upi)\s*[:#.\-]?\s*([A-Za-z0-9]{6,})',
  );

  /// Bank reference / UPI RRN. Must contain at least four digits, so words
  /// such as "UPI-Autopay" are skipped.
  static String? reference(String text) {
    for (final m in _reference.allMatches(text)) {
      final ref = m.group(1)!;
      if (RegExp(r'\d').allMatches(ref).length >= 4) return ref;
    }
    return null;
  }

  // ---- date ----------------------------------------------------------------

  static final _iso = RegExp(r'\b(\d{4})-(\d{2})-(\d{2})\b');
  static final _dmy = RegExp(r'\b(\d{1,2})[-/.](\d{1,2})[-/.](\d{2,4})\b');
  static final _dMonY = _re(
    r'\b(\d{1,2})[-\s]?(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)'
    r'[a-z]*[-\s,]?\s?(\d{2,4})\b',
  );
  static const _months = [
    'jan',
    'feb',
    'mar',
    'apr',
    'may',
    'jun',
    'jul',
    'aug',
    'sep',
    'oct',
    'nov',
    'dec',
  ];

  /// The first date written in the message as `YYYY-MM-DD`, if it is
  /// within a year of [receivedAt]; else [receivedAt]'s date.
  static String transactionDate(String text, DateTime receivedAt) {
    final candidates = <({int start, DateTime date})>[];
    void add(int start, int y, int m, int d) {
      if (y < 100) y += 2000;
      if (m < 1 || m > 12 || d < 1 || d > 31) return;
      final date = DateTime(y, m, d);
      if (date.month != m) return; // 31 Feb etc.
      if (date.difference(receivedAt).inDays.abs() > 366) return;
      candidates.add((start: start, date: date));
    }

    for (final m in _iso.allMatches(text)) {
      add(m.start, int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!));
    }
    for (final m in _dmy.allMatches(text)) {
      add(m.start, int.parse(m.group(3)!), int.parse(m.group(2)!), int.parse(m.group(1)!));
    }
    for (final m in _dMonY.allMatches(text)) {
      add(
        m.start,
        int.parse(m.group(3)!),
        _months.indexOf(m.group(2)!.toLowerCase()) + 1,
        int.parse(m.group(1)!),
      );
    }
    if (candidates.isEmpty) return formatApiDate(receivedAt);
    candidates.sort((a, b) => a.start.compareTo(b.start));
    return formatApiDate(candidates.first.date);
  }

  // ---- payment method and type hints ---------------------------------------

  static final _atm = _re(r'\batm\b|cash withdrawal|cash wdl|\bwithdrawn\b');
  static final _autopay = _re(
    r'auto[\s-]?pay|auto[\s-]?debit|e-?mandate|\bmandate\b|\bnach\b|\becs\b|'
    r'standing instruction|\bemi\b',
  );
  static final _upi = _re(r'\bupi\b|\bvpa\b|@[a-z]{2,}\b|^\s*sent\s+(?:rs|inr|₹)');
  static final _card = _re(r'\bcard\b|\bpos\b|\be-?com\b');
  static final _neft = _re(r'\bneft\b|\bimps\b|\brtgs\b');
  static final _netbanking = _re(r'net\s?banking|\binb\b');
  static final _wallet = _re(r'\bwallet\b');

  static final _cardBill = _re(r'credit\s*card|\bcc\b');
  static final _billWords = _re(r'\bpayment\b|\btowards\b|\bbill\b|\bdues\b');
  static final _refund = _re(r'\brefund(?:ed)?\b|\breversal\b|\breversed\b');
  static final _investment = _re(r'\bsip\b|mutual fund|\bmf\b|\bnps\b|\bppf\b|zerodha|groww');
  static final _salary = _re(r'\bsalary\b|\bsal\b');

  static bool isCardBillPayment(String text) =>
      _cardBill.hasMatch(text) && _billWords.hasMatch(text) && !_spentOnCard(text);

  /// A purchase made *with* a card ("spent … at AMAZON"), not a bill payment.
  static bool _spentOnCard(String text) => _re(r'\bspent\b|\bat\s+[A-Za-z]').hasMatch(text);

  static TxType typeHint(String text, TxDirection direction) {
    if (isCardBillPayment(text)) return TxType.cardPayment;
    if (direction == TxDirection.debit) {
      if (_atm.hasMatch(text)) return TxType.atmWithdrawal;
      if (_investment.hasMatch(text)) return TxType.investment;
      return TxType.expense;
    }
    if (_refund.hasMatch(text)) return TxType.refund;
    if (_salary.hasMatch(text)) return TxType.income;
    return TxType.income;
  }

  static PaymentMethod paymentMethod(String text, TxType type) {
    if (type == TxType.atmWithdrawal) return PaymentMethod.atm;
    if (_autopay.hasMatch(text)) return PaymentMethod.autopay;
    if (_upi.hasMatch(text)) return PaymentMethod.upi;
    if (type != TxType.cardPayment && _card.hasMatch(text)) {
      return PaymentMethod.card;
    }
    if (_neft.hasMatch(text)) return PaymentMethod.neftImpsRtgs;
    if (_netbanking.hasMatch(text)) return PaymentMethod.netbanking;
    if (_wallet.hasMatch(text)) return PaymentMethod.wallet;
    return PaymentMethod.other;
  }

  // ---- merchant / counterparty ---------------------------------------------

  static const _name = r"([A-Za-z0-9&'._@\-][A-Za-z0-9&'._@\- ]{1,59}?)";
  static const _stop =
      r'(?=\s+(?:on|dt|dated|ref|refno|upi|via|using|from|is|was|has|avl|'
      r'not|thru|through|towards|for|info)\b|\.\s|\.$|[,;:()]|\s*$)';

  static final _vpa = _re(r'\b([a-z0-9][a-z0-9.\-_]{1,}@[a-z][a-z0-9]{1,})\b');
  static final _at = _re(r'\bat\s+' + _name + _stop);
  static final _creditedSuffix = _re(r';\s*' + _name + r'\s+credited\b');
  static final _to = _re(
    r'\b(?:trf to|transfer(?:red)? to|paid to|sent to|to)\s+(?:vpa\s+)?' + _name + _stop,
  );
  static final _for = _re(r'\bfor\s+' + _name + _stop);
  static final _info = _re(r'\binfo\s*[:\-]?\s*' + _name + r'(?=\.|,|;|\s*$)');
  static final _from = _re(r'\bfrom\s+' + _name + _stop);
  static final _by = _re(r'\bby\s+' + _name + _stop);
  static final _order = _re(r'\b(?:for|from)\s+(?:your\s+)?' + _name + r'\s+order\b');

  static final _rejectName = _re(
    r'^(?:on|dt|date|dated|ref|upi|via|using|your|you|the|a|an|rs|inr|loan|'
    r'imps|neft|rtgs|atm|dispute|call|sms|help|customer|info|details|'
    r'payment|bank|mobile|date|https?|www)\b|\b(?:a/?c|acct|account|card)\b|'
    r'^[x*]*\d[\d\s]*$|'
    // Helpline numbers ("919951860002 Axis Bank") and links are never merchants.
    r'^\+?\d{6,}|https?:|www\.|\.com\b|'
    r'\b(?:axis|hdfc|icici|kotak|sbi|idfc|yes|indusind|federal|canara|union) bank\b',
  );

  /// Links and the "Not you? Call/SMS ..." tail banks append; they hold numbers and words that look like payees.
  static final _trailer = _re(
    r'\b(?:not you|not done by you|if not (?:done )?by you|if not you|if not initiated by you|'
    r'sms block|to block|block (?:upi|card)|report (?:fraud|it)|to report|call (?:us )?(?:on|at)?\s*[\d+]|'
    r'dial \d|for (?:any )?(?:queries|dispute|help)|helpline|customer care)\b.*$',
  );
  static final _link = _re(r'(?:https?://|www\.)\S*|\b[a-z0-9.-]+\.(?:com|in|co)/\S*');

  /// The SMS without links and the fraud-reporting tail.
  static String withoutTrailers(String text) =>
      text.replaceAll(_link, ' ').replaceFirst(_trailer, '').replaceAll(RegExp(r'\s+'), ' ').trim();

  /// "UPI/P2M/629812345678/SWIGGY LIMITED/..." → "SWIGGY LIMITED" (Axis, ICICI and others).
  static final _upiPath = _re(
    r'\bupi/[a-z0-9]+/\d{6,}/([^/]+?)(?=/|\s+(?:on|ref|upi)\b|\.\s|\s*$)',
  );

  /// A merchant captured by a bank-specific layout, rejected if it is a number, link or bank name.
  static String? cleanMerchant(String? raw) => _clean(raw);

  static String? _clean(String? raw) {
    if (raw == null) return null;
    var s = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    s = s.replaceFirst(RegExp(r'^vpa\s+', caseSensitive: false), '');
    s = s.replaceAll(RegExp(r'[.\-\s]+$'), '');
    if (s.length < 2 || _rejectName.hasMatch(s)) return null;
    return s.length > 60 ? s.substring(0, 60) : s;
  }

  static String? _firstName(RegExp re, String text) {
    for (final m in re.allMatches(text)) {
      final n = _clean(m.group(1));
      if (n != null) return n;
    }
    return null;
  }

  /// Merchant for debits, payer for credits.
  static String? merchant(String fullText, TxDirection direction) {
    final text = withoutTrailers(fullText);
    final upi = _firstName(_upiPath, text);
    if (upi != null) return upi;
    final vpa = _vpa.firstMatch(text)?.group(1);
    if (direction == TxDirection.debit) {
      return vpa ??
          _firstName(_at, text) ??
          _firstName(_creditedSuffix, text) ??
          _firstName(_to, text) ??
          _firstName(_for, text) ??
          _firstName(_info, text);
    }
    return _firstName(_order, text) ??
        vpa ??
        _firstName(_from, text) ??
        _firstName(_by, text) ??
        _firstName(_info, text);
  }
}
