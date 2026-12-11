package com.hisab.account;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/** Money movements on an account, provided by the transaction module (which depends on accounts, not vice versa). */
public interface AccountActivity {

    record Flows(BigDecimal debits, BigDecimal credits) {
    }

    /** Sum of debits and credits at or after {@code since} (all time when null), pending and excluded included. */
    Flows flows(UUID accountId, Instant since);

    /** EXPENSE minus REFUND at or after {@code since}, excluded transactions left out. */
    BigDecimal netSpend(UUID accountId, Instant since);
}
