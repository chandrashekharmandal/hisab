package com.hisab.statement;

import com.hisab.transaction.Direction;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.UUID;

@Entity
@Table(name = "statement_import_rows")
public class StatementImportRow {

    @Id
    private UUID id;

    @Column(name = "import_id", nullable = false, updatable = false)
    private UUID importId;

    @Column(name = "row_number", nullable = false, updatable = false)
    private Integer rowNumber;

    @Column(name = "transaction_date", nullable = false, updatable = false)
    private LocalDate transactionDate;

    @Column(nullable = false, updatable = false, precision = 14, scale = 2)
    private BigDecimal amount;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, updatable = false)
    private Direction direction;

    @Column(updatable = false)
    private String description;

    @Column(updatable = false)
    private String reference;

    @Column(name = "running_balance", updatable = false, precision = 14, scale = 2)
    private BigDecimal runningBalance;

    @Column(name = "duplicate_of")
    private UUID duplicateOf;

    @Column(nullable = false)
    private boolean selected;

    protected StatementImportRow() {
    }

    StatementImportRow(UUID importId, int rowNumber, LocalDate transactionDate, BigDecimal amount,
                       Direction direction, String description, String reference, BigDecimal runningBalance,
                       UUID duplicateOf) {
        this.id = UUID.randomUUID();
        this.importId = importId;
        this.rowNumber = rowNumber;
        this.transactionDate = transactionDate;
        this.amount = amount;
        this.direction = direction;
        this.description = description;
        this.reference = reference;
        this.runningBalance = runningBalance;
        this.duplicateOf = duplicateOf;
        this.selected = duplicateOf == null;
    }

    public UUID getId() {
        return id;
    }

    public UUID getImportId() {
        return importId;
    }

    public int getRowNumber() {
        return rowNumber;
    }

    public LocalDate getTransactionDate() {
        return transactionDate;
    }

    public BigDecimal getAmount() {
        return amount;
    }

    public Direction getDirection() {
        return direction;
    }

    public String getDescription() {
        return description;
    }

    public String getReference() {
        return reference;
    }

    public BigDecimal getRunningBalance() {
        return runningBalance;
    }

    public UUID getDuplicateOf() {
        return duplicateOf;
    }

    public boolean isSelected() {
        return selected;
    }

    void setSelected(boolean selected) {
        this.selected = selected;
    }
}
