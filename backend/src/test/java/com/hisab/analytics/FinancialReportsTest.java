package com.hisab.analytics;

import static com.hisab.support.Api.json;
import static com.hisab.support.Api.read;
import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.hasItem;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.nullValue;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.hisab.support.Api;
import com.hisab.support.IntegrationTest;
import java.time.LocalDate;
import java.time.YearMonth;
import java.time.ZoneId;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

/**
 * One month (last month, so nothing is in the future) containing every kind of money movement. Expected numbers:
 * income 85000; expenses 2000 + 450 + 1500 + 100 + 50 − 500 = 3600; investments 5000; cash 3000;
 * net savings 76400 (89.88%); card outstanding 3500 − 2500 = 1000.
 */
class FinancialReportsTest extends IntegrationTest {

    private static final ZoneId IST = ZoneId.of("Asia/Kolkata");

    private Api api;
    private String alice;
    private String bank;
    private String card;
    private YearMonth month;

    @BeforeEach
    void setUp() throws Exception {
        api = new Api(mvc);
        alice = api.register("alice");
        month = YearMonth.now(IST).minusMonths(1);
        bank = api.createAccount(alice, "Axis Savings", "BANK_ACCOUNT", "1234");
        String bank2 = api.createAccount(alice, "HDFC Savings", "BANK_ACCOUNT", "4321");
        card = api.createAccount(alice, "Axis Neo", "CREDIT_CARD", "9876");
        api.put(alice, "/api/v1/accounts/" + card + "/credit-card-details",
                json("creditLimit", "50000", "statementDay", 18, "paymentDueDay", 7)).andExpect(status().isOk());

        tx(bank, "85000", "CREDIT", "INCOME", "ACME Corp", day(1, "10:00"));
        tx(card, "2000", "DEBIT", "EXPENSE", "Amazon", day(3, "12:00"));
        link(tx(bank, "2000", "DEBIT", "EXPENSE", "CRED", day(10, "09:00")),
                tx(card, "2000", "CREDIT", "INCOME", "Payment received", day(10, "09:05")), "CARD_PAYMENT");
        tx(bank, "450", "DEBIT", "EXPENSE", "Swiggy", day(5, "20:00"));
        link(tx(card, "1500", "DEBIT", "EXPENSE", "Amazon", day(6, "12:00")),
                tx(card, "500", "CREDIT", "INCOME", "Amazon refund", day(9, "12:00")), "REFUND");
        link(tx(bank, "10000", "DEBIT", "EXPENSE", null, day(12, "08:00")),
                tx(bank2, "10000", "CREDIT", "INCOME", null, day(12, "08:01")), "TRANSFER");
        tx(bank, "5000", "DEBIT", "INVESTMENT", "Zerodha", day(15, "11:00"));
        tx(bank, "3000", "DEBIT", "ATM_WITHDRAWAL", null, day(16, "11:00"));
        String excluded = tx(bank, "999", "DEBIT", "EXPENSE", "Swiggy", day(17, "11:00"));
        api.post(alice, "/api/v1/transactions/" + excluded + "/exclude", json("excluded", true));
        tx(bank, "100", "DEBIT", "EXPENSE", "Local kirana", day(18, "11:00"));
        tx(bank, "50", "DEBIT", "EXPENSE", "Swiggy", month.atEndOfMonth() + "T23:30:00+05:30");
        tx(bank, "70", "DEBIT", "EXPENSE", "Swiggy", month.plusMonths(1).atDay(1) + "T00:30:00+05:30");
    }

    private String day(int day, String time) {
        return month.atDay(day) + "T" + time + ":00+05:30";
    }

    private String tx(String account, String amount, String direction, String type, String merchant, String at)
            throws Exception {
        return api.createTransaction(alice, json("accountId", account, "amount", amount, "direction", direction,
                "transactionType", type, "merchantName", merchant, "transactionAt", at));
    }

    private void link(String from, String to, String type) throws Exception {
        api.post(alice, "/api/v1/transactions/" + from + "/link", json("otherTransactionId", to, "linkType", type))
                .andExpect(status().isCreated());
    }

    @Test
    void monthlySummaryFollowsTheFinancialRules() throws Exception {
        api.get(alice, "/api/v1/analytics/summary?month=" + month)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.month").value(month.toString()))
                .andExpect(jsonPath("$.totalIncome").value("85000.00"))
                .andExpect(jsonPath("$.totalExpenses").value("3600.00"))
                .andExpect(jsonPath("$.totalInvestments").value("5000.00"))
                .andExpect(jsonPath("$.cashWithdrawn").value("3000.00"))
                .andExpect(jsonPath("$.netSavings").value("76400.00"))
                .andExpect(jsonPath("$.savingsRate").value("89.88"))
                .andExpect(jsonPath("$.creditCardOutstanding").value("1000.00"))
                .andExpect(jsonPath("$.transactionCount").value(13));
    }

