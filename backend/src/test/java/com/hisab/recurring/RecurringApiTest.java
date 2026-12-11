package com.hisab.recurring;

import static com.hisab.support.Api.json;
import static com.hisab.support.Api.read;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.hisab.support.Api;
import com.hisab.support.IntegrationTest;
import java.time.LocalDate;
import java.time.YearMonth;
import java.time.ZoneId;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

class RecurringApiTest extends IntegrationTest {

    private static final ZoneId IST = ZoneId.of("Asia/Kolkata");

    private Api api;
    private String alice;

    @BeforeEach
    void setUp() throws Exception {
        api = new Api(mvc);
        alice = api.register("alice");
    }

    @Test
    void emiCountsInstalmentsAndFinishes() throws Exception {
        LocalDate due = LocalDate.now(IST).plusDays(5);
        String id = read(api.post(alice, "/api/v1/recurring", json("name", "Bajaj EMI", "kind", "EMI",
                        "amount", "5000", "frequency", "MONTHLY", "nextDueDate", due.toString(),
                        "totalInstalments", 2))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.remainingInstalments").value(2))
                .andExpect(jsonPath("$.isActive").value(true)), "$.id");

        api.post(alice, "/api/v1/recurring/" + id + "/mark-paid", "")
                .andExpect(jsonPath("$.paidInstalments").value(1))
                .andExpect(jsonPath("$.remainingInstalments").value(1))
                .andExpect(jsonPath("$.nextDueDate").value(due.plusMonths(1).toString()));
        api.post(alice, "/api/v1/recurring/" + id + "/mark-paid", "")
                .andExpect(jsonPath("$.isActive").value(false))
                .andExpect(jsonPath("$.remainingInstalments").value(0));
        api.post(alice, "/api/v1/recurring/" + id + "/mark-paid", "").andExpect(status().isConflict());
    }

    @Test
    void validatesAndScopesToOwner() throws Exception {
        api.post(alice, "/api/v1/recurring", json("name", "X", "kind", "EMI", "amount", "-1",
                "frequency", "MONTHLY", "nextDueDate", "2026-12-01")).andExpect(status().isBadRequest());
        api.post(alice, "/api/v1/recurring", json("name", "X", "kind", "LOTTERY", "amount", "1",
                "frequency", "MONTHLY", "nextDueDate", "2026-12-01")).andExpect(status().isBadRequest());
        String id = read(api.post(alice, "/api/v1/recurring", json("name", "Rent", "kind", "RENT", "amount", "25000",
                "frequency", "MONTHLY", "nextDueDate", "2026-12-01")), "$.id");

        String bob = api.register("bob");
        api.patch(bob, "/api/v1/recurring/" + id, json("amount", "1")).andExpect(status().isNotFound());
        api.post(bob, "/api/v1/recurring", json("name", "X", "kind", "RENT", "amount", "1", "frequency", "MONTHLY",
                "nextDueDate", "2026-12-01", "accountId", api.createAccount(alice, "A", "CASH", null)))
                .andExpect(status().isNotFound());

        api.patch(alice, "/api/v1/recurring/" + id, json("amount", "26000", "isActive", false))
                .andExpect(jsonPath("$.amount").value("26000.00"))
                .andExpect(jsonPath("$.isActive").value(false));
        api.get(alice, "/api/v1/recurring").andExpect(jsonPath("$", hasSize(1)));
        api.delete(alice, "/api/v1/recurring/" + id).andExpect(status().isNoContent());
    }

    @Test
    void suggestsMonthlyChargesThatAreNotTracked() throws Exception {
        String card = api.createAccount(alice, "Card", "CREDIT_CARD", "1111");
        YearMonth now = YearMonth.now(IST);
        for (int i = 1; i <= 3; i++) {
            spend(card, "Netflix.com", i == 2 ? "205.00" : "199.00", now.minusMonths(i).atDay(10));
        }
        spend(card, "NETFLIX.COM", "1500.00", now.minusMonths(1).atDay(20));
        spend(card, "Spotify", "119", now.minusMonths(1).atDay(5));
        spend(card, "Spotify", "119", now.minusMonths(2).atDay(5));

        api.get(alice, "/api/v1/recurring/suggestions")
                .andExpect(jsonPath("$", hasSize(1)))
                .andExpect(jsonPath("$[0].merchantName").value("Netflix.com"))
                .andExpect(jsonPath("$[0].amount").value("199.00"))
                .andExpect(jsonPath("$[0].occurrences").value(3))
                .andExpect(jsonPath("$[0].categoryId").value(api.categoryId(alice, "SUBSCRIPTIONS")));

        api.post(alice, "/api/v1/recurring", json("name", "Netflix", "kind", "SUBSCRIPTION", "amount", "199",
                "frequency", "MONTHLY", "nextDueDate", now.plusMonths(1).atDay(10).toString()));
        api.get(alice, "/api/v1/recurring/suggestions").andExpect(jsonPath("$", hasSize(0)));
    }

    private void spend(String account, String merchant, String amount, LocalDate date) throws Exception {
        api.createTransaction(alice, json("accountId", account, "amount", amount, "direction", "DEBIT",
                "transactionType", "EXPENSE", "merchantName", merchant, "transactionAt", date + "T12:00:00+05:30"));
    }
}
