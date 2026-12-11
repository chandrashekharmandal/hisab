package com.hisab.merchant;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;
import java.util.regex.Pattern;

@Entity
@Table(name = "merchant_rules")
public class MerchantRule {

    @Id
    private UUID id;

    @Column(name = "user_id", nullable = false, updatable = false)
    private UUID userId;

    @Column(nullable = false)
    private String pattern;

    @Enumerated(EnumType.STRING)
    @Column(name = "match_type", nullable = false)
    private MatchType matchType;

    @Column(name = "merchant_id", nullable = false)
    private UUID merchantId;

    @Column(name = "category_id")
    private UUID categoryId;

    @Column(nullable = false)
    private Integer priority;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    protected MerchantRule() {
    }

    MerchantRule(UUID userId, String pattern, MatchType matchType, UUID merchantId, UUID categoryId, int priority) {
        this.id = UUID.randomUUID();
        this.userId = userId;
        this.pattern = pattern;
        this.matchType = matchType;
        this.merchantId = merchantId;
        this.categoryId = categoryId;
        this.priority = priority;
    }

    @PrePersist
    void onCreate() {
        createdAt = Instant.now();
    }

    boolean matches(String normalizedText) {
        return switch (matchType) {
            case CONTAINS -> normalizedText.contains(MerchantText.normalize(pattern));
            case PREFIX -> normalizedText.startsWith(MerchantText.normalize(pattern));
            case REGEX -> Pattern.compile(pattern).matcher(normalizedText).find();
        };
    }

    public String getPattern() {
        return pattern;
    }

    public MatchType getMatchType() {
        return matchType;
    }

    public UUID getMerchantId() {
        return merchantId;
    }

    public UUID getCategoryId() {
        return categoryId;
    }

    void setCategoryId(UUID categoryId) {
        this.categoryId = categoryId;
    }

    public int getPriority() {
        return priority;
    }
}
