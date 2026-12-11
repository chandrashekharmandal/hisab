package com.hisab.transaction;

import com.hisab.merchant.MerchantText;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.ZoneId;
import java.util.HexFormat;

/**
 * Locates possible duplicates (same account, amount, direction, local day and merchant). It is never a unique key:
 * two identical purchases on one day are both real.
 */
final class Fingerprints {

    private Fingerprints() {
    }

    static String of(Transaction t, ZoneId zone) {
        String material = String.join("|",
                t.getAccountId().toString(),
                t.getAmount().setScale(2).toPlainString(),
                t.getDirection().name(),
                t.getTransactionAt().atZone(zone).toLocalDate().toString(),
                MerchantText.normalize(t.getMerchantName()));
        try {
            byte[] hash = MessageDigest.getInstance("SHA-256").digest(material.getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(hash);
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }
}
