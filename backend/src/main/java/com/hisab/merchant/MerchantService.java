package com.hisab.merchant;

import com.hisab.category.Category;
import com.hisab.category.CategoryService;
import com.hisab.common.web.BadRequestException;
import com.hisab.common.web.ConflictException;
import com.hisab.merchant.MerchantDtos.CreateMerchantRequest;
import com.hisab.merchant.MerchantDtos.MerchantResponse;
import com.hisab.user.UserRegisteredEvent;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.context.event.EventListener;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class MerchantService {

    private final MerchantRepository merchants;
    private final MerchantRuleRepository rules;
    private final CategoryService categoryService;

    public MerchantService(MerchantRepository merchants, MerchantRuleRepository rules,
                           CategoryService categoryService) {
        this.merchants = merchants;
        this.rules = rules;
        this.categoryService = categoryService;
    }

    /** The merchant and (possibly null) category suggested by the highest-priority matching rule. */
    public record Match(UUID merchantId, UUID categoryId) {
    }

    @EventListener
    @Order(2)
    public void seedDefaults(UserRegisteredEvent event) {
        ensureDefaults(event.userId());
    }

    /**
     * Adds any built-in merchant the user doesn't have yet (by name), so merchants added to
     * {@link DefaultMerchantRules} later also reach existing users. Returns how many were added.
     */
    @Transactional
    public int ensureDefaults(UUID userId) {
        Set<String> existing = merchants.findByUserIdOrderByCanonicalNameAsc(userId).stream()
                .map(m -> m.getCanonicalName().toLowerCase(Locale.ROOT))
                .collect(Collectors.toSet());
        Map<String, UUID> categoryIds = categoryService.systemCategoryIds(userId);
        List<MerchantRule> seededRules = new ArrayList<>();
        int added = 0;
        for (DefaultMerchantRules.Seed seed : DefaultMerchantRules.ALL) {
            if (existing.contains(seed.merchant().toLowerCase(Locale.ROOT))) {
                continue;
            }
            UUID categoryId = categoryIds.get(seed.categoryKey());
            Merchant merchant = merchants.save(new Merchant(userId, seed.merchant(), categoryId));
            for (String pattern : seed.patterns()) {
                seededRules.add(new MerchantRule(userId, pattern, MatchType.CONTAINS, merchant.getId(),
                        categoryId, seed.priority()));
            }
            added++;
        }
        rules.saveAll(seededRules);
        return added;
    }

    @Transactional(readOnly = true)
    public List<MerchantResponse> list(UUID userId) {
        Map<UUID, Category> categories = categoryService.allForUser(userId);
        return merchants.findByUserIdOrderByCanonicalNameAsc(userId).stream()
                .map(m -> MerchantResponse.from(m, m.getDefaultCategoryId() == null
                        ? null : categories.get(m.getDefaultCategoryId())))
                .toList();
    }

    /** A merchant/app of the user's own (e.g. a local shop or an app Hisab doesn't know) and its match rule. */
    @Transactional
    public MerchantResponse create(UUID userId, CreateMerchantRequest request) {
        String name = request.name().strip();
        String pattern = MerchantText.normalize(request.keyword() == null || request.keyword().isBlank()
                ? name : request.keyword());
        if (pattern.length() < 2) {
            throw new BadRequestException("Use at least two letters or digits to recognise this merchant.");
        }
        if (merchants.findByUserIdAndCanonicalNameIgnoreCase(userId, name).isPresent()) {
            throw new ConflictException("You already have a merchant called " + name + ".");
        }
        Category category = request.categoryId() == null ? null
                : categoryService.requireOwned(userId, request.categoryId());
        Merchant merchant = merchants.save(new Merchant(userId, name, category == null ? null : category.getId()));
        rules.save(new MerchantRule(userId, pattern, MatchType.CONTAINS, merchant.getId(),
                category == null ? null : category.getId(), DefaultMerchantRules.USER_PRIORITY));
        return MerchantResponse.from(merchant, category);
    }

    @Transactional(readOnly = true)
    public Optional<Match> resolve(UUID userId, String merchantText) {
        String normalized = MerchantText.normalize(merchantText);
        if (normalized.isEmpty()) {
            return Optional.empty();
        }
        return findRule(userId, normalized).map(rule -> new Match(rule.getMerchantId(), rule.getCategoryId()));
    }

    /**
     * Remembers {@code categoryId} for future transactions with this merchant text. Reuses the merchant and
     * pattern of an existing matching rule so "SWIGGY ORDER 1234" teaches "SWIGGY", not the order number.
     */
    @Transactional
    public UUID remember(UUID userId, String merchantText, UUID categoryId) {
        String normalized = MerchantText.normalize(merchantText);
        Optional<MerchantRule> matched = findRule(userId, normalized);
        String pattern = matched.map(MerchantRule::getPattern).orElse(normalized);
        MatchType matchType = matched.map(MerchantRule::getMatchType).orElse(MatchType.CONTAINS);

        Optional<MerchantRule> userRule = rules.findFirstByUserIdAndPatternAndMatchTypeAndPriority(
                userId, pattern, matchType, DefaultMerchantRules.USER_PRIORITY);
        if (userRule.isPresent()) {
            userRule.get().setCategoryId(categoryId);
            return userRule.get().getMerchantId();
        }
        UUID merchantId = matched.map(MerchantRule::getMerchantId).orElseGet(() -> {
            String name = merchantText.strip();
            return merchants.findByUserIdAndCanonicalNameIgnoreCase(userId, name)
                    .orElseGet(() -> merchants.save(new Merchant(userId, name, categoryId)))
                    .getId();
        });
        rules.save(new MerchantRule(userId, pattern, matchType, merchantId, categoryId,
                DefaultMerchantRules.USER_PRIORITY));
        return merchantId;
    }

    private Optional<MerchantRule> findRule(UUID userId, String normalized) {
        return rules.findByUserIdOrderByPriorityAscCreatedAtAsc(userId).stream()
                .filter(rule -> rule.matches(normalized))
                .findFirst();
    }
}
