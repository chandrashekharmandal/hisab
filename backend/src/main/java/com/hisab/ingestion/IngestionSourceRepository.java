package com.hisab.ingestion;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface IngestionSourceRepository extends JpaRepository<IngestionSource, UUID> {

    Optional<IngestionSource> findByUserIdAndSourceTypeAndDeviceId(UUID userId, String sourceType, String deviceId);

    List<IngestionSource> findByUserIdOrderByLastSeenAtDesc(UUID userId);
}
