package com.hisab.budget;

import com.hisab.analytics.SpendingQueries;
import com.hisab.budget.BudgetDtos.BudgetResponse;
import com.hisab.budget.BudgetDtos.BudgetStatus;
import com.hisab.budget.BudgetDtos.CreateBudgetRequest;
import com.hisab.category.Category;
import com.hisab.category.CategoryService;
import com.hisab.category.CategoryType;
import com.hisab.common.web.BadRequestException;
import com.hisab.common.web.ConflictException;
import com.hisab.common.web.NotFoundException;
import com.hisab.user.CurrentUser;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.YearMonth;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class BudgetService {

    private static final BigDecimal HUNDRED = BigDecimal.valueOf(100);
    private static final BigDecimal WARN_AT = BigDecimal.valueOf(80);

    private final BudgetRepository budgets;
    private final CategoryService categoryService;
    private final SpendingQueries spending;

    public BudgetService(BudgetRepository budgets, CategoryService categoryService, SpendingQueries spending) {
        this.budgets = budgets;
        this.categoryService = categoryService;
        this.spending = spending;
    }

    @Transactional(readOnly = true)
    public List<BudgetResponse> list(CurrentUser user, YearMonth month) {
        return toResponses(user, budgets.findByUserIdAndMonthStart(user.id(), month.atDay(1)));
    }

    @Transactional
    public BudgetResponse create(CurrentUser user, CreateBudgetRequest request) {
        Category category = requireExpenseCategory(user, request.categoryId());
        if (budgets.existsByUserIdAndCategoryIdAndMonthStart(user.id(), category.getId(), request.month().atDay(1))) {
            throw new ConflictException("A budget for this category and month already exists.");
        }
        Budget budget = budgets.saveAndFlush(new Budget(user.id(), category.getId(), request.month().atDay(1),
                request.amount().setScale(2)));
        return toResponses(user, List.of(budget)).getFirst();
    }

    @Transactional
    public BudgetResponse update(CurrentUser user, UUID id, BigDecimal amount) {
        Budget budget = requireOwned(user, id);
        budget.setAmount(amount.setScale(2));
        budgets.flush();
        return toResponses(user, List.of(budget)).getFirst();
    }

    @Transactional
    public void delete(CurrentUser user, UUID id) {
        budgets.delete(requireOwned(user, id));
    }

    /** Copies every budget of {@code from} that {@code to} does not have yet. */
    @Transactional
    public List<BudgetResponse> copy(CurrentUser user, YearMonth from, YearMonth to) {
        if (from.equals(to)) {
            throw new BadRequestException("fromMonth and toMonth must differ.");
        }
        List<Budget> created = budgets.findByUserIdAndMonthStart(user.id(), from.atDay(1)).stream()
                .filter(b -> !budgets.existsByUserIdAndCategoryIdAndMonthStart(user.id(), b.getCategoryId(),
                        to.atDay(1)))
                .map(b -> budgets.save(new Budget(user.id(), b.getCategoryId(), to.atDay(1), b.getAmount())))
                .toList();
        budgets.flush();
        return toResponses(user, created);
    }

    private List<BudgetResponse> toResponses(CurrentUser user, List<Budget> items) {
        if (items.isEmpty()) {
            return List.of();
        }
        Map<UUID, Category> categories = categoryService.allForUser(user.id());
        Map<YearMonth, Map<UUID, BigDecimal>> spendByMonth = new java.util.HashMap<>();
        return items.stream()
                .map(b -> {
                    YearMonth month = YearMonth.from(b.getMonthStart());
                    BigDecimal spent = spendByMonth
                            .computeIfAbsent(month, m -> spending.spendByCategory(user.id(),
                                    SpendingQueries.Range.of(m, user.zone())))
                            .getOrDefault(b.getCategoryId(), BigDecimal.ZERO).setScale(2);
                    BigDecimal percent = spent.multiply(HUNDRED).divide(b.getAmount(), 2, RoundingMode.HALF_UP);
                    BudgetStatus status = percent.compareTo(HUNDRED) > 0 ? BudgetStatus.OVER
                            : percent.compareTo(WARN_AT) >= 0 ? BudgetStatus.WARN : BudgetStatus.OK;
                    Category category = categories.get(b.getCategoryId());
                    return new BudgetResponse(b.getId(), b.getCategoryId(),
                            category == null ? null : category.getName(), month, b.getAmount(), spent,
                            b.getAmount().subtract(spent), percent, status);
                })
                .sorted(Comparator.comparing(BudgetResponse::categoryName,
                        Comparator.nullsLast(Comparator.naturalOrder())))
                .toList();
    }

    private Budget requireOwned(CurrentUser user, UUID id) {
        return budgets.findByIdAndUserId(id, user.id()).orElseThrow(() -> new NotFoundException("Budget not found."));
    }

    private Category requireExpenseCategory(CurrentUser user, UUID categoryId) {
        Category category = categoryService.requireOwned(user.id(), categoryId);
        if (category.getCategoryType() != CategoryType.EXPENSE) {
            throw new BadRequestException("Budgets can only be set on EXPENSE categories.");
        }
        return category;
    }
}
