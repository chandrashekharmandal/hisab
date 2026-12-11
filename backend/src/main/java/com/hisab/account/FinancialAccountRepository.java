package com.hisab.account;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface FinancialAccountRepository extends JpaRepository<FinancialAccount, UUID> {

    Optional<FinancialAccount> findByIdAndUserId(UUID id, UUID userId);

    List<FinancialAccount> findByUserIdOrderByCreatedAt(UUID userId);

    List<FinancialAccount> findByUserIdAndActiveTrueOrderByCreatedAt(UUID userId);
}
