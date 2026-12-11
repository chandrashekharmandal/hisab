package com.hisab.ingestion;

import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface IngestionEventRepository extends JpaRepository<IngestionEvent, UUID> {

    Optional<IngestionEvent> findBySourceIdAndEventHash(UUID sourceId, String eventHash);

    Optional<IngestionEvent> findByIdAndUserId(UUID id, UUID userId);

    List<IngestionEvent> findByUserIdAndStatusOrderByReceivedAtAsc(UUID userId, IngestionStatus status);

    List<IngestionEvent> findTop50ByUserIdAndStatusInOrderByCreatedAtDesc(UUID userId,
                                                                         Collection<IngestionStatus> statuses);

    interface StatusCount {
        UUID getSourceId();

        IngestionStatus getStatus();

        long getCount();
    }

    @Query("""
            select e.sourceId as sourceId, e.status as status, count(e) as count
            from IngestionEvent e where e.userId = :userId group by e.sourceId, e.status
            """)
    List<StatusCount> countBySourceAndStatus(@Param("userId") UUID userId);
}
