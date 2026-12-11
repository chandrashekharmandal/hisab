package com.hisab.statement;

import com.fasterxml.jackson.annotation.JsonFormat;
import com.fasterxml.jackson.annotation.JsonProperty;
import com.hisab.transaction.Direction;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

public final class StatementDtos {

    private StatementDtos() {
    }

    public record ImportResponse(
            UUID id,
            UUID accountId,
            String fileName,
            FileType fileType,
            String status,
            String detectedFormat,
            LocalDate periodStart,
            LocalDate periodEnd,
            int rowCount,
            int duplicateCount,
            int selectedCount,
            int importedCount,
            Instant createdAt) {
    }

    public record RowResponse(
            UUID id,
            int rowNumber,
            LocalDate transactionDate,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal amount,
            Direction direction,
            String description,
            String reference,
            @JsonFormat(shape = JsonFormat.Shape.STRING) BigDecimal runningBalance,
            UUID duplicateOf,
            boolean selected) {

        static RowResponse from(StatementImportRow row) {
            return new RowResponse(row.getId(), row.getRowNumber(), row.getTransactionDate(), row.getAmount(),
                    row.getDirection(), row.getDescription(), row.getReference(), row.getRunningBalance(),
                    row.getDuplicateOf(), row.isSelected());
        }
    }

    /** Serialised as {"import": ..., "rows": [...]} per the contract; "import" is a Java keyword. */
    public record PreviewResponse(@JsonProperty("import") ImportResponse importSummary, List<RowResponse> rows) {
    }

    public record RowSelection(@NotNull UUID rowId, @NotNull Boolean selected) {
    }
}
