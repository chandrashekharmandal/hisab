package com.hisab.merchant;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "merchants")
public class Merchant {

    @Id
    private UUID id;

    @Column(name = "user_id", nullable = false, updatable = false)
    private UUID userId;

    @Column(name = "canonical_name", nullable = false)
    private String canonicalName;

    @Column(name = "default_category_id")
    private UUID defaultCategoryId;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    protected Merchant() {
    }

    Merchant(UUID userId, String canonicalName, UUID defaultCategoryId) {
        this.id = UUID.randomUUID();
        this.userId = userId;
        this.canonicalName = canonicalName;
        this.defaultCategoryId = defaultCategoryId;
    }

    @PrePersist
    void onCreate() {
        createdAt = Instant.now();
    }

    public UUID getId() {
        return id;
    }

    public String getCanonicalName() {
        return canonicalName;
    }

    public UUID getDefaultCategoryId() {
        return defaultCategoryId;
    }
}
