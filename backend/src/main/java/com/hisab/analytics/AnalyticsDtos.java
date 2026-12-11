package com.hisab.analytics;

import com.fasterxml.jackson.annotation.JsonFormat;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.YearMonth;
import java.util.UUID;

public final class AnalyticsDtos {

    private AnalyticsDtos() {
    }

    public record Summary(
            YearMonth month,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal totalIncome,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal totalExpenses,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal totalInvestments,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal cashWithdrawn,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal netSavings,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal savingsRate,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal creditCardOutstanding,
            long transactionCount) {
    }

    public record CategorySlice(
            UUID categoryId,
            String name,
            String color,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal amount,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal share) {
    }

    /** Spend at one merchant (app) within one category; {@code share} is of the month's merchant spend. */
    public record MerchantSlice(
            UUID merchantId,
            String name,
            UUID categoryId,
            String categoryName,
            String categoryColor,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal amount,
            long count,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal share) {
    }

    public record MonthTotals(
            YearMonth month,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal income,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal expenses,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal investments) {
    }

    public record DayFlow(
            LocalDate date,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal income,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal expenses) {
    }

    public record MonthSavings(
            YearMonth month,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal netSavings,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal savingsRate) {
    }

    public enum UpcomingKind {
        CARD_DUE,
        RECURRING
    }

    public record UpcomingPayment(
            UpcomingKind kind,
            String name,
            LocalDate dueDate,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal amount,
            UUID accountId,
            UUID recurringId) {
    }
}
