package com.hisab.transaction;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface TransactionRepository extends JpaRepository<Transaction, UUID>, JpaSpecificationExecutor<Transaction> {

    Optional<Transaction> findByIdAndUserId(UUID id, UUID userId);

    boolean existsByAccountIdAndDirectionAndExternalTransactionIdAndIdNot(
            UUID accountId, Direction direction, String externalTransactionId, UUID id);

    Optional<Transaction> findFirstByAccountIdAndDirectionAndExternalTransactionId(
            UUID accountId, Direction direction, String externalTransactionId);

    @Query("""
            select t from Transaction t
            where t.userId = :userId and t.accountId = :accountId and t.amount = :amount
              and t.direction = :direction and t.transactionAt between :from and :to and t.id <> :excludeId
            order by t.transactionAt
            """)
    List<Transaction> findSimilar(@Param("userId") UUID userId, @Param("accountId") UUID accountId,
                                  @Param("amount") BigDecimal amount, @Param("direction") Direction direction,
                                  @Param("from") Instant from, @Param("to") Instant to,
                                  @Param("excludeId") UUID excludeId);

    @Query("""
            select t from Transaction t
            where t.userId = :userId and t.accountId = :accountId and t.amount = :amount
              and t.direction = com.hisab.transaction.Direction.CREDIT
              and t.transactionAt between :from and :to
              and not exists (select l.id from TransactionLink l
                              where l.fromTransactionId = t.id or l.toTransactionId = t.id)
            order by t.transactionAt
            """)
    List<Transaction> findUnlinkedCredits(@Param("userId") UUID userId, @Param("accountId") UUID accountId,
                                          @Param("amount") BigDecimal amount, @Param("from") Instant from,
                                          @Param("to") Instant to);
}
