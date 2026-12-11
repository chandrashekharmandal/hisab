package com.hisab.statement;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.PreUpdate;
import jakarta.persistence.Table;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

@Entity
@Table(name = "statement_imports")
public class StatementImport {

    enum Status {
        PARSED,
        CONFIRMED
    }

    @Id
    private UUID id;

    @Column(name = "user_id", nullable = false, updatable = false)
    private UUID userId;

    @Column(name = "account_id", nullable = false, updatable = false)
    private UUID accountId;

    @Column(name = "file_name", nullable = false, updatable = false)
    private String fileName;

    @Enumerated(EnumType.STRING)
    @Column(name = "file_type", nullable = false, updatable = false)
    private FileType fileType;

    @Column(name = "file_sha256", nullable = false, updatable = false, length = 64)
    @JdbcTypeCode(SqlTypes.CHAR)
    private String fileSha256;

    @Column(name = "detected_format", updatable = false)
    private String detectedFormat;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private Status status;

    @Column(name = "period_start", updatable = false)
    private LocalDate periodStart;

    @Column(name = "period_end", updatable = false)
    private LocalDate periodEnd;

    @Column(name = "imported_count", nullable = false)
    private Integer importedCount;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected StatementImport() {
    }

    StatementImport(UUID userId, UUID accountId, String fileName, FileType fileType, String fileSha256,
                    String detectedFormat, LocalDate periodStart, LocalDate periodEnd) {
        this.id = UUID.randomUUID();
        this.userId = userId;
        this.accountId = accountId;
        this.fileName = fileName;
        this.fileType = fileType;
        this.fileSha256 = fileSha256;
        this.detectedFormat = detectedFormat;
        this.periodStart = periodStart;
        this.periodEnd = periodEnd;
        this.status = Status.PARSED;
        this.importedCount = 0;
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

    void confirm(int importedCount) {
        this.status = Status.CONFIRMED;
        this.importedCount = importedCount;
    }

    public UUID getId() {
        return id;
    }

    public UUID getAccountId() {
        return accountId;
    }

    public String getFileName() {
        return fileName;
    }

    public FileType getFileType() {
        return fileType;
    }

    public String getDetectedFormat() {
        return detectedFormat;
    }

    Status getStatus() {
        return status;
    }

    public LocalDate getPeriodStart() {
        return periodStart;
    }

    public LocalDate getPeriodEnd() {
        return periodEnd;
    }

    public int getImportedCount() {
        return importedCount;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }
}
