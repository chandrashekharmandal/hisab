package com.hisab.ingestion;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

/** Audit trail for one SMS: what the device parsed (never the SMS text) and what the server did with it. */
@Entity
@Table(name = "ingestion_events")
public class IngestionEvent {

    @Id
    private UUID id;

    @Column(name = "user_id", nullable = false, updatable = false)
    private UUID userId;

    @Column(name = "source_id", nullable = false, updatable = false)
    private UUID sourceId;

    @Column(name = "client_event_id", nullable = false, updatable = false)
    private String clientEventId;

    @Column(name = "event_hash", nullable = false, updatable = false, length = 64)
    @JdbcTypeCode(SqlTypes.CHAR)
    private String eventHash;

    @Column(nullable = false, updatable = false)
    private String sender;

    @Column(name = "received_at", nullable = false, updatable = false)
    private Instant receivedAt;

    @Column(name = "parsed_payload", nullable = false, updatable = false)
    @JdbcTypeCode(SqlTypes.JSON)
    private String parsedPayload;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private IngestionStatus status;

    @Column(name = "error_code")
    private String errorCode;

    @Column(name = "transaction_id")
    private UUID transactionId;

    @Column(nullable = false)
    private Integer attempts;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @Column(name = "processed_at")
    private Instant processedAt;

    protected IngestionEvent() {
    }

    IngestionEvent(UUID userId, UUID sourceId, String clientEventId, String eventHash, String sender,
                   Instant receivedAt, String parsedPayload) {
        this.id = UUID.randomUUID();
        this.userId = userId;
        this.sourceId = sourceId;
        this.clientEventId = clientEventId;
        this.eventHash = eventHash;
        this.sender = sender;
        this.receivedAt = receivedAt;
        this.parsedPayload = parsedPayload;
        this.status = IngestionStatus.FAILED;
        this.attempts = 1;
    }

    @PrePersist
    void onCreate() {
        createdAt = Instant.now();
    }

    void complete(IngestionStatus status, String errorCode, UUID transactionId) {
        this.status = status;
        this.errorCode = errorCode;
        this.transactionId = transactionId;
        this.processedAt = Instant.now();
    }

    public UUID getId() {
        return id;
    }

    public UUID getUserId() {
        return userId;
    }

    public UUID getSourceId() {
        return sourceId;
    }

    public String getSender() {
        return sender;
    }

    public Instant getReceivedAt() {
        return receivedAt;
    }

    public String getParsedPayload() {
        return parsedPayload;
    }

    public IngestionStatus getStatus() {
        return status;
    }

    public String getErrorCode() {
        return errorCode;
    }

    public UUID getTransactionId() {
        return transactionId;
    }
}
