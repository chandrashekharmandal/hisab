package com.hisab.merchant;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface MerchantRuleRepository extends JpaRepository<MerchantRule, UUID> {

    List<MerchantRule> findByUserIdOrderByPriorityAscCreatedAtAsc(UUID userId);

    Optional<MerchantRule> findFirstByUserIdAndPatternAndMatchTypeAndPriority(
            UUID userId, String pattern, MatchType matchType, Integer priority);
}
