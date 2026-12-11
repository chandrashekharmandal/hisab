package com.hisab.transaction;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.PreUpdate;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

@Entity
@Table(name = "transactions")
public class Transaction {

    @Id
    private UUID id;

    @Column(name = "user_id", nullable = false, updatable = false)
    private UUID userId;

    @Column(name = "account_id", nullable = false)
    private UUID accountId;

    @Column(name = "category_id")
    private UUID categoryId;

    @Column(name = "merchant_id")
    private UUID merchantId;

    @Column(nullable = false, precision = 14, scale = 2)
    private BigDecimal amount;

    @Column(nullable = false, length = 3)
    @JdbcTypeCode(SqlTypes.CHAR)
    private String currency;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private Direction direction;

    @Enumerated(EnumType.STRING)
    @Column(name = "transaction_type", nullable = false)
    private TransactionType transactionType;

    @Enumerated(EnumType.STRING)
    @Column(name = "payment_method", nullable = false)
    private PaymentMethod paymentMethod;

    @Column(name = "merchant_name")
    private String merchantName;

    private String description;

    @Column(name = "transaction_at", nullable = false)
    private Instant transactionAt;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, updatable = false)
    private TransactionSource source;

    @Column(name = "external_transaction_id")
    private String externalTransactionId;

    @Column(length = 64)
    @JdbcTypeCode(SqlTypes.CHAR)
    private String fingerprint;

    @Column(name = "ingestion_event_id")
    private UUID ingestionEventId;

    @Column(name = "statement_import_id")
    private UUID statementImportId;

    @Column(name = "possible_duplicate_of")
    private UUID possibleDuplicateOf;

    @Column(name = "upi_app_id")
    private UUID upiAppId;

    @Column(name = "is_pending", nullable = false)
    private boolean pending;

    @Column(name = "is_excluded", nullable = false)
    private boolean excluded;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected Transaction() {
    }

    Transaction(UUID id, UUID userId, TransactionSource source) {
        this.id = id;
        this.userId = userId;
        this.source = source;
        this.paymentMethod = PaymentMethod.OTHER;
    }

    @PrePersist
    void onCreate() {
        createdAt = Instant.now();
        updatedAt = createdAt;
    }

    @PreUpdate
    void onUpdate() {
        updatedAt = Instant.now();
    }

    public UUID getId() {
        return id;
    }

    public UUID getUserId() {
        return userId;
    }

    public UUID getAccountId() {
        return accountId;
    }

    void setAccountId(UUID accountId) {
        this.accountId = accountId;
    }

    public UUID getCategoryId() {
        return categoryId;
    }

    void setCategoryId(UUID categoryId) {
        this.categoryId = categoryId;
    }

    public UUID getMerchantId() {
        return merchantId;
    }

    void setMerchantId(UUID merchantId) {
        this.merchantId = merchantId;
    }

    public BigDecimal getAmount() {
        return amount;
    }

    void setAmount(BigDecimal amount) {
        this.amount = amount;
    }

    public String getCurrency() {
        return currency;
    }

    void setCurrency(String currency) {
        this.currency = currency;
    }

    public Direction getDirection() {
        return direction;
    }

    void setDirection(Direction direction) {
        this.direction = direction;
    }

    public TransactionType getTransactionType() {
        return transactionType;
    }

    void setTransactionType(TransactionType transactionType) {
        this.transactionType = transactionType;
    }

    public PaymentMethod getPaymentMethod() {
        return paymentMethod;
    }

    void setPaymentMethod(PaymentMethod paymentMethod) {
        this.paymentMethod = paymentMethod;
    }

    public String getMerchantName() {
        return merchantName;
    }

    void setMerchantName(String merchantName) {
        this.merchantName = merchantName;
    }

    public String getDescription() {
        return description;
    }

    void setDescription(String description) {
        this.description = description;
    }

    public Instant getTransactionAt() {
        return transactionAt;
    }

    void setTransactionAt(Instant transactionAt) {
        this.transactionAt = transactionAt;
    }

    public TransactionSource getSource() {
        return source;
    }

    public String getExternalTransactionId() {
        return externalTransactionId;
    }

    void setExternalTransactionId(String externalTransactionId) {
        this.externalTransactionId = externalTransactionId;
    }

    public String getFingerprint() {
        return fingerprint;
    }

    void setFingerprint(String fingerprint) {
        this.fingerprint = fingerprint;
    }

    public UUID getUpiAppId() {
        return upiAppId;
    }

    void setUpiAppId(UUID upiAppId) {
        this.upiAppId = upiAppId;
    }

    public UUID getPossibleDuplicateOf() {
        return possibleDuplicateOf;
    }

    void setPossibleDuplicateOf(UUID possibleDuplicateOf) {
        this.possibleDuplicateOf = possibleDuplicateOf;
    }

    public UUID getIngestionEventId() {
        return ingestionEventId;
    }

    void setIngestionEventId(UUID ingestionEventId) {
        this.ingestionEventId = ingestionEventId;
    }

    public UUID getStatementImportId() {
        return statementImportId;
    }

    void setStatementImportId(UUID statementImportId) {
        this.statementImportId = statementImportId;
    }

    public boolean isPending() {
        return pending;
    }

    void setPending(boolean pending) {
        this.pending = pending;
    }

    public boolean isExcluded() {
        return excluded;
    }

    void setExcluded(boolean excluded) {
        this.excluded = excluded;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }
}
