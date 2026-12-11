package com.hisab.analytics;

import com.hisab.account.AccountDtos.CreditCardSummary;
import com.hisab.account.CreditCardService;
import com.hisab.analytics.AnalyticsDtos.CategorySlice;
import com.hisab.analytics.AnalyticsDtos.DayFlow;
import com.hisab.analytics.AnalyticsDtos.MerchantSlice;
import com.hisab.analytics.AnalyticsDtos.MonthSavings;
import com.hisab.analytics.AnalyticsDtos.MonthTotals;
import com.hisab.analytics.AnalyticsDtos.Summary;
import com.hisab.analytics.AnalyticsDtos.UpcomingKind;
import com.hisab.analytics.AnalyticsDtos.UpcomingPayment;
import com.hisab.analytics.SpendingQueries.Range;
import com.hisab.category.Category;
import com.hisab.category.CategoryService;
import com.hisab.recurring.RecurringService;
import com.hisab.upi.UpiAppService;
import com.hisab.user.CurrentUser;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.YearMonth;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AnalyticsService {

    static final int MAX_MONTHS = 24;
    private static final BigDecimal HUNDRED = BigDecimal.valueOf(100);
    private static final BigDecimal ZERO = BigDecimal.ZERO.setScale(2);

    private final SpendingQueries spending;
    private final CategoryService categoryService;
    private final CreditCardService creditCardService;
    private final RecurringService recurringService;
    private final UpiAppService upiAppService;

    public AnalyticsService(SpendingQueries spending, CategoryService categoryService,
                            CreditCardService creditCardService, RecurringService recurringService,
                            UpiAppService upiAppService) {
        this.spending = spending;
        this.categoryService = categoryService;
        this.creditCardService = creditCardService;
        this.recurringService = recurringService;
        this.upiAppService = upiAppService;
    }

    @Transactional(readOnly = true)
    public Summary summary(CurrentUser user, YearMonth month) {
        SpendingQueries.Totals t = spending.totals(user.id(), Range.of(month, user.zone()));
        BigDecimal net = t.income().subtract(t.expenses()).subtract(t.investments());
        BigDecimal outstanding = creditCardService.summaries(user).stream()
                .map(CreditCardSummary::outstanding)
                .filter(o -> o.signum() > 0)
                .reduce(BigDecimal.ZERO, BigDecimal::add);
        return new Summary(month, money(t.income()), money(t.expenses()), money(t.investments()), money(t.cash()),
                money(net), rate(net, t.income()), money(outstanding), t.count());
    }

    @Transactional(readOnly = true)
    public List<CategorySlice> categoryBreakdown(CurrentUser user, YearMonth month) {
        Map<UUID, BigDecimal> spend = spending.spendByCategory(user.id(), Range.of(month, user.zone()));
        Map<UUID, Category> categories = categoryService.allForUser(user.id());
        BigDecimal total = spend.values().stream().filter(v -> v.signum() > 0).reduce(BigDecimal.ZERO, BigDecimal::add);
        return spend.entrySet().stream()
                .filter(e -> e.getValue().signum() != 0)
                .map(e -> {
                    Category c = e.getKey() == null ? null : categories.get(e.getKey());
                    BigDecimal share = total.signum() > 0 && e.getValue().signum() > 0
                            ? e.getValue().multiply(HUNDRED).divide(total, 2, RoundingMode.HALF_UP)
                            : ZERO;
                    return new CategorySlice(e.getKey(), c == null ? "Uncategorized" : c.getName(),
                            c == null ? null : c.getColor(), money(e.getValue()), share);
                })
                .sorted(Comparator.comparing(CategorySlice::amount).reversed())
                .toList();
    }

    @Transactional(readOnly = true)
    public List<MerchantSlice> merchantBreakdown(CurrentUser user, YearMonth month, UUID upiAppId, UUID categoryId) {
        if (upiAppId != null) {
            upiAppService.requireOwned(user.id(), upiAppId);
        }
        if (categoryId != null) {
            categoryService.requireOwned(user.id(), categoryId);
        }
        List<SpendingQueries.MerchantRow> rows = spending.spendByMerchant(user.id(), Range.of(month, user.zone()),
                upiAppId, categoryId);
        Map<UUID, Category> categories = categoryService.allForUser(user.id());
        BigDecimal total = rows.stream().map(SpendingQueries.MerchantRow::spent).filter(v -> v.signum() > 0)
                .reduce(BigDecimal.ZERO, BigDecimal::add);
        return rows.stream()
                .map(r -> {
                    Category c = r.categoryId() == null ? null : categories.get(r.categoryId());
                    BigDecimal share = total.signum() > 0 && r.spent().signum() > 0
                            ? r.spent().multiply(HUNDRED).divide(total, 2, RoundingMode.HALF_UP)
                            : ZERO;
                    return new MerchantSlice(r.merchantId(), r.name(), r.categoryId(),
                            c == null ? "Uncategorized" : c.getName(), c == null ? null : c.getColor(),
                            money(r.spent()), r.count(), share);
                })
                .sorted(Comparator.comparing(MerchantSlice::amount).reversed()
                        .thenComparing(MerchantSlice::name, String.CASE_INSENSITIVE_ORDER))
                .toList();
    }

    @Transactional(readOnly = true)
    public List<MonthTotals> monthlyTrend(CurrentUser user, int months) {
        int count = Math.clamp(months, 1, MAX_MONTHS);
        YearMonth last = YearMonth.now(user.zone());
        YearMonth first = last.minusMonths(count - 1L);
        Map<String, SpendingQueries.MonthRow> rows = spending.byMonth(user.id(), Range.months(first, last,
                        user.zone()), user.zone()).stream()
                .collect(Collectors.toMap(SpendingQueries.MonthRow::month, Function.identity()));
        List<MonthTotals> result = new ArrayList<>();
        for (YearMonth m = first; !m.isAfter(last); m = m.plusMonths(1)) {
            SpendingQueries.MonthRow row = rows.get(m.toString());
            result.add(row == null
                    ? new MonthTotals(m, ZERO, ZERO, ZERO)
                    : new MonthTotals(m, money(row.income()), money(row.expenses()), money(row.investments())));
        }
        return result;
    }

    @Transactional(readOnly = true)
    public List<MonthSavings> netSavings(CurrentUser user, int months) {
        return monthlyTrend(user, months).stream()
                .map(m -> {
                    BigDecimal net = m.income().subtract(m.expenses()).subtract(m.investments());
                    return new MonthSavings(m.month(), money(net), rate(net, m.income()));
                })
                .toList();
    }

    @Transactional(readOnly = true)
    public List<DayFlow> cashFlow(CurrentUser user, YearMonth month) {
        Map<LocalDate, SpendingQueries.DayRow> rows = spending.byDay(user.id(), Range.of(month, user.zone()),
                        user.zone()).stream()
                .collect(Collectors.toMap(SpendingQueries.DayRow::day, Function.identity()));
        List<DayFlow> result = new ArrayList<>();
        for (int day = 1; day <= month.lengthOfMonth(); day++) {
            LocalDate date = month.atDay(day);
            SpendingQueries.DayRow row = rows.get(date);
            result.add(row == null
                    ? new DayFlow(date, ZERO, ZERO)
                    : new DayFlow(date, money(row.income()), money(row.expenses())));
        }
        return result;
    }

    /** Card bills (current outstanding, if any is owed) and active recurring payments due within {@code days}. */
    @Transactional(readOnly = true)
    public List<UpcomingPayment> upcomingPayments(CurrentUser user, int days) {
        LocalDate today = LocalDate.now(user.zone());
        LocalDate until = today.plusDays(Math.clamp(days, 1, 366));
        List<UpcomingPayment> result = new ArrayList<>();
        for (CreditCardSummary card : creditCardService.summaries(user)) {
            if (card.nextDueDate() != null && !card.nextDueDate().isAfter(until) && card.outstanding().signum() > 0) {
                result.add(new UpcomingPayment(UpcomingKind.CARD_DUE, card.accountName(), card.nextDueDate(),
                        card.outstanding(), card.accountId(), null));
            }
        }
        recurringService.dueUntil(user, until).forEach(r -> result.add(new UpcomingPayment(UpcomingKind.RECURRING,
                r.getName(), r.getNextDueDate(), r.getAmount(), r.getAccountId(), r.getId())));
        result.sort(Comparator.comparing(UpcomingPayment::dueDate).thenComparing(UpcomingPayment::name));
        return result;
    }

    private static BigDecimal money(BigDecimal value) {
        return value.setScale(2, RoundingMode.HALF_UP);
    }

    private static BigDecimal rate(BigDecimal net, BigDecimal income) {
        return income.signum() == 0 ? null : net.multiply(HUNDRED).divide(income, 2, RoundingMode.HALF_UP);
    }
}
