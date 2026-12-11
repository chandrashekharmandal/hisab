package com.hisab.recurring;

import com.hisab.account.AccountService;
import com.hisab.category.CategoryService;
import com.hisab.common.web.NotFoundException;
import com.hisab.merchant.MerchantText;
import com.hisab.recurring.RecurringDtos.CreateRecurringRequest;
import com.hisab.recurring.RecurringDtos.RecurringResponse;
import com.hisab.recurring.RecurringDtos.Suggestion;
import com.hisab.recurring.RecurringDtos.UpdateRecurringRequest;
import com.hisab.user.CurrentUser;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.sql.Timestamp;
import java.time.Instant;
import java.time.LocalDate;
import java.time.YearMonth;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class RecurringService {

    private static final BigDecimal TOLERANCE = new BigDecimal("0.05");
    private static final int LOOKBACK_DAYS = 190;
    private static final int MIN_MONTHS = 3;

    private final RecurringPaymentRepository recurring;
    private final AccountService accountService;
    private final CategoryService categoryService;
    private final JdbcTemplate jdbc;

    public RecurringService(RecurringPaymentRepository recurring, AccountService accountService,
                            CategoryService categoryService, JdbcTemplate jdbc) {
        this.recurring = recurring;
        this.accountService = accountService;
        this.categoryService = categoryService;
        this.jdbc = jdbc;
    }

    @Transactional(readOnly = true)
    public List<RecurringResponse> list(CurrentUser user) {
        return recurring.findByUserIdOrderByActiveDescNextDueDateAsc(user.id()).stream()
                .map(RecurringResponse::from).toList();
    }

    @Transactional(readOnly = true)
    public List<RecurringPayment> dueUntil(CurrentUser user, LocalDate until) {
        return recurring.findByUserIdAndActiveTrueAndNextDueDateLessThanEqualOrderByNextDueDate(user.id(), until);
    }

    @Transactional
    public RecurringResponse create(CurrentUser user, CreateRecurringRequest request) {
        RecurringPayment r = new RecurringPayment(user.id());
        r.setName(request.name().strip());
        r.setKind(request.kind());
        r.setAmount(request.amount().setScale(2));
        r.setFrequency(request.frequency());
        r.setNextDueDate(request.nextDueDate());
        r.setAccountId(ownedAccount(user, request.accountId()));
        r.setCategoryId(ownedCategory(user, request.categoryId()));
        r.setEndDate(request.endDate());
        r.setTotalInstalments(request.totalInstalments());
        return RecurringResponse.from(recurring.saveAndFlush(r));
    }

    @Transactional
    public RecurringResponse update(CurrentUser user, UUID id, UpdateRecurringRequest request) {
        RecurringPayment r = requireOwned(user, id);
        if (request.name() != null) {
            r.setName(request.name().strip());
        }
        if (request.kind() != null) {
            r.setKind(request.kind());
        }
        if (request.amount() != null) {
            r.setAmount(request.amount().setScale(2));
        }
        if (request.frequency() != null) {
            r.setFrequency(request.frequency());
        }
        if (request.nextDueDate() != null) {
            r.setNextDueDate(request.nextDueDate());
        }
        if (request.accountId() != null) {
            r.setAccountId(ownedAccount(user, request.accountId()));
        }
        if (request.categoryId() != null) {
            r.setCategoryId(ownedCategory(user, request.categoryId()));
        }
        if (request.endDate() != null) {
            r.setEndDate(request.endDate());
        }
        if (request.totalInstalments() != null) {
            r.setTotalInstalments(request.totalInstalments());
        }
        if (request.isActive() != null) {
            r.setActive(request.isActive());
        }
        recurring.flush();
        return RecurringResponse.from(r);
    }

    @Transactional
    public void delete(CurrentUser user, UUID id) {
        recurring.delete(requireOwned(user, id));
    }

    @Transactional
    public RecurringResponse markPaid(CurrentUser user, UUID id) {
        RecurringPayment r = requireOwned(user, id);
        if (!r.isActive()) {
            throw new com.hisab.common.web.ConflictException("This recurring payment is no longer active.");
        }
        r.markPaid();
        recurring.flush();
        return RecurringResponse.from(r);
    }

    /**
     * Merchants charged roughly the same amount (±5% of the median) in at least three different months over the last
     * six, that the user does not already track. The suggested amount is the latest such charge (the current price).
     */
    @Transactional(readOnly = true)
    public List<Suggestion> suggestions(CurrentUser user) {
        record Charge(String merchant, BigDecimal amount, Instant at, UUID categoryId) {
        }
        List<Charge> charges = jdbc.query("""
                        SELECT merchant_name, amount, transaction_at, category_id FROM transactions
                        WHERE user_id = ? AND transaction_type = 'EXPENSE' AND NOT is_excluded
                          AND merchant_name IS NOT NULL AND transaction_at >= ?
                        ORDER BY transaction_at
                        """,
                (rs, i) -> new Charge(rs.getString(1), rs.getBigDecimal(2), rs.getTimestamp(3).toInstant(),
                        rs.getObject(4, UUID.class)),
                user.id(), Timestamp.from(Instant.now().minus(LOOKBACK_DAYS, ChronoUnit.DAYS)));

        List<String> tracked = recurring.findByUserIdOrderByActiveDescNextDueDateAsc(user.id()).stream()
                .map(r -> MerchantText.normalize(r.getName())).toList();
        Map<String, List<Charge>> byMerchant = new LinkedHashMap<>();
        for (Charge c : charges) {
            byMerchant.computeIfAbsent(MerchantText.normalize(c.merchant()), k -> new ArrayList<>()).add(c);
        }
        List<Suggestion> result = new ArrayList<>();
        byMerchant.forEach((key, group) -> {
            if (key.isEmpty() || group.size() < MIN_MONTHS
                    || tracked.stream().anyMatch(t -> !t.isEmpty() && (t.contains(key) || key.contains(t)))) {
                return;
            }
            List<BigDecimal> sorted = group.stream().map(Charge::amount).sorted().toList();
            int mid = sorted.size() / 2;
            BigDecimal median = sorted.size() % 2 == 1
                    ? sorted.get(mid)
                    : sorted.get(mid - 1).add(sorted.get(mid)).divide(BigDecimal.TWO, 2, RoundingMode.HALF_UP);
            BigDecimal allowed = median.multiply(TOLERANCE);
            List<Charge> similar = group.stream()
                    .filter(c -> c.amount().subtract(median).abs().compareTo(allowed) <= 0).toList();
            long months = similar.stream().map(c -> YearMonth.from(c.at().atZone(user.zone()))).distinct().count();
            if (months >= MIN_MONTHS) {
                Charge last = similar.getLast();
                result.add(new Suggestion(last.merchant(), last.amount().setScale(2),
                        Frequency.MONTHLY, similar.size(), last.at().atZone(user.zone()).toLocalDate(),
                        last.categoryId()));
            }
        });
        result.sort(Comparator.comparing(Suggestion::amount).reversed());
        return result;
    }

    private RecurringPayment requireOwned(CurrentUser user, UUID id) {
        return recurring.findByIdAndUserId(id, user.id())
                .orElseThrow(() -> new NotFoundException("Recurring payment not found."));
    }

    private UUID ownedAccount(CurrentUser user, UUID accountId) {
        return accountId == null ? null : accountService.requireOwned(user.id(), accountId).getId();
    }

    private UUID ownedCategory(CurrentUser user, UUID categoryId) {
        return categoryId == null ? null : categoryService.requireOwned(user.id(), categoryId).getId();
    }
}
