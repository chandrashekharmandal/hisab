package com.hisab.recurring;

import com.fasterxml.jackson.annotation.JsonFormat;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.UUID;

public final class RecurringDtos {

    private RecurringDtos() {
    }

    public record CreateRecurringRequest(
            @NotBlank @Size(max = 100) String name,
            @NotNull RecurringKind kind,
            @NotNull @Positive @Digits(integer = 12, fraction = 2) BigDecimal amount,
            @NotNull Frequency frequency,
            @NotNull LocalDate nextDueDate,
            UUID accountId,
            UUID categoryId,
            LocalDate endDate,
            @Positive Integer totalInstalments) {
    }

    public record UpdateRecurringRequest(
            @Size(min = 1, max = 100) @Pattern(regexp = ".*\\S.*", message = "must not be blank") String name,
            RecurringKind kind,
            @Positive @Digits(integer = 12, fraction = 2) BigDecimal amount,
            Frequency frequency,
            LocalDate nextDueDate,
            UUID accountId,
            UUID categoryId,
            LocalDate endDate,
            @Positive Integer totalInstalments,
            Boolean isActive) {
    }

    public record RecurringResponse(
            UUID id,
            String name,
            RecurringKind kind,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal amount,
            Frequency frequency,
            LocalDate nextDueDate,
            UUID accountId,
            UUID categoryId,
            LocalDate endDate,
            Integer totalInstalments,
            int paidInstalments,
            Integer remainingInstalments,
            boolean isActive) {

        static RecurringResponse from(RecurringPayment r) {
            return new RecurringResponse(r.getId(), r.getName(), r.getKind(), r.getAmount(), r.getFrequency(),
                    r.getNextDueDate(), r.getAccountId(), r.getCategoryId(), r.getEndDate(), r.getTotalInstalments(),
                    r.getPaidInstalments(), r.remainingInstalments(), r.isActive());
        }
    }

    public record Suggestion(
            String merchantName,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal amount,
            Frequency frequency,
            int occurrences,
            LocalDate lastDate,
            UUID categoryId) {
    }
}
