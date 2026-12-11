package com.hisab.statement;

import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface StatementImportRowRepository extends JpaRepository<StatementImportRow, UUID> {

    List<StatementImportRow> findByImportIdOrderByRowNumber(UUID importId);
}
