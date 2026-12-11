package com.hisab.transaction;

import java.time.LocalDate;
import java.util.UUID;

/** List filters. Dates are inclusive calendar days in the user's timezone. */
public record TransactionQuery(
        LocalDate from,
        LocalDate to,
        UUID accountId,
        UUID upiAppId,
        UUID merchantId,
        UUID categoryId,
        TransactionType type,
        Direction direction,
        String merchant,
        String q,
        Boolean pending,
        Boolean excluded,
        Boolean possibleDuplicate,
        String sort,
        int page,
        int size) {
}
