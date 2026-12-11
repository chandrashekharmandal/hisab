package com.hisab.account;

import java.util.Collection;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CreditCardDetailsRepository extends JpaRepository<CreditCardDetails, UUID> {

    List<CreditCardDetails> findByAccountIdIn(Collection<UUID> accountIds);
}
