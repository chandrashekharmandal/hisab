package com.hisab.recurring;

import java.time.LocalDate;

public enum Frequency {
    WEEKLY,
    MONTHLY,
    QUARTERLY,
    YEARLY;

    /** Month arithmetic clamps to month end: a payment due on the 31st moves to Feb 28/29, then stays on that day. */
    LocalDate next(LocalDate date) {
        return switch (this) {
            case WEEKLY -> date.plusWeeks(1);
            case MONTHLY -> date.plusMonths(1);
            case QUARTERLY -> date.plusMonths(3);
            case YEARLY -> date.plusYears(1);
        };
    }
}
