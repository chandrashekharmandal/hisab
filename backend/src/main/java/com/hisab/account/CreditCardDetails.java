package com.hisab.account;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.PreUpdate;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "credit_card_details")
public class CreditCardDetails {

    @Id
    @Column(name = "account_id")
    private UUID accountId;

    @Column(name = "card_network")
    private String cardNetwork;

    @Column(name = "credit_limit", precision = 14, scale = 2)
    private BigDecimal creditLimit;

    @Column(name = "statement_day")
    private Short statementDay;

    @Column(name = "payment_due_day")
    private Short paymentDueDay;

    @Column(name = "annual_fee", nullable = false, precision = 14, scale = 2)
    private BigDecimal annualFee;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected CreditCardDetails() {
    }

    CreditCardDetails(UUID accountId) {
        this.accountId = accountId;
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

    public UUID getAccountId() {
        return accountId;
    }

    public String getCardNetwork() {
        return cardNetwork;
    }

    public BigDecimal getCreditLimit() {
        return creditLimit;
    }

    public Short getStatementDay() {
        return statementDay;
    }

    public Short getPaymentDueDay() {
        return paymentDueDay;
    }

    public BigDecimal getAnnualFee() {
        return annualFee;
    }

    void replace(String cardNetwork, BigDecimal creditLimit, Short statementDay, Short paymentDueDay,
                 BigDecimal annualFee) {
        this.cardNetwork = cardNetwork;
        this.creditLimit = creditLimit;
        this.statementDay = statementDay;
        this.paymentDueDay = paymentDueDay;
        this.annualFee = annualFee;
    }
}
