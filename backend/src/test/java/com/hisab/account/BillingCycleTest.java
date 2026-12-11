package com.hisab.account;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.LocalDate;
import org.junit.jupiter.api.Test;

class BillingCycleTest {

    @Test
    void dueDateFollowsTheStatement() {
        BillingCycle cycle = BillingCycle.of(18, 7, LocalDate.parse("2026-11-08"));
        assertThat(cycle.lastStatementDate()).isEqualTo("2026-10-18");
        assertThat(cycle.nextStatementDate()).isEqualTo("2026-11-18");
        assertThat(cycle.nextDueDate()).isEqualTo("2026-12-07");
    }

    @Test
    void dueBeforeTodayMovesToNextCycle() {
        BillingCycle cycle = BillingCycle.of(5, 25, LocalDate.parse("2026-11-10"));
        assertThat(cycle.lastStatementDate()).isEqualTo("2026-11-05");
        assertThat(cycle.nextDueDate()).isEqualTo("2026-11-25");
        assertThat(BillingCycle.of(5, 25, LocalDate.parse("2026-11-26")).nextDueDate()).isEqualTo("2026-12-25");
    }

    @Test
    void day31ClampsToMonthEnd() {
        BillingCycle feb = BillingCycle.of(31, 20, LocalDate.parse("2027-02-28"));
        assertThat(feb.lastStatementDate()).isEqualTo("2027-02-28");
        assertThat(feb.nextStatementDate()).isEqualTo("2027-03-31");
        assertThat(BillingCycle.of(31, null, LocalDate.parse("2027-02-27")).lastStatementDate())
                .isEqualTo("2027-01-31");
    }

    @Test
    void statementDayTodayIsTheLastStatement() {
        assertThat(BillingCycle.of(8, null, LocalDate.parse("2026-11-08")).lastStatementDate())
                .isEqualTo("2026-11-08");
    }

    @Test
    void crossesYearEnd() {
        BillingCycle cycle = BillingCycle.of(20, 10, LocalDate.parse("2026-12-25"));
        assertThat(cycle.nextStatementDate()).isEqualTo("2027-01-20");
        assertThat(cycle.nextDueDate()).isEqualTo("2027-01-10");
    }
}
