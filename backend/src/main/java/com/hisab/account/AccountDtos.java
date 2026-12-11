package com.hisab.account;

import com.fasterxml.jackson.annotation.JsonFormat;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

public final class AccountDtos {

    private AccountDtos() {
    }

    public record CreateAccountRequest(
            UUID id,
            @NotBlank @Size(max = 100) String accountName,
            @Size(max = 100) String institution,
            @NotNull AccountType accountType,
            @Pattern(regexp = "\\d{4}", message = "must be exactly 4 digits") String lastFour,
            @Pattern(regexp = "[A-Z]{3}", message = "must be a 3-letter ISO currency code") String currency,
            @Digits(integer = 12, fraction = 2) BigDecimal openingBalance,
            LocalDate openingBalanceDate) {
    }

    public record UpdateAccountRequest(
            @Size(min = 1, max = 100) @Pattern(regexp = ".*\\S.*", message = "must not be blank") String accountName,
            @Size(max = 100) String institution,
            @Pattern(regexp = "\\d{4}|", message = "must be exactly 4 digits, or empty to clear") String lastFour,
            @Digits(integer = 12, fraction = 2) BigDecimal openingBalance,
            LocalDate openingBalanceDate,
            Boolean isActive) {
    }

    public record CreditCardDetailsRequest(
            @Size(max = 30) String cardNetwork,
            @DecimalMin("0") @Digits(integer = 12, fraction = 2) BigDecimal creditLimit,
            @Min(1) @Max(31) Short statementDay,
            @Min(1) @Max(31) Short paymentDueDay,
            @DecimalMin("0") @Digits(integer = 12, fraction = 2) BigDecimal annualFee) {
    }

    public record CreditCardDetailsResponse(
            String cardNetwork,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal creditLimit,
            Short statementDay,
            Short paymentDueDay,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal annualFee) {

        static CreditCardDetailsResponse from(CreditCardDetails card) {
            return card == null ? null : new CreditCardDetailsResponse(card.getCardNetwork(), card.getCreditLimit(),
                    card.getStatementDay(), card.getPaymentDueDay(), card.getAnnualFee());
        }
    }

    public record AccountResponse(
            UUID id,
            String accountName,
            String institution,
            AccountType accountType,
            String lastFour,
            String currency,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal openingBalance,
            LocalDate openingBalanceDate,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal currentBalance,
            boolean isActive,
            CreditCardDetailsResponse creditCard,
            Instant createdAt) {

        static AccountResponse from(FinancialAccount account, CreditCardDetails card, BigDecimal currentBalance) {
            return new AccountResponse(account.getId(), account.getAccountName(), account.getInstitution(),
                    account.getAccountType(), account.getLastFour(), account.getCurrency(),
                    account.getOpeningBalance(), account.getOpeningBalanceDate(), currentBalance, account.isActive(),
                    CreditCardDetailsResponse.from(card), account.getCreatedAt());
        }
    }

    public record CreditCardSummary(
            UUID accountId,
            String accountName,
            String institution,
            String lastFour,
            String cardNetwork,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal creditLimit,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal outstanding,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal availableCredit,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal utilizationPercent,
            Short statementDay,
            Short paymentDueDay,
            LocalDate lastStatementDate,
            LocalDate nextStatementDate,
            LocalDate nextDueDate,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal currentCycleSpend) {
    }
}
