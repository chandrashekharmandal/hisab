package com.hisab.account;

import java.time.LocalDate;
import java.time.YearMonth;

/** Statement and due dates. Day 31 (or 29/30) falls back to the last day of shorter months. */
public record BillingCycle(LocalDate lastStatementDate, LocalDate nextStatementDate, LocalDate nextDueDate) {

    public static BillingCycle of(int statementDay, Integer paymentDueDay, LocalDate today) {
        LocalDate thisMonth = onDay(YearMonth.from(today), statementDay);
        LocalDate last = thisMonth.isAfter(today)
                ? onDay(YearMonth.from(today).minusMonths(1), statementDay)
                : thisMonth;
        LocalDate next = onDay(YearMonth.from(last).plusMonths(1), statementDay);
        LocalDate due = null;
        if (paymentDueDay != null) {
            LocalDate dueForLast = dueAfter(last, paymentDueDay);
            due = dueForLast.isBefore(today) ? dueAfter(next, paymentDueDay) : dueForLast;
        }
        return new BillingCycle(last, next, due);
    }

    static LocalDate dueAfter(LocalDate statementDate, int dueDay) {
        LocalDate candidate = onDay(YearMonth.from(statementDate), dueDay);
        return candidate.isAfter(statementDate) ? candidate : onDay(YearMonth.from(statementDate).plusMonths(1), dueDay);
    }

    private static LocalDate onDay(YearMonth month, int day) {
        return month.atDay(Math.min(day, month.lengthOfMonth()));
    }
}
