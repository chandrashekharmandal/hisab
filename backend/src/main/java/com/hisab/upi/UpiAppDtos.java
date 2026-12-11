package com.hisab.upi;

import com.fasterxml.jackson.annotation.JsonFormat;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

public final class UpiAppDtos {

    /** A VPA such as {@code name@okhdfcbank}; matched case-insensitively and stored lower-case. */
    static final String UPI_ID = "(?i)[a-z0-9._-]{2,64}@[a-z0-9]{2,32}";

    private UpiAppDtos() {
    }

    /** {@code displayName} defaults to the provider's name. */
    public record CreateUpiAppRequest(
            UUID id,
            @NotNull UpiProvider provider,
            @Size(max = 60) String displayName,
            @Pattern(regexp = UPI_ID, message = "must look like name@bank") String upiId,
            UUID linkedAccountId) {
    }

    /**
     * Omitted fields are unchanged. An empty {@code upiId} or {@code linkedAccountId} clears it; an empty
     * {@code displayName} resets it to the provider's name.
     */
    public record UpdateUpiAppRequest(
            UpiProvider provider,
            @Size(max = 60) String displayName,
            @Pattern(regexp = UPI_ID + "|", message = "must look like name@bank, or empty to clear") String upiId,
            @Pattern(regexp = "[0-9a-fA-F-]{36}|", message = "must be an account id, or empty to clear")
            String linkedAccountId) {
    }

    public record LinkedAccountRef(UUID id, String name, String institution, String lastFour) {
    }

    /** {@code spentThisMonth}: EXPENSE debits tagged with this app in the user's current calendar month. */
    public record UpiAppResponse(
            UUID id,
            UpiProvider provider,
            String displayName,
            String upiId,
            LinkedAccountRef linkedAccount,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal spentThisMonth,
            long transactionsThisMonth,
            Instant createdAt) {
    }
}
