package com.hisab.budget;

import com.fasterxml.jackson.annotation.JsonFormat;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import java.math.BigDecimal;
import java.time.YearMonth;
import java.util.UUID;

public final class BudgetDtos {

    private BudgetDtos() {
    }

    public enum BudgetStatus {
        OK,
        WARN,
        OVER
    }

    public record CreateBudgetRequest(
            @NotNull UUID categoryId,
            @NotNull YearMonth month,
            @NotNull @Positive @Digits(integer = 12, fraction = 2) BigDecimal amount) {
    }

    public record UpdateBudgetRequest(@NotNull @Positive @Digits(integer = 12, fraction = 2) BigDecimal amount) {
    }

    public record CopyBudgetsRequest(@NotNull YearMonth fromMonth, @NotNull YearMonth toMonth) {
    }

    public record BudgetResponse(
            UUID id,
            UUID categoryId,
            String categoryName,
            YearMonth month,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal amount,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal spent,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal remaining,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal percentUsed,
            BudgetStatus status) {
    }
}
