package dev.hisab.hisab.sms

/**
 * Decides whether an incoming SMS is worth keeping. Only messages that pass
 * all three checks are written to the queue; everything else is dropped in
 * memory. Parsing happens later in Dart (lib/features/ingestion/sms/).
 *
 * Keep [BANK_CODES] in sync with `SmsSenders.allBankCodes` in Dart.
 */
object SmsFilter {
    val BANK_CODES: Set<String> = setOf(
        // HDFC
        "HDFCBK", "HDFCBN", "HDFCCC", "HDFCCD",
        // SBI
        "SBIUPI", "SBIINB", "SBIPSG", "SBMSMS", "CBSSBI", "ATMSBI", "SBIBNK", "SBISMS",
        // ICICI
        "ICICIB", "ICICIT", "ICICIO",
        // Axis
        "AXISBK", "AXISMR", "AXISCC", "AXISBN",
        // Kotak
        "KOTAKB", "KOTAKM", "KMBANK",
        // Others (generic parser)
        "IDFCFB", "YESBNK", "INDUSB", "PNBSMS", "BOBTXN", "BOBSMS", "CANBNK", "UNIONB",
        "FEDBNK", "AUBANK", "SCBANK", "CITIBK", "HSBCIN", "IDBIBK", "IOBCHN", "BOIIND",
        "CENTBK", "PAYTMB", "AIRBNK", "SBICRD", "SBMCRD", "AMEXIN", "ONECRD",
    )

    private val AMOUNT = Regex("""(?i)(?:rs\.?|inr|₹)\s*:?\s*\d|\b(?:debited|credited)\s+(?:by|for|with)?\s*\d""")
    private val TRANSACTION_WORDS = Regex(
        """(?i)\b(?:debited|credited|spent|sent|paid|withdrawn|received|deposited|refund(?:ed)?|purchase|charged|deducted|txn)\b"""
    )
    private val OTP = Regex("""(?i)\botp\b|one[\s-]?time[\s-]?pass(?:word|code)|verification code|security code|\bpasscode\b""")

    /** `VM-HDFCBK-S` → `HDFCBK`. */
    fun normalizeSender(sender: String): String {
        val parts = sender.trim().uppercase().split('-')
        return if (parts.size >= 2 && parts[0].length == 2) parts[1] else parts[0]
    }

    fun isBankSender(sender: String?): Boolean =
        sender != null && normalizeSender(sender) in BANK_CODES

    /** Has an amount and a debit/credit word, and is not an OTP. */
    fun looksFinancial(body: String): Boolean =
        AMOUNT.containsMatchIn(body) &&
            TRANSACTION_WORDS.containsMatchIn(body) &&
            !OTP.containsMatchIn(body)

    private val ORDER_WORDS = Regex(
        """(?i)\b(?:order|booking|booked|ride|trip|fare|placed|confirmed|payment|paid|charged|total|ticket|emi)\b"""
    )

    /** Order / ride / booking notifications from shopping, food and travel apps. */
    fun looksLikeOrder(body: String): Boolean =
        AMOUNT.containsMatchIn(body) && ORDER_WORDS.containsMatchIn(body) && !OTP.containsMatchIn(body)

    private val STATEMENT = Regex("""(?i)\b(?:statement|stmt)\b[\s\S]*\b(?:due|outstanding|payable)\b""")

    /** A credit card statement ("statement generated … total amount due Rs …"). */
    fun looksLikeStatement(body: String): Boolean =
        AMOUNT.containsMatchIn(body) && STATEMENT.containsMatchIn(body) && !OTP.containsMatchIn(body)

    fun accept(sender: String?, body: String?): Boolean =
        body != null && isBankSender(sender) && (looksFinancial(body) || looksLikeStatement(body))
}
