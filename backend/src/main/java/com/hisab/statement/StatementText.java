package com.hisab.statement;

import com.hisab.transaction.Direction;
import com.hisab.transaction.PaymentMethod;
import com.hisab.transaction.TransactionType;
import java.util.Locale;
import java.util.Set;

/** Best-effort interpretation of bank statement narrations such as "UPI/629812345678/SWIGGY/swiggy@icici/Pay". */
final class StatementText {

    private static final Set<String> NOISE = Set.of("UPI", "IMPS", "NEFT", "RTGS", "POS", "ECOM", "ATW", "NWD",
            "ACH", "NACH", "MB", "IB", "BIL", "ONL", "CR", "DR", "TO", "FROM", "TRANSFER", "PAYMENT", "P2A", "P2M",
            "SENT", "RECEIVED", "PAY", "TXN", "REF", "INB", "VPS", "VIN", "MMT", "BY", "AND", "THE");

    private StatementText() {
    }

    static String merchant(String description) {
        if (description == null || description.isBlank()) {
            return null;
        }
        for (String token : description.split("[/|:*\\\\-]+")) {
            String t = token.strip();
            if (t.length() < 3 || t.contains("@") || !t.matches(".*[A-Za-z].*") || t.matches("[A-Za-z]{0,4}\\d{4,}.*")
                    || NOISE.contains(t.toUpperCase(Locale.ROOT))) {
                continue;
            }
            return t.length() > 100 ? t.substring(0, 100) : t;
        }
        String trimmed = description.strip();
        return trimmed.length() > 100 ? trimmed.substring(0, 100) : trimmed;
    }

    static PaymentMethod paymentMethod(String description) {
        String d = description == null ? "" : description.toUpperCase(Locale.ROOT);
        if (d.contains("UPI")) {
            return PaymentMethod.UPI;
        }
        if (d.contains("NEFT") || d.contains("IMPS") || d.contains("RTGS")) {
            return PaymentMethod.NEFT_IMPS_RTGS;
        }
        if (d.contains("ATM") || d.startsWith("NWD") || d.startsWith("ATW")) {
            return PaymentMethod.ATM;
        }
        if (d.contains("NACH") || d.contains("ACH") || d.contains("AUTOPAY") || d.contains("SI-")) {
            return PaymentMethod.AUTOPAY;
        }
        if (d.startsWith("POS") || d.contains("ECOM")) {
            return PaymentMethod.CARD;
        }
        return PaymentMethod.OTHER;
    }

    static TransactionType transactionType(Direction direction, PaymentMethod method) {
        if (direction == Direction.CREDIT) {
            return TransactionType.INCOME;
        }
        return method == PaymentMethod.ATM ? TransactionType.ATM_WITHDRAWAL : TransactionType.EXPENSE;
    }
}
