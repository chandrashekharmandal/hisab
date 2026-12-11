package com.hisab.transaction;

import com.fasterxml.jackson.annotation.JsonFormat;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;

public final class TransactionDtos {

    private TransactionDtos() {
    }

    public record CreateTransactionRequest(
            UUID id,
            @NotNull UUID accountId,
            @NotNull @Positive @Digits(integer = 12, fraction = 2) BigDecimal amount,
            @NotNull Direction direction,
            @NotNull TransactionType transactionType,
            PaymentMethod paymentMethod,
            UUID categoryId,
            @Size(max = 255) String merchantName,
            @Size(max = 2000) String description,
            @NotNull OffsetDateTime transactionAt,
            @Size(max = 255) String externalTransactionId,
            Boolean isPending,
            UUID upiAppId) {
    }

    /**
     * Omitted fields are unchanged. An empty string clears merchantName, description, externalTransactionId or
     * upiAppId. Changing paymentMethod away from UPI also clears upiAppId.
     */
    public record UpdateTransactionRequest(
            UUID accountId,
            @Positive @Digits(integer = 12, fraction = 2) BigDecimal amount,
            Direction direction,
            TransactionType transactionType,
            PaymentMethod paymentMethod,
            UUID categoryId,
            @Size(max = 255) String merchantName,
            @Size(max = 2000) String description,
            OffsetDateTime transactionAt,
            @Size(max = 255) String externalTransactionId,
            Boolean isPending,
            @Pattern(regexp = "[0-9a-fA-F-]{36}|", message = "must be a UPI app id, or empty to clear")
            String upiAppId) {
    }

    /** {@code categoryId: null} uncategorises the transaction. {@code rememberForMerchant} defaults to false. */
    public record CategorizeRequest(UUID categoryId, Boolean rememberForMerchant) {
    }

    public record ExcludeRequest(@NotNull Boolean excluded) {
    }

    public enum Keep {
        BOTH,
        THIS,
        OTHER
    }

    public record ResolveDuplicateRequest(@NotNull Keep keep) {
    }

    /** A transaction produced by SMS ingestion or a statement import rather than typed in by the user. */
    public record ImportedTransaction(
            UUID accountId,
            BigDecimal amount,
            Direction direction,
            TransactionType transactionType,
            PaymentMethod paymentMethod,
            String merchantName,
            String description,
            Instant transactionAt,
            String externalTransactionId,
            TransactionSource source,
            UUID ingestionEventId,
            UUID statementImportId) {
    }

    /** {@code duplicate} means the bank reference already existed; {@code transactionId} is then the existing one. */
    public record ImportOutcome(UUID transactionId, boolean duplicate, UUID possibleDuplicateOf) {
    }

    public record LinkRequest(@NotNull UUID otherTransactionId, @NotNull LinkType linkType) {
    }

    public record CategoryRef(UUID id, String name) {
    }

    public record LinkRef(UUID id, LinkType linkType, UUID otherTransactionId, String role) {
    }

    public record LinkResponse(UUID id, LinkType linkType, UUID fromTransactionId, UUID toTransactionId) {

        static LinkResponse from(TransactionLink link) {
            return new LinkResponse(link.getId(), link.getLinkType(), link.getFromTransactionId(),
                    link.getToTransactionId());
        }
    }

    public record TransactionResponse(
            UUID id,
            UUID accountId,
            String accountName,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal amount,
            String currency,
            Direction direction,
            TransactionType transactionType,
            PaymentMethod paymentMethod,
            UUID upiAppId,
            String upiAppName,
            String merchantName,
            UUID merchantId,
            CategoryRef category,
            String description,
            OffsetDateTime transactionAt,
            TransactionSource source,
            String externalTransactionId,
            boolean isPending,
            boolean isExcluded,
            UUID possibleDuplicateOf,
            List<LinkRef> links,
            Instant createdAt,
            Instant updatedAt) {
    }
}
