package com.hisab.upi;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface UpiAppRepository extends JpaRepository<UpiApp, UUID> {

    Optional<UpiApp> findByIdAndUserId(UUID id, UUID userId);

    List<UpiApp> findByUserIdOrderByCreatedAt(UUID userId);

    boolean existsByUserIdAndUpiIdAndIdNot(UUID userId, String upiId, UUID id);
}
