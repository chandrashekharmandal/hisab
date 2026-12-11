package com.hisab.transaction;

import java.math.BigDecimal;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface TransactionLinkRepository extends JpaRepository<TransactionLink, UUID> {

    @Query("select l from TransactionLink l where l.fromTransactionId in :ids or l.toTransactionId in :ids")
    List<TransactionLink> findTouching(@Param("ids") Collection<UUID> transactionIds);

    @Query("""
            select count(l) > 0 from TransactionLink l
            where (l.fromTransactionId = :id or l.toTransactionId = :id)
            """)
    boolean isLinked(@Param("id") UUID transactionId);

    @Query("""
            select count(l) > 0 from TransactionLink l
            where (l.fromTransactionId = :id or l.toTransactionId = :id) and l.linkType in :types
            """)
    boolean isLinkedAs(@Param("id") UUID transactionId, @Param("types") Collection<LinkType> types);

    boolean existsByToTransactionId(UUID transactionId);

    @Query("""
            select coalesce(sum(t.amount), 0) from TransactionLink l join Transaction t on t.id = l.toTransactionId
            where l.fromTransactionId = :originalId and l.linkType = com.hisab.transaction.LinkType.REFUND
            """)
    BigDecimal refundedAmount(@Param("originalId") UUID originalTransactionId);

    @Query("""
            select l from TransactionLink l
            where l.id = :linkId and l.userId = :userId
              and (l.fromTransactionId = :transactionId or l.toTransactionId = :transactionId)
            """)
    Optional<TransactionLink> findForTransaction(@Param("userId") UUID userId,
                                                 @Param("transactionId") UUID transactionId,
                                                 @Param("linkId") UUID linkId);
}