    @Test
    void categoryBreakdownNetsRefundsAndSkipsTransfers() throws Exception {
        api.get(alice, "/api/v1/analytics/category-breakdown?month=" + month)
                .andExpect(jsonPath("$", hasSize(3)))
                .andExpect(jsonPath("$[*].name", contains("Shopping", "Food & Dining", "Uncategorized")))
                .andExpect(jsonPath("$[*].amount", contains("3000.00", "500.00", "100.00")))
                .andExpect(jsonPath("$[*].share", contains("83.33", "13.89", "2.78")))
                .andExpect(jsonPath("$[2].categoryId").value(nullValue()))
                .andExpect(jsonPath("$[0].color").value("#8E44AD"));
    }

    @Test
    void trendCashFlowAndSavingsUseLocalMonths() throws Exception {
        api.get(alice, "/api/v1/analytics/monthly-trend?months=2")
                .andExpect(jsonPath("$", hasSize(2)))
                .andExpect(jsonPath("$[0].month").value(month.toString()))
                .andExpect(jsonPath("$[0].expenses").value("3600.00"))
                .andExpect(jsonPath("$[1].expenses").value("70.00"))
                .andExpect(jsonPath("$[1].income").value("0.00"));
        api.get(alice, "/api/v1/analytics/monthly-trend?months=99").andExpect(jsonPath("$", hasSize(24)));

        api.get(alice, "/api/v1/analytics/cash-flow?month=" + month)
                .andExpect(jsonPath("$", hasSize(month.lengthOfMonth())))
                .andExpect(jsonPath("$[0].income").value("85000.00"))
                .andExpect(jsonPath("$[4].expenses").value("450.00"))
                .andExpect(jsonPath("$[" + (month.lengthOfMonth() - 1) + "].expenses").value("50.00"));

        api.get(alice, "/api/v1/analytics/net-savings?months=2")
                .andExpect(jsonPath("$[0].netSavings").value("76400.00"))
                .andExpect(jsonPath("$[0].savingsRate").value("89.88"))
                .andExpect(jsonPath("$[1].netSavings").value("-70.00"))
                .andExpect(jsonPath("$[1].savingsRate").value(nullValue()));
    }

    @Test
    void creditCardSummaryAndBalances() throws Exception {
        api.get(alice, "/api/v1/credit-cards")
                .andExpect(jsonPath("$", hasSize(1)))
                .andExpect(jsonPath("$[0].outstanding").value("1000.00"))
                .andExpect(jsonPath("$[0].availableCredit").value("49000.00"))
                .andExpect(jsonPath("$[0].utilizationPercent").value("2.00"))
                .andExpect(jsonPath("$[0].statementDay").value(18))
                .andExpect(jsonPath("$[0].nextDueDate").isNotEmpty());
        api.get(alice, "/api/v1/accounts/" + card).andExpect(jsonPath("$.currentBalance").value("1000.00"));
    }

    @Test
    void openingBalanceDateLimitsWhichTransactionsCount() throws Exception {
        String wallet = read(api.post(alice, "/api/v1/accounts", json("accountName", "Paytm", "accountType", "WALLET",
                "openingBalance", "1000", "openingBalanceDate", month.atDay(2).toString())), "$.id");
        tx(wallet, "50", "DEBIT", "EXPENSE", null, day(1, "12:00"));
        tx(wallet, "300", "DEBIT", "EXPENSE", null, day(2, "00:10"));
        tx(wallet, "100", "CREDIT", "INCOME", null, day(3, "12:00"));
        api.get(alice, "/api/v1/accounts/" + wallet).andExpect(jsonPath("$.currentBalance").value("800.00"));
    }

