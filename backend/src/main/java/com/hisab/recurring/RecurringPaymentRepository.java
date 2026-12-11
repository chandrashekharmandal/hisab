package com.hisab.recurring;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface RecurringPaymentRepository extends JpaRepository<RecurringPayment, UUID> {

    Optional<RecurringPayment> findByIdAndUserId(UUID id, UUID userId);

    List<RecurringPayment> findByUserIdOrderByActiveDescNextDueDateAsc(UUID userId);

    List<RecurringPayment> findByUserIdAndActiveTrueAndNextDueDateLessThanEqualOrderByNextDueDate(
            UUID userId, LocalDate until);
}
