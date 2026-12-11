package com.hisab.upi;

import com.hisab.account.AccountService;
import com.hisab.account.AccountType;
import com.hisab.account.FinancialAccount;
import com.hisab.common.web.BadRequestException;
import com.hisab.common.web.ConflictException;
import com.hisab.common.web.CreateResult;
import com.hisab.common.web.NotFoundException;
import com.hisab.upi.UpiAppDtos.CreateUpiAppRequest;
import com.hisab.upi.UpiAppDtos.LinkedAccountRef;
import com.hisab.upi.UpiAppDtos.UpdateUpiAppRequest;
import com.hisab.upi.UpiAppDtos.UpiAppResponse;
import com.hisab.user.CurrentUser;
import java.math.BigDecimal;
import java.sql.Timestamp;
import java.time.LocalDate;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class UpiAppService {

    private final UpiAppRepository upiApps;
    private final AccountService accountService;
    private final JdbcTemplate jdbc;

    public UpiAppService(UpiAppRepository upiApps, AccountService accountService, JdbcTemplate jdbc) {
        this.upiApps = upiApps;
        this.accountService = accountService;
        this.jdbc = jdbc;
    }

    /** The caller's UPI app, or 404 — another user's id is indistinguishable from a missing one. */
    @Transactional(readOnly = true)
    public UpiApp requireOwned(UUID userId, UUID upiAppId) {
        return upiApps.findByIdAndUserId(upiAppId, userId)
                .orElseThrow(() -> new NotFoundException("UPI app not found."));
    }

    @Transactional(readOnly = true)
    public Map<UUID, UpiApp> allForUser(UUID userId) {
        Map<UUID, UpiApp> byId = new HashMap<>();
        upiApps.findByUserIdOrderByCreatedAt(userId).forEach(a -> byId.put(a.getId(), a));
        return byId;
    }

    @Transactional(readOnly = true)
    public List<UpiAppResponse> list(CurrentUser user) {
        List<UpiApp> found = upiApps.findByUserIdOrderByCreatedAt(user.id());
        Map<UUID, MonthStats> stats = monthStats(user);
        Map<UUID, FinancialAccount> accounts = accountService.allForUser(user.id());
        return found.stream().map(a -> toResponse(a, accounts, stats)).toList();
    }

    @Transactional(readOnly = true)
    public UpiAppResponse get(CurrentUser user, UUID id) {
        return toResponse(user, requireOwned(user.id(), id));
    }

    @Transactional
    public CreateResult<UpiAppResponse> create(CurrentUser user, CreateUpiAppRequest request) {
        if (request.id() != null) {
            Optional<UpiApp> existing = upiApps.findById(request.id());
            if (existing.isPresent()) {
                if (!existing.get().getUserId().equals(user.id())) {
                    throw new ConflictException("This id is already in use.");
                }
                return new CreateResult<>(toResponse(user, existing.get()), false);
            }
        }
        UpiApp app = new UpiApp(request.id() != null ? request.id() : UUID.randomUUID(), user.id());
        app.setProvider(request.provider());
        app.setDisplayName(nameOrDefault(request.displayName(), request.provider()));
        app.setUpiId(normalizeUpiId(request.upiId()));
        if (request.linkedAccountId() != null) {
            app.setLinkedAccountId(requireLinkable(user.id(), request.linkedAccountId()).getId());
        }
        requireUniqueUpiId(app);
        return new CreateResult<>(toResponse(user, upiApps.saveAndFlush(app)), true);
    }

    @Transactional
    public UpiAppResponse update(CurrentUser user, UUID id, UpdateUpiAppRequest request) {
        UpiApp app = requireOwned(user.id(), id);
        if (request.provider() != null) {
            boolean defaultName = app.getDisplayName().equals(app.getProvider().label());
            app.setProvider(request.provider());
            if (defaultName && request.displayName() == null) {
                app.setDisplayName(request.provider().label());
            }
        }
        if (request.displayName() != null) {
            app.setDisplayName(nameOrDefault(request.displayName(), app.getProvider()));
        }
        if (request.upiId() != null) {
            app.setUpiId(normalizeUpiId(request.upiId()));
        }
        if (request.linkedAccountId() != null) {
            app.setLinkedAccountId(request.linkedAccountId().isEmpty()
                    ? null
                    : requireLinkable(user.id(), parseId(request.linkedAccountId())).getId());
        }
        requireUniqueUpiId(app);
        upiApps.flush();
        return toResponse(user, app);
    }

    @Transactional
    public void delete(UUID userId, UUID id) {
        upiApps.delete(requireOwned(userId, id));
    }

    /** A UPI app can debit a bank account, or a RuPay credit card linked to UPI. */
    private FinancialAccount requireLinkable(UUID userId, UUID accountId) {
        FinancialAccount account = accountService.requireActive(userId, accountId);
        if (account.getAccountType() != AccountType.BANK_ACCOUNT
                && account.getAccountType() != AccountType.CREDIT_CARD) {
            throw new BadRequestException("A UPI app can only be linked to a bank account or a credit card.");
        }
        return account;
    }

    private void requireUniqueUpiId(UpiApp app) {
        if (app.getUpiId() != null
                && upiApps.existsByUserIdAndUpiIdAndIdNot(app.getUserId(), app.getUpiId(), app.getId())) {
            throw new ConflictException("You already added this UPI ID.");
        }
    }

    private UpiAppResponse toResponse(CurrentUser user, UpiApp app) {
        return toResponse(app, accountService.allForUser(user.id()), monthStats(user));
    }

    private static UpiAppResponse toResponse(UpiApp app, Map<UUID, FinancialAccount> accounts,
                                             Map<UUID, MonthStats> stats) {
        FinancialAccount linked = app.getLinkedAccountId() == null ? null : accounts.get(app.getLinkedAccountId());
        MonthStats month = stats.getOrDefault(app.getId(), MonthStats.EMPTY);
        return new UpiAppResponse(app.getId(), app.getProvider(), app.getDisplayName(), app.getUpiId(),
                linked == null ? null : new LinkedAccountRef(linked.getId(), linked.getAccountName(),
                        linked.getInstitution(), linked.getLastFour()),
                month.spent(), month.count(), app.getCreatedAt());
    }

    private record MonthStats(BigDecimal spent, long count) {
        static final MonthStats EMPTY = new MonthStats(BigDecimal.ZERO.setScale(2), 0);
    }

    private Map<UUID, MonthStats> monthStats(CurrentUser user) {
        LocalDate first = LocalDate.now(user.zone()).withDayOfMonth(1);
        Timestamp from = Timestamp.from(first.atStartOfDay(user.zone()).toInstant());
        Timestamp to = Timestamp.from(first.plusMonths(1).atStartOfDay(user.zone()).toInstant());
        Map<UUID, MonthStats> stats = new HashMap<>();
        jdbc.query("""
                SELECT upi_app_id,
                       COALESCE(SUM(amount) FILTER (WHERE transaction_type = 'EXPENSE' AND direction = 'DEBIT'), 0)
                           AS spent,
                       COUNT(*) AS n
                FROM transactions
                WHERE user_id = ? AND upi_app_id IS NOT NULL AND NOT is_excluded
                  AND transaction_at >= ? AND transaction_at < ?
                GROUP BY upi_app_id
                """, rs -> {
            stats.put(rs.getObject("upi_app_id", UUID.class),
                    new MonthStats(rs.getBigDecimal("spent").setScale(2), rs.getLong("n")));
        }, user.id(), from, to);
        return stats;
    }

    private static String nameOrDefault(String name, UpiProvider provider) {
        return name == null || name.isBlank() ? provider.label() : name.strip();
    }

    private static String normalizeUpiId(String upiId) {
        return upiId == null || upiId.isBlank() ? null : upiId.strip().toLowerCase(Locale.ROOT);
    }

    private static UUID parseId(String id) {
        try {
            return UUID.fromString(id);
        } catch (IllegalArgumentException e) {
            throw new BadRequestException("linkedAccountId must be an account id.");
        }
    }
}
