package com.hisab.transaction;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

/** {@code from} is the debit leg (or, for a refund, the original purchase); {@code to} is the credit leg. */
@Entity
@Table(name = "transaction_links")
public class TransactionLink {

    @Id
    private UUID id;

    @Column(name = "user_id", nullable = false, updatable = false)
    private UUID userId;

    @Column(name = "from_transaction_id", nullable = false, updatable = false)
    private UUID fromTransactionId;

    @Column(name = "to_transaction_id", nullable = false, updatable = false)
    private UUID toTransactionId;

    @Enumerated(EnumType.STRING)
    @Column(name = "link_type", nullable = false, updatable = false)
    private LinkType linkType;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    protected TransactionLink() {
    }

    TransactionLink(UUID userId, UUID fromTransactionId, UUID toTransactionId, LinkType linkType) {
        this.id = UUID.randomUUID();
        this.userId = userId;
        this.fromTransactionId = fromTransactionId;
        this.toTransactionId = toTransactionId;
        this.linkType = linkType;
    }

    @PrePersist
    void onCreate() {
        createdAt = Instant.now();
    }

    public UUID getId() {
        return id;
    }

    public UUID getUserId() {
        return userId;
    }

    public UUID getFromTransactionId() {
        return fromTransactionId;
    }

    public UUID getToTransactionId() {
        return toTransactionId;
    }

    public LinkType getLinkType() {
        return linkType;
    }

    UUID otherSide(UUID transactionId) {
        return fromTransactionId.equals(transactionId) ? toTransactionId : fromTransactionId;
    }
}
