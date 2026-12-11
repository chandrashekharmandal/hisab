package com.hisab.ingestion;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import tools.jackson.databind.JsonNode;

public final class IngestionDtos {

    private IngestionDtos() {
    }

    public record IngestEventsRequest(
            @NotBlank @Size(max = 100) String deviceId,
            @Size(max = 100) String deviceName,
            @NotNull @Size(min = 1, max = 200) List<@Valid @NotNull SmsEvent> events) {
    }

    public record SmsEvent(
            @NotBlank @Size(max = 100) String eventId,
            @NotNull @Pattern(regexp = "[0-9a-f]{64}", message = "must be 64 lowercase hex characters") String eventHash,
            @NotBlank @Size(max = 20) String sender,
            @NotNull OffsetDateTime receivedAt,
            @Size(max = 50) String parserId,
            @NotNull @Valid ParsedSms parsed) {
    }

    /**
     * Parsed fields only. Values are validated per event (an invalid one marks that event IGNORED) rather than
     * rejecting the whole batch, so they arrive as strings.
     */
    public record ParsedSms(
            @Size(max = 20) String amount,
            @Size(max = 10) String direction,
            @Size(max = 20) String transactionType,
            @Size(max = 20) String paymentMethod,
            @Size(max = 4) String lastFour,
            @Size(max = 100) String institution,
            @Size(max = 255) String merchant,
            @Size(max = 255) String referenceNumber,
            @Size(max = 10) String transactionDate,
            @Size(max = 4) String counterpartyLastFour,
            @Size(max = 20) String availableBalance) {
    }

    public record EventResult(String eventId, IngestionStatus status, UUID transactionId,
                              UUID possibleDuplicateOf, String errorCode) {
    }

    public record IngestEventsResponse(List<EventResult> results) {
    }

    public record AssignRequest(@NotNull UUID accountId) {
    }

    public record SourceStatus(UUID id, String sourceType, String deviceId, String deviceName, Instant lastSeenAt,
                               Map<IngestionStatus, Long> counts) {
    }

    public record AttentionEvent(UUID id, String sender, Instant receivedAt, IngestionStatus status,
                                 String errorCode, JsonNode parsed, UUID transactionId) {
    }

    public record StatusResponse(List<SourceStatus> sources, List<AttentionEvent> attention) {
    }

    public record Institution(String name, List<String> senderCodes) {
    }

    public record RulesResponse(List<Institution> institutions) {
    }

    public enum SyncOperationType {
        CREATE_TRANSACTION,
        UPDATE_TRANSACTION,
        DELETE_TRANSACTION,
        CATEGORIZE,
        EXCLUDE
    }

    public record SyncRequest(
            @NotBlank @Size(max = 100) String deviceId,
            @NotNull @Size(max = 500) List<@Valid @NotNull SyncOperation> operations) {
    }

    public record SyncOperation(
            @NotBlank @Size(max = 100) String opId,
            @NotNull SyncOperationType type,
            UUID transactionId,
            JsonNode payload) {
    }

    public record SyncResult(String opId, String status, int httpStatus, String detail, UUID transactionId) {
    }

    public record SyncResponse(List<SyncResult> results) {
    }
}
