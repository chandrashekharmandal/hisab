package com.hisab.statement;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface StatementImportRepository extends JpaRepository<StatementImport, UUID> {

    Optional<StatementImport> findByIdAndUserId(UUID id, UUID userId);

    Optional<StatementImport> findByUserIdAndFileSha256(UUID userId, String fileSha256);

    List<StatementImport> findByUserIdOrderByCreatedAtDesc(UUID userId);
}
