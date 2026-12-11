package com.hisab.merchant;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface MerchantRepository extends JpaRepository<Merchant, UUID> {

    Optional<Merchant> findByUserIdAndCanonicalNameIgnoreCase(UUID userId, String canonicalName);

    List<Merchant> findByUserIdOrderByCanonicalNameAsc(UUID userId);
}
