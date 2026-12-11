package com.hisab.transaction;

import com.hisab.merchant.MerchantText;
import java.time.Duration;
import java.util.Optional;
import java.util.UUID;
import org.springframework.stereotype.Component;

/**
 * Level 3 of duplicate detection: same account, amount and direction within a day, a similar merchant, and no
 * conflicting references. Only flags; never deletes, because two identical purchases on one day are both real.
 */
@Component
class DuplicateDetector {

    private static final Duration WINDOW = Duration.ofDays(1);

    private final TransactionRepository transactions;

    DuplicateDetector(TransactionRepository transactions) {
        this.transactions = transactions;
    }

    Optional<UUID> findPossibleDuplicate(Transaction t) {
        return transactions.findSimilar(t.getUserId(), t.getAccountId(), t.getAmount(), t.getDirection(),
                        t.getTransactionAt().minus(WINDOW), t.getTransactionAt().plus(WINDOW), t.getId())
                .stream()
                .filter(other -> !conflictingReferences(t, other))
                .filter(other -> similarMerchant(t.getMerchantName(), other.getMerchantName()))
                .map(Transaction::getId)
                .findFirst();
    }

    private static boolean conflictingReferences(Transaction a, Transaction b) {
        return a.getExternalTransactionId() != null && b.getExternalTransactionId() != null
                && !a.getExternalTransactionId().equals(b.getExternalTransactionId());
    }

    static boolean similarMerchant(String a, String b) {
        String x = MerchantText.normalize(a);
        String y = MerchantText.normalize(b);
        return x.isEmpty() || y.isEmpty() || x.contains(y) || y.contains(x);
    }
}
