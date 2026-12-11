package com.hisab.ingestion;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "ingestion_sources")
public class IngestionSource {

    static final String ANDROID_SMS = "ANDROID_SMS";

    @Id
    private UUID id;

    @Column(name = "user_id", nullable = false, updatable = false)
    private UUID userId;

    @Column(name = "source_type", nullable = false, updatable = false)
    private String sourceType;

    @Column(name = "device_id", nullable = false, updatable = false)
    private String deviceId;

    @Column(name = "device_name")
    private String deviceName;

    @Column(name = "last_seen_at")
    private Instant lastSeenAt;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    protected IngestionSource() {
    }

    IngestionSource(UUID userId, String sourceType, String deviceId) {
        this.id = UUID.randomUUID();
        this.userId = userId;
        this.sourceType = sourceType;
        this.deviceId = deviceId;
    }

    @PrePersist
    void onCreate() {
        createdAt = Instant.now();
    }

    public UUID getId() {
        return id;
    }

    public String getSourceType() {
        return sourceType;
    }

    public String getDeviceId() {
        return deviceId;
    }

    public String getDeviceName() {
        return deviceName;
    }

    public Instant getLastSeenAt() {
        return lastSeenAt;
    }

    void seen(String deviceName, Instant at) {
        if (deviceName != null && !deviceName.isBlank()) {
            this.deviceName = deviceName.strip();
        }
        this.lastSeenAt = at;
    }
}
