package com.hisab.upi;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.PreUpdate;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "upi_apps")
public class UpiApp {

    @Id
    private UUID id;

    @Column(name = "user_id", nullable = false, updatable = false)
    private UUID userId;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private UpiProvider provider;

    @Column(name = "display_name", nullable = false)
    private String displayName;

    @Column(name = "upi_id")
    private String upiId;

    @Column(name = "linked_account_id")
    private UUID linkedAccountId;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected UpiApp() {
    }

    UpiApp(UUID id, UUID userId) {
        this.id = id;
        this.userId = userId;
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

    public UpiProvider getProvider() {
        return provider;
    }

    void setProvider(UpiProvider provider) {
        this.provider = provider;
    }

    public String getDisplayName() {
        return displayName;
    }

    void setDisplayName(String displayName) {
        this.displayName = displayName;
    }

    public String getUpiId() {
        return upiId;
    }

    void setUpiId(String upiId) {
        this.upiId = upiId;
    }

    public UUID getLinkedAccountId() {
        return linkedAccountId;
    }

    void setLinkedAccountId(UUID linkedAccountId) {
        this.linkedAccountId = linkedAccountId;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }
}