    @Test
    void budgetsTrackNetSpendPerCategory() throws Exception {
        String food = api.categoryId(alice, "FOOD");
        String amazon = read(api.get(alice, "/api/v1/analytics/merchant-breakdown?month=" + month), "$[0].merchantId");
        api.get(alice, "/api/v1/transactions?merchantId=" + amazon)
                .andExpect(jsonPath("$.content", hasSize(3)));

        String shopping = api.categoryId(alice, "SHOPPING");
        api.post(alice, "/api/v1/budgets", json("categoryId", food, "month", month.toString(), "amount", "400"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.spent").value("500.00"))
                .andExpect(jsonPath("$.remaining").value("-100.00"))
                .andExpect(jsonPath("$.percentUsed").value("125.00"))
                .andExpect(jsonPath("$.status").value("OVER"));
        String shoppingBudget = read(api.post(alice, "/api/v1/budgets",
                        json("categoryId", shopping, "month", month.toString(), "amount", "5000"))
                .andExpect(jsonPath("$.status").value("OK"))
                .andExpect(jsonPath("$.spent").value("3000.00")), "$.id");

        api.patch(alice, "/api/v1/budgets/" + shoppingBudget, json("amount", "3500"))
                .andExpect(jsonPath("$.percentUsed").value("85.71"))
                .andExpect(jsonPath("$.status").value("WARN"));
        api.post(alice, "/api/v1/budgets", json("categoryId", food, "month", month.toString(), "amount", "1"))
                .andExpect(status().isConflict());
        api.post(alice, "/api/v1/budgets", json("categoryId", api.categoryId(alice, "SALARY"),
                "month", month.toString(), "amount", "1")).andExpect(status().isBadRequest());
        api.post(alice, "/api/v1/budgets", json("categoryId", food, "month", "2026-13", "amount", "1"))
                .andExpect(status().isBadRequest());

        api.get(alice, "/api/v1/budgets?month=" + month)
                .andExpect(jsonPath("$[*].categoryName", contains("Food & Dining", "Shopping")));

        YearMonth next = month.plusMonths(1);
        api.post(alice, "/api/v1/budgets/copy", json("fromMonth", month.toString(), "toMonth", next.toString()))
                .andExpect(jsonPath("$", hasSize(2)))
                .andExpect(jsonPath("$[0].spent").value("70.00"));
        api.post(alice, "/api/v1/budgets/copy", json("fromMonth", month.toString(), "toMonth", next.toString()))
                .andExpect(jsonPath("$", hasSize(0)));

        api.delete(alice, "/api/v1/categories/" + food).andExpect(status().isConflict());
        String bob = api.register("bob");
        api.patch(bob, "/api/v1/budgets/" + shoppingBudget, json("amount", "1")).andExpect(status().isNotFound());
        api.delete(alice, "/api/v1/budgets/" + shoppingBudget).andExpect(status().isNoContent());
    }

    @Test
    void upcomingPaymentsIncludeCardDueAndRecurring() throws Exception {
        LocalDate soon = LocalDate.now(IST).plusDays(5);
        api.post(alice, "/api/v1/recurring", json("name", "Netflix", "kind", "SUBSCRIPTION", "amount", "199",
                "frequency", "MONTHLY", "nextDueDate", soon.toString(), "accountId", card)).andExpect(status().isCreated());
        api.post(alice, "/api/v1/recurring", json("name", "Far away", "kind", "BILL", "amount", "10",
                "frequency", "YEARLY", "nextDueDate", soon.plusDays(200).toString()));

        api.get(alice, "/api/v1/analytics/upcoming-payments?days=70")
                .andExpect(jsonPath("$[*].name", hasItem("Netflix")))
                .andExpect(jsonPath("$[?(@.kind == 'CARD_DUE')].amount", contains("1000.00")))
                .andExpect(jsonPath("$[?(@.name == 'Far away')]", hasSize(0)));
    }

    @Test
    void merchantBreakdownGroupsSpendByAppAndCategory() throws Exception {
        // Amazon 2000 + 1500 − 500 refund; Swiggy 450 + 50 (excluded 999 and next month's 70 left out); the
        // free-text "Local kirana" stays as typed. Card payments, transfers and investments never appear.
        api.get(alice, "/api/v1/analytics/merchant-breakdown?month=" + month)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$", hasSize(3)))
                .andExpect(jsonPath("$[0].name").value("Amazon"))
                .andExpect(jsonPath("$[0].amount").value("3000.00"))
                .andExpect(jsonPath("$[0].count").value(2))
                .andExpect(jsonPath("$[0].categoryName").value("Shopping"))
                .andExpect(jsonPath("$[0].share").value("83.33"))
                .andExpect(jsonPath("$[1].name").value("Swiggy"))
                .andExpect(jsonPath("$[1].amount").value("500.00"))
                .andExpect(jsonPath("$[1].categoryName").value("Food & Dining"))
                .andExpect(jsonPath("$[2].name").value("Local kirana"))
                .andExpect(jsonPath("$[2].merchantId").value(nullValue()))
                .andExpect(jsonPath("$[2].categoryName").value("Uncategorized"));

        String shopping = api.categoryId(alice, "SHOPPING");
        api.get(alice, "/api/v1/analytics/merchant-breakdown?month=" + month + "&categoryId=" + shopping)
                .andExpect(jsonPath("$[*].name", contains("Amazon")));
        api.get(alice, "/api/v1/analytics/merchant-breakdown?month=" + month.plusMonths(1))
                .andExpect(jsonPath("$[0].name").value("Swiggy"))
                .andExpect(jsonPath("$[0].amount").value("70.00"));

        String bob = api.register("bob");
        api.get(bob, "/api/v1/analytics/merchant-breakdown?month=" + month).andExpect(jsonPath("$", hasSize(0)));
        api.get(bob, "/api/v1/analytics/merchant-breakdown?categoryId=" + shopping).andExpect(status().isNotFound());
    }
}
